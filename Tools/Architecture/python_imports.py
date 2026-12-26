# /// script
# requires-python = ">=3.12,<3.13"
# dependencies = ["import-linter==2.18", "grimp==3.21"]
# ///
"""Check coverage and module cycles before checking dependencies between packages."""

from graphlib import CycleError, TopologicalSorter
from pathlib import Path
import subprocess

import grimp

from Tools.repository import checkout_files, repository_root


def module_sources(root):
    sources = {}
    for path in checkout_files(root, "Tools"):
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
    if not sources:
        raise ValueError("No Python sources found under Tools")
    return sources


def check_modules(root):
    sources = module_sources(root)
    graph = grimp.build_graph("Tools", cache_dir=None)
    # The graph also contains implicit namespace packages. Counts alone can
    # hide missing files, especially below a new __init__.py.
    missing = sorted(sources[name] for name in sources.keys() - graph.modules)
    if missing:
        raise ValueError(
            "Python sources missing from import graph:\n" + "\n".join(missing)
        )

    imports = {
        name: graph.find_modules_directly_imported_by(name) for name in graph.modules
    }
    try:
        TopologicalSorter(imports).prepare()
    except CycleError as error:
        # graphlib follows predecessors in reverse import order.
        cycle = " -> ".join(reversed(error.args[1]))
        raise ValueError(f"Python module cycle: {cycle}") from error
    print(
        f"Checked {len(sources)} Python sources under Tools for module cycles.",
        flush=True,
    )


def main():
    root = repository_root(__file__)
    try:
        check_modules(root)
    except ValueError as error:
        raise SystemExit(str(error)) from error
    return subprocess.run(
        ["lint-imports", "--no-cache", ".importlinter"], cwd=root
    ).returncode


if __name__ == "__main__":
    raise SystemExit(main())
