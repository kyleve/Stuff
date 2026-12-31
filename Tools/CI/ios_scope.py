"""Translate the original request and source inventory into physical actions."""

from __future__ import annotations

from dataclasses import dataclass
import re

from Tools.Apple.artifacts import FULL, GROUP, SNAPSHOTS, UNIT, unique
from Tools.repository import PROJECT_MANIFESTS
from Tools.Testing.grouped_tests import grouped_bundles
from Tools.Testing.snapshot_shards import execution_partition, load_plan
from Tools.Testing.test_targets import declarations


def roles(layout):
    """The verifier checks job membership and the per-index receipts independently."""
    if layout == "none":
        return set()
    if layout == "serial":
        return {"build-ios-tests"}
    if layout == "sharded":
        return {"build-ios-tests", "test-ios", "snapshot"}
    raise ValueError(f"Unknown iOS layout: {layout}")


def names(targets):
    return unique(target.split("/", 1)[1] for target in targets)


@dataclass(frozen=True)
class Scope:
    apps: set[str]
    extensions: set[str]
    units: set[str]
    images: set[str]
    members: set[str]
    install_npm: bool

    @property
    def grouped(self):
        return bool(self.units & self.members)

    @property
    def unit_scheme(self):
        return FULL if self.grouped else UNIT

    @property
    def unit_products(self):
        return (self.units - self.members) | {GROUP} if self.grouped else self.units

    @property
    def products(self):
        return self.apps | self.extensions | self.unit_products | self.images

    @property
    def schemes(self):
        actions = {}
        if self.units:
            actions[self.unit_scheme] = self.unit_products
        if self.images:
            actions[SNAPSHOTS] = self.images
        return actions

    def assignments(self, root, layout):
        """Derive the required union independently of any worker report."""
        if layout == "none":
            if self.products:
                raise ValueError("Cannot omit required iOS products")
            return {}
        if not self.apps or layout not in ("serial", "sharded"):
            raise ValueError("Missing build or invalid iOS layout")
        if layout != "serial" and not self.images:
            raise ValueError("No images to distribute")
        if not self.schemes:
            return {}
        result = {"units": names(self.units)}
        if self.images:
            _, shards = execution_partition(
                load_plan(root / ".circleci/snapshot-shards.json"), root
            )
            selected = names(self.images)
            images = [
                [s for s in shard if s.partition("/")[0] in selected]
                for shard in shards
            ]
            if layout == "serial":
                images = [sum(images, [])]
            suites = unique(s for shard in images for s in shard)
            if {s.partition("/")[0] for s in suites} != selected:
                raise ValueError("Incomplete snapshot inventory")
            result.update(
                {f"snapshots-{index}": set(shard) for index, shard in enumerate(images)}
            )
        return result


def inventory(root):
    apps, extensions, units, images = set(), set(), set(), set()
    for path in PROJECT_MANIFESTS:
        for name, statement in declarations((root / path).read_text()).items():
            # The independent inventory also runs on Linux. Exclude only an
            # explicit Mac-only destination, never a mixed iOS/Catalyst app.
            if re.match(
                r'\.target\(\s*name:\s*"\w+"\s*,\s*destinations:\s*\[\s*\.mac\s*,?\s*\]\s*,',
                statement,
            ):
                continue
            identifier = f"{path.parent}/{name}"
            if statement.startswith("unitTests(") or re.search(
                r"\bproduct:\s*\.(unitTests|uiTests)\b", statement
            ):
                (images if name.endswith("SnapshotTests") else units).add(identifier)
            elif re.search(r"\bproduct:\s*\.app\b", statement):
                apps.add(identifier)
            elif re.search(r"\bproduct:\s*\.appExtension\b", statement):
                extensions.add(identifier)
            else:
                raise ValueError(f"Unknown project product {identifier}")
    members = {f"Tests/{n}" for n in grouped_bundles(root)}
    if not (apps and units and images and members <= units):
        raise ValueError("Incomplete or inconsistent native inventory")
    names(units | images)
    return Scope(apps, extensions, units, images, members, install_npm=True)


def resolve(source: Scope, work, layout):
    """The full bootstrap deliberately contains no planner-derived inventory."""
    mode = work["mode"]
    if mode == "full":
        if layout == "serial":
            raise ValueError("Full iOS requires the full layout")
        return source
    if mode == "empty":
        left, right = work["inputs"]
        if (
            layout != "none"
            or not left
            or left != right
            or not work["paths"]
            or any(
                work[k]
                for k in ("apps", "products", "images", "units", "prerequisites")
            )
        ):
            raise ValueError("Invalid zero-build proof")
        return Scope(set(), set(), set(), set(), set(), install_npm=False)
    if mode != "focused":
        raise ValueError("Invalid iOS scope")

    def selected(key, available):
        values = unique(work[key])
        if not values <= available:
            raise ValueError(f"Unexpected {key}: {values - available}")
        return values

    scope = Scope(
        selected("apps", source.apps),
        source.extensions & work["products"].keys(),
        selected("units", source.units),
        selected("images", source.images),
        source.members,
        install_npm=work["installNpm"],
    )
    if not scope.apps or scope.products != work["products"].keys():
        raise ValueError("Inconsistent native products")
    return scope
