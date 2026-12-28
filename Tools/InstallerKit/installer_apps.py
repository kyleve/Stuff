"""Trusted app registrations for shared installer publication."""

import argparse
from collections.abc import Mapping
from dataclasses import dataclass
import os
import sys
import json
from pathlib import Path
import re
from types import MappingProxyType
from typing import Optional

from Tools.InstallerKit.Catalog.src.installer_catalog.registration import (
    AppPresentation,
    registered_sites,
    validate_app_id,
)
from Tools.repository import repository_root


REGISTRY = repository_root(__file__) / ".github/installer-apps.json"


@dataclass(frozen=True)
class InstallerApp:
    id: str
    name: str
    bundle_identifier: str
    bundle_path: str
    signed_bundles: tuple
    required_info: Mapping[str, str]
    presentation: AppPresentation
    source_directory: Optional[str] = None

    @property
    def enable_variable(self):
        return f"{self.id.upper().replace('-', '_')}_DISTRIBUTION_ENABLED"

    @property
    def metadata(self):
        return {
            "id": self.id,
            "name": self.name,
            "bundleIdentifier": self.bundle_identifier,
        }


def load_apps(path=REGISTRY):
    """Load from the trusted controller checkout, never from the IPA or PR receipt."""
    values = json.loads(path.read_text())
    sites = registered_sites(values)
    apps = {}
    for value in values:
        bundle = value["bundlePath"]
        if not re.fullmatch(r"Payload/[A-Za-z0-9_-]+\.app", bundle):
            raise ValueError("Invalid IPA app bundle path")
        extensions = value["signedExtensions"]
        if (
            not isinstance(extensions, list)
            or not all(
                isinstance(name, str) and re.fullmatch(r"[A-Za-z0-9_-]+", name)
                for name in extensions
            )
            or len(extensions) != len(set(extensions))
        ):
            raise ValueError("Signed extensions require unique bundle names")
        signed = (bundle, *(f"{bundle}/PlugIns/{name}.appex" for name in extensions))
        source = value.get("sourceDirectory")
        if source is not None and (
            not isinstance(source, str)
            or not re.fullmatch(r"[A-Za-z0-9_-]+(?:/[A-Za-z0-9_-]+)*", source)
        ):
            raise ValueError("Source directory must be a safe repository-relative path")
        info = value["requiredInfo"]
        if not isinstance(info, dict) or not all(
            isinstance(k, str) and isinstance(v, str) for k, v in info.items()
        ):
            raise ValueError(
                "Expected app metadata must contain string keys and values"
            )
        apps[value["id"]] = InstallerApp(
            value["id"],
            value["name"],
            value["bundleIdentifier"],
            bundle,
            signed,
            # Catalog freshness checks can run between inspecting the run and product.
            # Keep the trusted requirements fixed throughout the inspection.
            MappingProxyType(info),
            sites[value["id"]].presentation,
            source,
        )
    return apps


def load_app(app_id, path=REGISTRY):
    validate_app_id(app_id)
    apps = load_apps(path)
    if app_id not in apps:
        raise ValueError(f"Unregistered installer app: {app_id}")
    return apps[app_id]


SIGNING_REGISTRY = REGISTRY.with_name("installer-signing-apps.json")


@dataclass(frozen=True)
class ArchiveProduct:
    app: InstallerApp
    name: str
    icloud_environment: Optional[str]


def archive_product(app_id, apps_path=REGISTRY, signing_path=SIGNING_REGISTRY):
    """Resolve the registered export name and expected iCloud environment."""
    app = load_app(app_id, apps_path)
    descriptor = json.loads(signing_path.read_text())[app_id]
    return signing_product(app, descriptor)


def signing_product(app: InstallerApp, descriptor: dict) -> ArchiveProduct:
    """Validate the export against the same registration used for signing."""
    product = descriptor["product"]
    if not isinstance(product, str) or not re.fullmatch(r"[A-Za-z0-9_-]+", product):
        raise ValueError("Invalid archive product name")
    if app.bundle_path != f"Payload/{product}.app":
        raise ValueError("Signing product does not match the registered IPA bundle")
    environment = descriptor.get("icloud_environment")
    if "icloud_environment" in descriptor and environment not in (
        "Development",
        "Production",
    ):
        raise ValueError("Invalid signing iCloud environment")
    return ArchiveProduct(app, product, environment)


def enabled_apps(variables, apps_path=REGISTRY, signing_path=SIGNING_REGISTRY):
    """The label opts into enabled registrations, never infers an app from PR text."""
    selected = []
    for app in load_apps(apps_path).values():
        if variables.get(app.enable_variable) == "true":
            archive_product(app.id, apps_path, signing_path)
            selected.append(app.id)
    return selected


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    try:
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
