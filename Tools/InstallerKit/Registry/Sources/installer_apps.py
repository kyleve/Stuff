"""Trusted app registrations for shared installer publication."""

import argparse
from dataclasses import dataclass
import os
import sys
import json
from pathlib import Path
import re
from typing import Optional

from Tools.repository import repository_root


REGISTRY = repository_root(__file__) / ".github/installer-apps.json"


def validate_app_id(value):
    if not isinstance(value, str) or not re.fullmatch(r"[a-z][a-z0-9-]{0,63}", value):
        raise ValueError("Invalid installer app ID")
    return value


def validate_metadata(value):
    validate_app_id(value["id"])
    if not isinstance(value["name"], str) or not value["name"].strip():
        raise ValueError("An app display name is required")
    if not re.fullmatch(
        r"[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+", value["bundleIdentifier"]
    ):
        raise ValueError("Invalid app bundle identifier")


@dataclass(frozen=True)
class AppPresentation:
    """Site-only branding from the trusted registration, independent of release metadata."""

    subtitle: str
    icon: Optional[str]
    dark_icon: Optional[str]


def presentation(value):
    if (
        not isinstance(value, dict)
        or not isinstance(value.get("subtitle"), str)
        or not value["subtitle"].strip()
    ):
        raise ValueError("App site presentation requires a subtitle")
    for key in ("icon", "darkIcon"):
        path = value.get(key)
        if path is not None and (
            not isinstance(path, str)
            or not path.endswith(".png")
            or Path(path).is_absolute()
            or ".." in Path(path).parts
        ):
            raise ValueError("App artwork must be a repository-relative PNG path")
    if value.get("darkIcon") and not value.get("icon"):
        raise ValueError("Dark app artwork also requires a default icon")
    return AppPresentation(value["subtitle"], value.get("icon"), value.get("darkIcon"))


@dataclass(frozen=True)
class SiteApp:
    id: str
    name: str
    bundle_identifier: str
    presentation: AppPresentation

    @property
    def metadata(self):
        return {
            "id": self.id,
            "name": self.name,
            "bundleIdentifier": self.bundle_identifier,
        }


@dataclass(frozen=True)
class InstallerApp(SiteApp):
    signing: dict
    source_directory: str
    optional_source: bool
    required_info: dict

    def require_source(self, root):
        """An explicit build or setup request needs the host even for branch-only apps."""
        source = root.resolve() / self.source_directory
        if source.resolve() != source or not source.is_dir():
            raise ValueError(f"Missing or linked app source: {self.source_directory}")
        return source

    @property
    def product(self):
        return self.signing["product"]

    @property
    def bundle_path(self):
        return f"Payload/{self.product}.app"

    @property
    def signed_bundles(self):
        return (
            self.bundle_path,
            *(
                f"{self.bundle_path}/PlugIns/{target['name']}.appex"
                for target in self.signing["targets"][1:]
            ),
        )


def registered_presentations(values):
    """Read site inputs even for revisions with an older signing schema."""
    if not isinstance(values, list) or not values:
        raise ValueError("Expected installer app registrations")
    ids = set()
    bundles = set()
    sites = {}
    for value in values:
        validate_metadata(value)
        if value["id"] in ids or value["bundleIdentifier"] in bundles:
            raise ValueError("Duplicate installer app or bundle identifier")
        ids.add(value["id"])
        bundles.add(value["bundleIdentifier"])
        sites[value["id"]] = presentation(
            value.get("site", {"subtitle": "Development build"})
        )
    return sites


def load_site_apps(path=REGISTRY):
    """Deployment needs branding and identity even if signing is unavailable."""
    values = json.loads(path.read_text())
    sites = registered_presentations(values)
    return {
        value["id"]: SiteApp(
            value["id"], value["name"], value["bundleIdentifier"], sites[value["id"]]
        )
        for value in values
    }


def string_settings(value, field):
    if not isinstance(value, dict) or not all(
        isinstance(k, str) and k and isinstance(v, str) and v for k, v in value.items()
    ):
        raise ValueError(f"Expected {field} to contain string keys and values")
    return value


def signing_descriptor(signing):
    """The host is the product. Each additional target signs one embedded extension."""
    if not isinstance(signing, dict) or signing.keys() - {
        "host",
        "extensions",
        "scheme",
        "configuration",
        "required_settings",
        "icloud_environment",
    }:
        raise ValueError(
            "Expected signing registration with a host and optional extensions"
        )
    extensions = signing.get("extensions", [])
    if not isinstance(extensions, list):
        raise ValueError("Expected a list of signed extensions")
    targets = [signing.get("host"), *extensions]
    for target in targets:
        if (
            not isinstance(target, dict)
            or target.keys() != {"name", "environment_key"}
            or not isinstance(target["name"], str)
            or not re.fullmatch(r"[A-Za-z0-9_][A-Za-z0-9_-]*", target["name"])
            or not isinstance(target["environment_key"], str)
            or not re.fullmatch(r"TUIST_[A-Z0-9_]+_PROFILE", target["environment_key"])
        ):
            raise ValueError(
                "Expected a signing target name and profile environment key"
            )
    product = targets[0]["name"]
    descriptor = {
        "product": product,
        "targets": targets,
        "scheme": signing.get("scheme", product),
        "configuration": signing.get("configuration", "Debug"),
        "required_settings": string_settings(
            signing.get("required_settings", {}), "required_settings"
        ),
    }
    for key in ("configuration", "scheme"):
        value = descriptor[key]
        if (
            not isinstance(value, str)
            or not re.fullmatch(r"[A-Za-z0-9_][A-Za-z0-9_ -]*", value)
            or value != value.strip()
        ):
            raise ValueError(f"Invalid signing {key}")
    if "icloud_environment" in signing:
        if signing["icloud_environment"] not in ("Development", "Production"):
            raise ValueError("Invalid signing iCloud environment")
        descriptor["icloud_environment"] = signing["icloud_environment"]
    return descriptor


def load_apps(path=REGISTRY):
    """Load from the trusted controller checkout, never from the IPA or PR receipt."""
    values = json.loads(path.read_text())
    sites = registered_presentations(values)
    apps = {}
    target_names = set()
    profile_keys = set()
    for value in values:
        if value.keys() - {
            "id",
            "name",
            "bundleIdentifier",
            "signing",
            "site",
            "sourceDirectory",
            "optionalSource",
            "requiredInfo",
        }:
            raise ValueError("Unexpected installer registration fields")
        signing = signing_descriptor(value.get("signing"))
        for target in signing["targets"]:
            if (
                target["name"] in target_names
                or target["environment_key"] in profile_keys
            ):
                raise ValueError(
                    "Duplicate signing target name or profile environment key"
                )
            target_names.add(target["name"])
            profile_keys.add(target["environment_key"])
        source = value.get("sourceDirectory", f"Apple/Apps/{signing['product']}/App")
        if not isinstance(source, str) or not re.fullmatch(
            r"[A-Za-z0-9_-]+(?:/[A-Za-z0-9_-]+)*", source
        ):
            raise ValueError("Source directory must be a safe repository-relative path")
        optional = value.get("optionalSource", False)
        if not isinstance(optional, bool):
            raise ValueError("Expected optionalSource to be a boolean")
        apps[value["id"]] = InstallerApp(
            value["id"],
            value["name"],
            value["bundleIdentifier"],
            sites[value["id"]],
            signing,
            source,
            optional,
            string_settings(value.get("requiredInfo", {}), "requiredInfo"),
        )
    return apps


def load_app(app_id, path=REGISTRY):
    validate_app_id(app_id)
    apps = load_apps(path)
    if app_id not in apps:
        raise ValueError(f"Unregistered installer app: {app_id}")
    return apps[app_id]


def enabled_apps(variables, apps_path=REGISTRY):
    """The label opts into enabled registrations, never infers an app from PR text."""
    selected = []
    for app in load_apps(apps_path).values():
        variable = f"{app.id.upper().replace('-', '_')}_DISTRIBUTION_ENABLED"
        if variables.get(variable) == "true":
            selected.append(app.id)
    return selected


def descriptors():
    """Expose the controller's validated signing policy to the Ruby workflow."""
    return {
        app.id: {
            **app.signing,
            "bundleIdentifier": app.bundle_identifier,
            "sourceDirectory": app.source_directory,
            "optionalSource": app.optional_source,
        }
        for app in load_apps().values()
    }


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--output", type=Path)
    mode.add_argument("--descriptors", action="store_true")
    args = parser.parse_args(argv)
    try:
        if args.descriptors:
            print(json.dumps(descriptors()))
            return 0
        selected = enabled_apps(json.loads(os.environ.get("INSTALLER_VARIABLES", "{}")))
        output = f"apps={json.dumps(selected, separators=(',', ':'))}\n"
        with args.output.open("a") as destination:
            destination.write(output)
        print(output, end="")
    except (OSError, ValueError, KeyError, TypeError) as error:
        print(f"error: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
