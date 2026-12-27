"""Read explicit product and target links from SwiftPM's evaluated Package.swift."""

import json
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory


def _evaluate(manifest):
    if manifest.name != "Package.swift" or not manifest.is_file():
        raise ValueError(f"expected a Package.swift at {manifest}")
    # An ordinary dump creates .build in the package, even for a read-only check.
    with TemporaryDirectory() as scratch:
        output = subprocess.check_output(
            [
                "swift",
                "package",
                "--package-path",
                str(manifest.parent),
                "--scratch-path",
                scratch,
                "dump-package",
            ],
            cwd=manifest.parent,
        )
    return json.loads(output)


def _dependency(entry):
    if not isinstance(entry, dict) or len(entry) != 1:
        raise ValueError(f"expected one dependency kind, got {entry!r}")
    kind, parts = next(iter(entry.items()))
    if not isinstance(parts, list) or not parts:
        raise ValueError(f"invalid {kind} dependency")
    return kind, parts


def _name(value):
    if not isinstance(value, str) or not value.strip():
        raise ValueError("missing target or package name")
    return value


def _graph(package):
    if not isinstance(package["dependencies"], list) or not isinstance(
        package["targets"], list
    ):
        raise ValueError("expected SwiftPM dependencies and targets")
    packages = {}
    for dependency in package["dependencies"]:
        kind, parts = _dependency(dependency)
        if len(parts) != 1 or not isinstance(parts[0], dict):
            raise ValueError(f"expected one {kind} package")
        identity = _name(parts[0]["identity"]).lower()
        alias = parts[0].get("nameForTargetDependencyResolutionOnly")
        if alias is not None and _name(alias).lower() != identity:
            raise ValueError(
                f"use the package identity {identity} instead of alias {alias}"
            )
        if kind not in ("fileSystem", "sourceControl") or identity in packages:
            raise ValueError(f"unsupported or ambiguous package {identity}")
        if kind == "fileSystem":
            packages[identity] = None
        else:
            remote = parts[0]["location"]["remote"]
            if not isinstance(remote, list) or len(remote) != 1:
                raise ValueError(f"ambiguous remote package {identity}")
            packages[identity] = _name(remote[0]["urlString"])

    targets = {}
    for target in package["targets"]:
        name = _name(target["name"])
        if name in targets:
            raise ValueError(f"duplicate target {name}")
        siblings, products = set(), set()
        if not isinstance(target["dependencies"], list):
            raise ValueError(f"malformed dependencies for {name}")
        for dependency in target["dependencies"]:
            kind, parts = _dependency(dependency)
            if kind == "target":
                siblings.add(_name(parts[0]))
            elif kind == "product":
                _name(parts[0])
                identity = _name(parts[1]).lower()
                if identity not in packages:
                    raise ValueError(f"{name} links unknown package {identity}")
                if packages[identity] is not None:
                    products.add(identity)
            else:
                raise ValueError(
                    f"{name} uses {kind} dependency {parts[0]!r}. "
                    "Use an explicit .target or .product with a package."
                )
        kind = target["type"]
        if kind not in (
            "regular",
            "executable",
            "test",
            "macro",
            "system",
            "binary",
            "plugin",
        ):
            raise ValueError(f"unexpected SwiftPM target type for {name}: {kind!r}")
        targets[name] = (kind, siblings, products)
    return targets, packages


def packages_for(manifest: Path, roots):
    """Map each linked identity to its repository and identify the shipped subset."""
    package = _evaluate(manifest)
    try:
        targets, packages = _graph(package)
    except (KeyError, TypeError, IndexError) as error:
        raise ValueError(f"malformed SwiftPM output for {manifest}") from error

    linked = set()
    for name, (_, siblings, products) in targets.items():
        if missing := siblings - targets.keys():
            raise ValueError(f"{name} references unknown targets {sorted(missing)}")
        linked.update(products)
    if missing := set(roots) - targets.keys():
        raise ValueError(f"shippedFrom lists unknown targets {sorted(missing)}")
    if not linked:
        raise ValueError(f"no linked packages in {manifest}")

    # Macro implementations run on the compiler host. Their dependencies only
    # ship if a non-macro path also reaches them.
    shipped = set()
    seen = set()
    pending = list(roots)
    while pending:
        name = pending.pop()
        if name in seen:
            continue
        seen.add(name)
        kind, siblings, products = targets[name]
        if kind != "macro":
            shipped.update(products)
            pending.extend(siblings)
    return {identity: packages[identity] for identity in linked}, shipped
