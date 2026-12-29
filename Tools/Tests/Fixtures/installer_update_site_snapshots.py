"""Generate the WebKit resource in a clean copy of the install site's inputs."""

import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

from Tools.InstallerKit.Examples.fixture_files import fixture_inputs, write_fixture
from Tools.repository import checkout_files, repository_root
from Tools.Web.astro_site import build_environment, resolve_mise


def stage_inputs(root, stage):
    # repository_root locates the *staged* project without Git metadata.
    (stage / ".git").touch()
    # Until a local rename is staged, the index still lists the old name.
    # CI must reject a checkout missing any of its declared inputs.
    deleted = set()
    if not os.environ.get("CI"):
        paths = subprocess.check_output(
            ["git", "ls-files", "--deleted", "-z"], cwd=root, text=True
        )
        deleted.update(paths.split("\0"))
    for name in fixture_inputs(checkout_files(root)):
        if name in deleted:
            continue
        source = root / name
        if source.resolve() != source or not source.is_file():
            raise ValueError(f"Missing or linked fixture input: {name}")
        target = stage / name
        target.parent.mkdir(exist_ok=True, parents=True)
        shutil.copyfile(source, target)

    # A symlink to node_modules would expose all the other workspaces. Retain
    # npm's relative links inside the copy, including the local Astro CLI.
    for name in ("node_modules", "Web/InstallerKit/node_modules"):
        modules = stage / name
        if name.startswith("Web/") and not (root / name).exists():
            continue
        if (root / name).resolve() != root / name:
            raise ValueError(f"Linked dependency directory: {name}")
        if sys.platform == "darwin":
            subprocess.run(["cp", "-cR", root / name, modules], check=True)
        else:
            shutil.copytree(root / name, modules, symlinks=True)
        for folder, dirs, files in os.walk(modules):
            for entry in dirs + files:
                path = Path(folder, entry)
                if path.is_symlink() and stage not in path.resolve().parents:
                    raise ValueError(f"Dependency link escapes fixture inputs: {path}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    try:
        with tempfile.TemporaryDirectory(prefix="webkit-") as directory:
            stage = Path(directory).resolve()
            stage_inputs(repository_root(__file__), stage)
            env = dict(build_environment(), MISE_STATE_DIR=str(stage / ".state"))
            subprocess.run(
                [resolve_mise(), "trust", ".mise.toml"],
                env=env,
                cwd=stage,
                capture_output=True,
                check=True,
            )
            # Strip PYTHONPATH, user site packages and Xcode's source paths.
            # Even the caller's output can point back into the real checkout.
            result = stage / "pages.json"
            subprocess.run(
                [
                    sys.executable,
                    "-ESB",
                    "-m",
                    "Tools.InstallerKit.Examples.installer_update_site_snapshots",
                    "--output",
                    result,
                ],
                cwd=stage,
                env=env,
                check=True,
            )
            write_fixture(args.output, result.read_bytes())
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        print(f"error: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
