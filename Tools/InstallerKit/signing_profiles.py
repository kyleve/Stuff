"""Validate registered app profiles before archiving or exporting."""

from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path
import plistlib
import re
import shutil
import subprocess
import tempfile
import zipfile


class ProfileError(ValueError):
    """The provisioning profiles returned by Match are unusable."""


@dataclass(frozen=True)
class Profile:
    uuid: str
    team: str
    bundle_id: str


def read_profile(target: str, data: dict, now: datetime) -> Profile:
    profile_uuid = data.get("UUID", "")
    if not isinstance(profile_uuid, str) or not re.fullmatch(
        r"[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}", profile_uuid
    ):
        raise ProfileError(f"{target}: invalid profile UUID")
    teams = data.get("TeamIdentifier", [])
    if (
        not isinstance(teams, list)
        or len(teams) != 1
        or not isinstance(teams[0], str)
        or not re.fullmatch(r"[A-Z0-9]{10}", teams[0])
    ):
        raise ProfileError(f"{target}: expected one Apple Developer team")
    expiration = data.get("ExpirationDate")
    if (
        not isinstance(expiration, datetime)
        or expiration.replace(tzinfo=timezone.utc) <= now
    ):
        raise ProfileError(
            f"{target}: provisioning profile is expired or has no expiry"
        )
    entitlements = data.get("Entitlements", {})
    devices = data.get("ProvisionedDevices", [])
    if (
        not isinstance(entitlements, dict)
        or entitlements.get("get-task-allow") is not False
        or data.get("ProvisionsAllDevices") is True
        or not isinstance(devices, list)
        or not devices
        or not all(isinstance(device, str) and device for device in devices)
    ):
        raise ProfileError(
            f"{target}: an ad hoc profile with registered devices is required"
        )
    application_id = entitlements.get("application-identifier", "")
    if not isinstance(application_id, str) or "." not in application_id:
        raise ProfileError(f"{target}: missing application identifier")
    prefix, bundle_id = application_id.split(".", 1)
    prefixes = data.get("ApplicationIdentifierPrefix", [])
    if (
        not isinstance(prefixes, list)
        or prefix not in prefixes
        or not re.fullmatch(r"[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+", bundle_id)
    ):
        raise ProfileError(f"{target}: an explicit app identifier is required")
    return Profile(profile_uuid, teams[0], bundle_id)


def validate_profiles(decoded, team: str, now: datetime) -> dict[str, Profile]:
    """Keep device IDs inside the policy check. Only the export identities leave."""
    if not decoded:
        raise ProfileError("Expected at least one provisioning profile")
    profiles = {}
    devices = None
    for name, data in decoded.items():
        profile = read_profile(name, data, now)
        if profile.team != team:
            raise ProfileError(f"{name}: profile does not match the configured team")
        if devices is None:
            devices = set(data["ProvisionedDevices"])
        elif devices != set(data["ProvisionedDevices"]):
            raise ProfileError(
                "All app profiles must include the same registered devices"
            )
        profiles[name] = profile
    if len({p.bundle_id for p in profiles.values()}) != len(profiles):
        raise ProfileError("Each app target needs its own provisioning profile")
    if len({p.uuid.upper() for p in profiles.values()}) != len(profiles):
        raise ProfileError("Each app target needs a distinct profile UUID")
    return profiles


def write_export_options(
    destination: Path, profiles: dict[str, Profile], icloud_environment
) -> None:
    # The Debug scheme selects the app identity. During ad hoc export Xcode
    # can still select Production unless the signing plan specifies a database.
    options = {}
    if icloud_environment is not None:
        options["iCloudContainerEnvironment"] = icloud_environment

    with destination.open("xb") as output:
        plistlib.dump(
            {
                **options,
                "method": "ad-hoc",
                "destination": "export",
                "signingStyle": "manual",
                "signingCertificate": "Apple Distribution",
                "teamID": next(iter(profiles.values())).team,
                "provisioningProfiles": {
                    profile.bundle_id: profile.uuid for profile in profiles.values()
                },
                "manageAppVersionAndBuildNumber": False,
                "thinning": "<none>",
            },
            output,
        )


def validate_icloud_environment(ipa: Path, product: str, expected: str) -> None:
    """Read the exported signature. The profile can allow both environments."""
    bundle = f"Payload/{product}.app"
    with zipfile.ZipFile(ipa) as archive, tempfile.TemporaryDirectory() as temp:
        info_path = f"{bundle}/Info.plist"
        host_path = f"{bundle}/{product}"
        names = archive.namelist()
        if names.count(info_path) != 1 or names.count(host_path) != 1:
            raise ValueError("Expected one host executable and Info.plist in the IPA")
        info = plistlib.loads(archive.read(info_path))
        if info.get("CFBundleExecutable") != product:
            raise ValueError("Unexpected host executable in the exported IPA")
        executable = Path(temp) / "host"
        with archive.open(host_path) as source, executable.open("wb") as output:
            shutil.copyfileobj(source, output)
        result = subprocess.run(
            [
                "/usr/bin/codesign",
                "-d",
                "--entitlements",
                "-",
                "--xml",
                str(executable),
            ],
            capture_output=True,
        )
    if result.returncode or not result.stdout:
        raise ValueError("Could not read the exported app’s signed entitlements")
    entitlements = plistlib.loads(result.stdout)
    key = "com.apple.developer.icloud-container-environment"
    if (
        not isinstance(entitlements, dict)
        or key not in entitlements
        or entitlements[key] != expected
    ):
        raise ValueError(f"The exported app must use the {expected} iCloud environment")
