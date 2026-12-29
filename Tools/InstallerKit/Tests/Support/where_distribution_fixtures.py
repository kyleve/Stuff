"""Where Development signing fixtures and fake processes; no real credentials or devices.

The fixed app, extension, and export names model Apple/Apps/Where/archive's contract.
Keep these expected values independent of the production command's implementation.
"""

from datetime import datetime
import plistlib
from types import MappingProxyType
import zipfile

from Tools.InstallerKit.installer_apps import InstallerApp


SHA = "a" * 40
# Each case changes just one fact about an otherwise valid Where export.
RUN_MISMATCHES = {
    "InstallerAppID": "throw",
    "InstallerGitSHA": "b" * 40,
    "InstallerRepositoryURL": "https://github.com/fixture/Other",
    "InstallerChannel": "main",
    "InstallerRun": "99",
    "InstallerAttempt": "3",
    "InstallerFeedURL": "https://fixture.github.io/Other/updates.json",
}
PRODUCT_MISMATCHES = {
    "CFBundleIdentifier": "com.stuff.where",
    "WhereAudience": "beta",
    "WhereConfiguration": "Release",
    "WhereSwiftOptimizationLevel": "-Onone",
    "InstallerGitStatus": "dirty",
}
WIDGET_PROFILE = "Payload/Where.app/PlugIns/WhereWidgets.appex/embedded.mobileprovision"

TARGET_NAMES = ("Where", "WhereWidgets", "WhereShareExtension")
BUNDLE_IDS = (
    "com.stuff.where.development",
    "com.stuff.where.development.widgets",
    "com.stuff.where.development.share",
)

WHERE_APP = InstallerApp(
    id="where",
    name="Where Dev",
    bundle_identifier=BUNDLE_IDS[0],
    bundle_path="Payload/Where.app",
    signed_bundles=(
        "Payload/Where.app",
        "Payload/Where.app/PlugIns/WhereWidgets.appex",
        "Payload/Where.app/PlugIns/WhereShareExtension.appex",
    ),
    required_info=MappingProxyType(
        {
            "WhereAudience": "development",
            "WhereConfiguration": "Debug",
            "WhereSwiftOptimizationLevel": "-O",
        }
    ),
)


def profile(index):
    digit = str(index + 1)
    return {
        "UUID": f"{digit * 8}-{digit * 4}-{digit * 4}-{digit * 4}-{digit * 12}",
        "TeamIdentifier": ["TESTTEAM01"],
        "ApplicationIdentifierPrefix": ["TESTTEAM01"],
        "ExpirationDate": datetime(2099, 1, 1),
        "ProvisionedDevices": ["fixture-device"],
        "Entitlements": {
            "get-task-allow": False,
            "application-identifier": f"TESTTEAM01.{BUNDLE_IDS[index]}",
        },
    }


def publication_stamps(run="12", attempt="1"):
    """Where PR 42 at the original archive attempt, independent of signing setup."""
    return {
        "InstallerRepositoryURL": "https://github.com/fixture/Stuff",
        "InstallerChannel": "pr-42",
        "InstallerRun": run,
        "InstallerAttempt": attempt,
        "InstallerFeedURL": "https://fixture.github.io/Stuff/updates.json",
    }


def write_ipa(path, changes=None, omit=None):
    info = {
        "CFBundleIdentifier": BUNDLE_IDS[0],
        "CFBundleVersion": "1",
        "CFBundleShortVersionString": "0.9.2",
        "MinimumOSVersion": "27.0",
        **WHERE_APP.required_info,
        "WhereGitStatus": "clean",
        "WhereGitSHA": SHA[:12],
        "InstallerAppID": WHERE_APP.id,
        "InstallerGitStatus": "clean",
        "InstallerGitSHA": SHA,
    }
    info.update(changes or {})
    with zipfile.ZipFile(path, "w") as archive:
        archive.writestr(f"{WHERE_APP.bundle_path}/Info.plist", plistlib.dumps(info))
        for bundle in WHERE_APP.signed_bundles:
            for resource in (
                "embedded.mobileprovision",
                "_CodeSignature/CodeResources",
            ):
                name = f"{bundle}/{resource}"
                if name != omit:
                    archive.writestr(name, b"fixture signing resource")
