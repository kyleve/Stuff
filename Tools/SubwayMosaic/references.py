"""Download just the Station Type rendering references and check the tracked set."""

import argparse
import os
import subprocess
import sys

from Tools.repository import MOSAIC_WORKSPACE, repository_root


SNAPSHOTS = f"{MOSAIC_WORKSPACE}/tests/browser/__Snapshots__/*.png"


def check_references(root):
    files = subprocess.check_output(
        ["git", "ls-files", "-z", "--", SNAPSHOTS], cwd=root, text=True
    )
    if not files:
        raise ValueError("No tracked Station Type rendering references")
    for name in files.rstrip("\0").split("\0"):
        path = root / name
        if not path.is_file() or path.resolve() != path:
            raise ValueError(f"Missing regular rendering reference: {name}")
        with path.open("rb") as stream:
            if stream.read(8) != b"\x89PNG\r\n\x1a\n":
                raise ValueError(f"Expected a PNG rendering reference: {name}")


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.parse_args(argv)
    root = repository_root(__file__)
    # The CI checkout skips LFS globally. Only this explicit setup may fetch.
    subprocess.run(
        ["git", "lfs", "pull", f"--include={SNAPSHOTS}", "--exclude="],
        cwd=root,
        env=dict(os.environ, GIT_LFS_SKIP_SMUDGE="0"),
        check=True,
    )
    check_references(root)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        sys.exit(f"error: {error}")
