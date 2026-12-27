"""Tuist accepts transitive imports through external packages, including ours."""

import json
from pathlib import Path
import subprocess
import sys

from Tools.repository import repository_root
from Tools.Testing.test_targets import (
    direct_dependencies,
    declarations,
    read_projects,
    target_sources,
)


def swift_imports(paths):
    swift = Path(
        subprocess.check_output(["xcrun", "--find", "swift"], text=True).strip()
    )
    modules = swift.parents[1] / "lib/swift/host"
    scanner = Path(__file__).with_name("SwiftImports.swift")
    return json.loads(
        subprocess.check_output(
            [swift, "-I", modules, "-L", modules, scanner],
            input=json.dumps(sorted(paths)),
            text=True,
        )
    )


def missing_dependencies(root, package, package_sources, projects):
    direct = direct_dependencies(package, *projects)
    owners = {}
    # SwiftPM knows which files are sources, including target exclusions.
    for target in package_sources:
        for source in target["sources"]:
            if source.endswith(".swift"):
                path = root / target["path"] / source
                owners.setdefault(str(path), set()).add("package:" + target["name"])
    for project in projects:
        for name, declaration in declarations(project).items():
            for pattern in target_sources(declaration):
                if pattern.endswith("/**"):
                    pattern += "/*.swift"
                for path in root.glob(pattern):
                    if path.suffix == ".swift":
                        owners.setdefault(str(path), set()).add("target:" + name)

    known = {node.split(":")[1] for node in direct}.union(*direct.values())

    errors = []
    for path, imports in swift_imports(owners).items():
        for node in owners[path]:
            name = node.split(":")[1]
            for module in known.intersection(imports) - direct[node] - {name}:
                errors.append(
                    f"{Path(path).relative_to(root)}: {name} must declare {module}"
                )
    return sorted(errors)


def main():
    root = repository_root(__file__)
    package_sources = json.loads(
        subprocess.check_output(
            ["swift", "package", "describe", "--type", "json"], cwd=root
        )
    )["targets"]
    package = json.loads(
        subprocess.check_output(["swift", "package", "dump-package"], cwd=root)
    )
    errors = missing_dependencies(root, package, package_sources, read_projects(root))
    for error in errors:
        print(f"error: {error}", file=sys.stderr)
    return int(bool(errors))


if __name__ == "__main__":
    try:
        sys.exit(main())
    except subprocess.CalledProcessError as error:
        sys.exit(error.returncode if error.returncode > 0 else 128 - error.returncode)
    except (OSError, ValueError) as error:
        sys.exit(f"direct imports: {error}")
