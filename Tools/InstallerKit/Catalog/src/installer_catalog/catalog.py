"""Schema 3 envelope shared by the catalog writer and the site producer."""

from dataclasses import dataclass
import json
import re

from .installation import validate_channel, validate_repository, site_url
from .registration import validate_metadata


@dataclass(frozen=True)
class BuildStatus:
    """Progress for one distribution attempt, separate from installable releases."""

    state: str
    identifier: dict
    sha: str

    def metadata(self):
        if (
            self.state not in ("preparing", "failed")
            or not isinstance(self.sha, str)
            or not re.fullmatch(r"[0-9a-f]{40}", self.sha)
        ):
            raise ValueError("Invalid distribution build status")
        if not isinstance(self.identifier, dict) or any(
            type(self.identifier.get(key)) is not int or self.identifier[key] < 1
            for key in ("run", "attempt")
        ):
            raise ValueError("Invalid distribution build identity")
        return {"state": self.state, "id": self.identifier, "sha": self.sha}

    @classmethod
    def read(cls, value):
        if not isinstance(value, dict):
            raise ValueError("Distribution build status must be an object")
        status = cls(value["state"], value["id"], value["sha"])
        status.metadata()
        return status


def read_catalog(value):
    """Check the writer's envelope, including sparse channels used during publication."""
    if (
        not isinstance(value, dict)
        or type(value.get("schemaVersion")) is not int
        or value["schemaVersion"] != 3
        or not isinstance(value.get("apps"), list)
    ):
        raise ValueError("Unsupported update catalog")
    ids, bundles = set(), set()
    for app in value["apps"]:
        validate_metadata(app)
        if app["id"] in ids or app["bundleIdentifier"] in bundles:
            raise ValueError("Duplicate installer app or bundle identifier")
        ids.add(app["id"])
        bundles.add(app["bundleIdentifier"])
        if not isinstance(app["channels"], list):
            raise ValueError("Expected update channels")
        names = [channel["name"] for channel in app["channels"]]
        if len(names) != len(set(names)):
            raise ValueError("Duplicate update channels")
        for channel in app["channels"]:
            if "buildStatus" in channel:
                BuildStatus.read(channel["buildStatus"])
    return value


def validate_and_encode_feed(catalog, repository, feed_url, registrations):
    """Check what an installed app will receive before producing either output."""
    validate_repository(repository)
    site_url(feed_url)
    read_catalog(catalog)
    owners = {entry.bundle_identifier: key for key, entry in registrations.items()}
    for app in catalog["apps"]:
        registration = registrations.get(app["id"])
        bundle = app["bundleIdentifier"]
        if (registration and registration.bundle_identifier != bundle) or owners.get(
            bundle, app["id"]
        ) != app["id"]:
            raise ValueError(
                "Catalog bundle identifier differs from its registered app"
            )
        for channel in app["channels"]:
            validate_channel(app["id"], channel, repository, feed_url)

    data = json.dumps(
        catalog, ensure_ascii=False, allow_nan=False, separators=(",", ":")
    ).encode()
    # UpdateClient rejects a larger response before decoding any app.
    if len(data) > 1_000_000:
        raise ValueError("Update catalog exceeds the installed client's byte limit")
    return data
