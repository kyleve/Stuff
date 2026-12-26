"""Read schema-3 catalogs offline and compare identities across builds."""

from dataclasses import dataclass
import re

from Tools.InstallerKit.Registry.Sources.installer_apps import validate_metadata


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


def build_id(run, attempt):
    if (
        not str(run).isdigit()
        or not str(attempt).isdigit()
        or int(run) < 1
        or int(attempt) < 1
    ):
        raise ValueError("A positive GitHub run ID and attempt are required")
    return {"run": int(run), "attempt": int(attempt)}


def build_order(value):
    return value["run"], value["attempt"]


def app_in(catalog, app_id):
    return next((app for app in catalog["apps"] if app["id"] == app_id), None)


def channel_in(catalog, app_id, name):
    app = app_in(catalog, app_id)
    return (
        next((channel for channel in app["channels"] if channel["name"] == name), None)
        if app
        else None
    )


def read_catalog(value):
    if value.get("schemaVersion") != 3 or not isinstance(value.get("apps"), list):
        raise ValueError("Unsupported update catalog")
    ids, bundles = set(), set()
    for app in value["apps"]:
        validate_metadata(app)
        if app["id"] in ids or app["bundleIdentifier"] in bundles:
            raise ValueError("Duplicate installer app or bundle identifier")
        ids.add(app["id"])
        bundles.add(app["bundleIdentifier"])
        names = [channel["name"] for channel in app["channels"]]
        if len(names) != len(set(names)):
            raise ValueError("Duplicate update channels")
        for channel in app["channels"]:
            if "buildStatus" in channel:
                BuildStatus.read(channel["buildStatus"])
    return value
