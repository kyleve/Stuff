# /// script
# requires-python = ">=3.12,<3.13"
# dependencies = ["import-linter==2.18", "grimp==3.21"]
# ///
"""Check Python source coverage, cycles and static dependencies in Tools and RegionKit."""

from graphlib import CycleError, TopologicalSorter
from pathlib import Path
import subprocess
import sys

import grimp

from Tools.repository import checkout_files, repository_root


REGIONKIT = "Apple.Apps.Where.RegionKit.Tools"
ROOTS = ("Tools", REGIONKIT)


def module_sources(root):
    sources = {}
    for path in checkout_files(root, *(package.replace(".", "/") for package in ROOTS)):
        if not path.endswith(".py"):
            continue
        source = root / path
        if not source.is_file() or source.resolve() != source:
            raise ValueError(f"Missing or linked Python source: {path}")
        relative = Path(path)
        module = (
            relative.parent
            if relative.name == "__init__.py"
            else relative.with_suffix("")
        )
        # Grimp skips Owner.Tests.py, but the directory Owner/Tests can
        # still contribute the same dotted name to the graph.
        if any("." in part for part in module.parts):
            raise ValueError(f"Ambiguous Python module path: {path}")
        name = ".".join(module.parts)
        if name in sources:
            raise ValueError(f"Duplicate module {name}: {sources[name]} and {path}")
        sources[name] = path
    for package in ROOTS:
        if not any(name.startswith(package + ".") for name in sources):
            raise ValueError(f"No Python sources found under {package}")
    return sources


def check_modules(root):
    sources = module_sources(root)
    graph = grimp.build_graph(*ROOTS, include_external_packages=True, cache_dir=None)
    # The graph also contains implicit namespace packages. Counts alone can
    # hide missing files, especially below a new __init__.py.
    missing = sorted(sources[name] for name in sources.keys() - graph.modules)
    if missing:
        raise ValueError(
            "Python sources missing from import graph:\n" + "\n".join(missing)
        )

    imports = {name: graph.find_modules_directly_imported_by(name) for name in sources}
    try:
        TopologicalSorter(imports).prepare()
    except CycleError as error:
        # graphlib follows predecessors in reverse import order.
        cycle = " -> ".join(reversed(error.args[1]))
        raise ValueError(f"Python module cycle: {cycle}") from error
    print(
        f"Checked {len(sources)} Python sources in Tools and RegionKit for module cycles.",
        flush=True,
    )
    return imports


def check_ipa_imports(imports):
    package = "Tools.InstallerKit.ipa"

    def inside_reader(name):
        return name == package or name.startswith(package + ".")

    for module in sorted(name for name in imports if inside_reader(name)):
        for dependency in sorted(imports[module]):
            if inside_reader(dependency):
                continue
            if dependency.partition(".")[0] not in sys.stdlib_module_names:
                raise ValueError(
                    f"IPA reader requires only the standard library: {module} -> {dependency}"
                )


# Direct imports between owners. Import Linter checks transitive isolation
# and protects the bundle implementation, including from its own callers' tests.
REGION_IMPORTS = {
    "": set(),
    "command": {"bundle", "candidate", "gis.europe", "installer", "release_format"},
    "candidate": {"bundle", "gis.north_america", "release_format"},
    "installer": {"bundle", "release_format"},
    "bundle": {"release_format", "tiny_wkb"},
    "gis": {"release_format", "tiny_wkb"},
    "release_format": set(),
    "tiny_wkb": set(),
}
GIS_LIBRARIES = {"numpy", "pyproj", "shapefile", "shapely"}


def check_region_imports(imports):
    for module, dependencies in imports.items():
        if module != REGIONKIT and not module.startswith(REGIONKIT + "."):
            continue
        name = module[len(REGIONKIT) :].lstrip(".")
        owner = name.partition(".")[0]
        # Python runs gis/__init__.py before either adapter. Grimp sees
        # only explicit imports, so a shared initializer must stay empty.
        if name == "gis" and dependencies:
            raise ValueError(
                f"Keep the RegionKit GIS initializer free of imports: {module}"
            )
        tests = owner == "Tests"
        if not tests and owner not in REGION_IMPORTS:
            raise ValueError(f"Unassigned RegionKit module: {module}")
        for dependency in sorted(dependencies):
            if dependency.startswith(REGIONKIT + "."):
                local = dependency.removeprefix(REGIONKIT + ".")
                if tests or local in REGION_IMPORTS[owner]:
                    continue
                if owner in ("bundle", "gis") and local.startswith(owner + "."):
                    continue
            elif dependency in sys.stdlib_module_names:
                continue
            elif owner == "gis" or name.startswith("Tests.GIS."):
                if dependency in GIS_LIBRARIES:
                    continue
                if name == "gis.europe" and dependency == "pyarrow":
                    continue
            raise ValueError(f"Disallowed RegionKit import: {module} -> {dependency}")


def main():
    root = repository_root(__file__)
    try:
        imports = check_modules(root)
        check_ipa_imports(imports)
        check_region_imports(imports)
    except ValueError as error:
        raise SystemExit(str(error)) from error
    return subprocess.run(
        ["lint-imports", "--no-cache", ".importlinter"], cwd=root
    ).returncode


if __name__ == "__main__":
    raise SystemExit(main())
