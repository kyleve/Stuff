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
    index_sites,
    validate_app_id,
)
from Tools.json_objects import decode_object
from Tools.repository import repository_root


ROOT = repository_root(__file__)
ENROLLMENT = Path(".installerkit/apps.json")
PRODUCTS = Path("Apple/Apps")
COMPONENT = re.compile(r"[A-Za-z0-9_-]+")


def checkout_file(root, relative):
    """Check each component before opening a trusted file, including linked parents."""
    path = root
    for part in relative.parts:
        # A case-insensitive Mac can open a misspelling that breaks Pages on Linux.
        if not path.is_dir() or part not in os.listdir(path):
            raise ValueError(
                f"Missing installer file or incorrect capitalization: {root / relative} (check {part})"
            )
        path /= part
        if path.is_symlink():
            raise ValueError(f"Installer settings and artwork cannot use links: {path}")
    if not path.is_file():
        raise ValueError(f"Expected a regular file at {path}")
    return path


def checkout_reader(root=ROOT):
    return lambda path: checkout_file(root, path).read_bytes()


def read_json(read, path, decode=decode_object):
    data = read(path)
    try:
        return decode(data)
    except ValueError as error:
        raise ValueError(f"{path}: {error}") from error


def product_settings(read):
    """Enroll only listed products, whether reading a checkout or a single main SHA."""
    products = read_json(read, ENROLLMENT, json.loads)
    if not isinstance(products, list) or not products:
        raise ValueError(f"Expected a nonempty product list at {ENROLLMENT}")
    directories = {}
    for product in products:
        if not isinstance(product, str) or not COMPONENT.fullmatch(product):
            raise ValueError(f"Invalid product in {ENROLLMENT}: {product!r}")
        if product.casefold() in directories:
            raise ValueError(f"Duplicate product in {ENROLLMENT}: {product}")
        directories[product.casefold()] = PRODUCTS / product

    entries = {
        directory: read_json(read, directory / ".installerkit/app.json")
        for directory in directories.values()
    }
    # Validate product-relative paths before joining them to the repository root.
    index_sites(entries.items())
    return entries


@dataclass(frozen=True)
class InstallerApp:
    id: str
    name: str
    bundle_identifier: str
    bundle_path: str
    signed_bundles: tuple
    required_info: Mapping[str, str]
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


@dataclass(frozen=True)
class Registration:
    """Keep the original fields for setup alongside the validated distribution app."""

    directory: Path
    fields: dict
    app: InstallerApp

    def signing(self, read):
        return read_json(read, self.directory / ".installerkit/signing.json")


def artwork_paths(directory, fields):
    site = fields.get("site", {})
    return {key: directory / site[key] for key in ("icon", "darkIcon") if site.get(key)}


def registrations(read):
    entries = product_settings(read)
    # Settings and declared artwork can both land before the source. A parent
    # of either file would make a settings-only product appear ready to build.
    parents = set()
    for directory, fields in entries.items():
        settings = directory / ".installerkit/app.json"
        for path in (settings, *artwork_paths(directory, fields).values()):
            parents.update(str(parent).casefold() for parent in path.parents)

    result = {}
    for directory, fields in entries.items():
        try:
            app = distribution_app(fields, parents)
        except (KeyError, ValueError, TypeError) as error:
            raise ValueError(f"{directory}/.installerkit/app.json: {error}") from error
        result[app.id] = Registration(directory, fields, app)
    return result


def registration(app_id, read):
    validate_app_id(app_id)
    apps = registrations(read)
    if app_id not in apps:
        raise ValueError(f"Unregistered installer app: {app_id}")
    return apps[app_id]


def distribution_app(value, settings_parents):
    """Only archive and publication readers need the IPA requirements."""
    bundle = value["bundlePath"]
    if not re.fullmatch(r"Payload/[A-Za-z0-9_-]+\.app", bundle):
        raise ValueError("invalid IPA app bundle path")
    extensions = value["signedExtensions"]
    if (
        not isinstance(extensions, list)
        or not all(
            isinstance(name, str) and COMPONENT.fullmatch(name) for name in extensions
        )
        or len(extensions) != len(set(extensions))
    ):
        raise ValueError("signed extensions require unique bundle names")
    signed = (bundle, *(f"{bundle}/PlugIns/{name}.appex" for name in extensions))
    source = value.get("sourceDirectory")
    if source is not None:
        if not isinstance(source, str) or not all(
            COMPONENT.fullmatch(part) for part in source.split("/")
        ):
            raise ValueError("expected a safe repository-relative sourceDirectory")
        if source.casefold() in settings_parents:
            raise ValueError(
                "sourceDirectory must be separate from settings and artwork"
            )
    info = value["requiredInfo"]
    if not isinstance(info, dict) or not all(
        isinstance(k, str) and isinstance(v, str) for k, v in info.items()
    ):
        raise ValueError("requiredInfo must contain string keys and values")
    return InstallerApp(
        value["id"],
        value["name"],
        value["bundleIdentifier"],
        bundle,
        signed,
        # Catalog freshness checks can run between inspecting the run and product.
        # Setup retains the original JSON. Freeze a separate copy for inspection.
        MappingProxyType(info.copy()),
        source,
    )


def load_app(app_id, root=ROOT):
    return registration(app_id, checkout_reader(root)).app


@dataclass(frozen=True)
class ArchiveProduct:
    app: InstallerApp
    name: str
    icloud_environment: Optional[str]


def archive_product(app_id, root=ROOT):
    """Resolve the registered export name and expected iCloud environment."""
    read = checkout_reader(root)
    entry = registration(app_id, read)
    return signing_product(entry.app, entry.signing(read))


def signing_product(app: InstallerApp, descriptor: dict) -> ArchiveProduct:
    """Validate the export against the same registration used for signing."""
    product = descriptor.get("product")
    if not isinstance(product, str) or not COMPONENT.fullmatch(product):
        raise ValueError(f"{app.id}: Invalid archive product name")
    if app.bundle_path != f"Payload/{product}.app":
        raise ValueError(
            f"{app.id}: Signing product does not match the registered IPA bundle"
        )
    environment = descriptor.get("icloud_environment")
    if "icloud_environment" in descriptor and environment not in (
        "Development",
        "Production",
    ):
        raise ValueError(f"{app.id}: Invalid signing iCloud environment")
    return ArchiveProduct(app, product, environment)


def enabled_apps(variables, root=ROOT):
    """The label opts into enabled registrations, never infers an app from PR text."""
    selected = []
    read = checkout_reader(root)
    for entry in registrations(read).values():
        app = entry.app
        if variables.get(app.enable_variable) == "true":
            signing_product(app, entry.signing(read))
            selected.append(app)
    return selected


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    try:
        apps = enabled_apps(json.loads(os.environ.get("INSTALLER_VARIABLES", "{}")))
        selected = [app.id for app in apps]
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
