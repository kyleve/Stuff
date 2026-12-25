"""Prepare the host-only SwiftPM package used by ./test PeriscopeMacrosTests."""

import errno
import hashlib
import json
import os
from pathlib import Path
import sys
import tempfile

from Tools.repository import repository_root


MACROS = Path("Apple/Shared/Periscope/PeriscopeMacros")

# Filter the evaluated package so the root manifest still owns both targets,
# including their SwiftSyntax products, platform conditions and settings.
HOST_FILTER = """
package.products.removeAll()
package.targets.removeAll { !["PeriscopeMacros", "PeriscopeMacrosTests"].contains($0.name) }
package.dependencies.removeAll {
    guard case let .sourceControl(_, location, _) = $0.kind else { return true }
    return location != "https://github.com/swiftlang/swift-syntax"
}
"""


def prepare_package(root: Path) -> Path:
    manifest = (root / "Package.swift").read_bytes() + HOST_FILTER.encode()
    pins = json.loads((root / "Package.resolved").read_bytes())["pins"]
    syntax = [pin for pin in pins if pin["identity"] == "swift-syntax"]
    if len(syntax) != 1:
        raise ValueError("Expected one swift-syntax pin in Package.resolved")
    # The v3 originHash describes the full graph. v2 preserves the exact pin
    # without claiming the filtered manifest has the same dependency graph.
    lockfile = json.dumps({"version": 2, "pins": syntax}, indent=2).encode() + b"\n"
    for directory in ("Sources", "Tests"):
        if not (root / MACROS / directory).is_dir():
            raise ValueError(f"Missing {MACROS / directory}")

    # Publish both inputs together. Concurrent runs with identical inputs can
    # share the package and SwiftPM's separately locked scratch directory.
    parent = root / ".build/periscope-macro-tests"
    package = parent / hashlib.sha256(manifest + lockfile).hexdigest()
    if parent.parent.is_symlink() or parent.is_symlink() or package.is_symlink():
        raise ValueError(f"Unexpected symlink in macro package path {package}")
    if not package.exists():
        parent.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(dir=parent) as staging:
            staged = Path(staging)
            (staged / "Package.swift").write_bytes(manifest)
            (staged / "Package.resolved").write_bytes(lockfile)
            link = staged / MACROS
            link.parent.mkdir(parents=True)
            link.symlink_to(os.path.relpath(root / MACROS, link.parent))
            try:
                staged.rename(package)
            except OSError as error:
                if error.errno not in (errno.EEXIST, errno.ENOTEMPTY):
                    raise
    # A previous run or a competing writer may have left different inputs.
    # Never hand SwiftPM a stale manifest, pin or copy of the source tree.
    if (
        (package / "Package.swift").read_bytes() != manifest
        or (package / "Package.resolved").read_bytes() != lockfile
        or (package / MACROS).resolve() != (root / MACROS).resolve()
    ):
        raise ValueError(f"Unexpected contents in generated macro package {package}")
    return package


if __name__ == "__main__":
    try:
        root = repository_root(__file__)
        print(prepare_package(root).relative_to(root))
    except (OSError, ValueError, KeyError, TypeError) as error:
        sys.exit(f"error: cannot prepare PeriscopeMacrosTests package: {error}")
