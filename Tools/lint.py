"""Run the repository's check-only operations without generating an Xcode project."""

import argparse
import shlex
import sys

from Tools import process_group
from Tools.repository import repository_root


OWNERSHIP = (sys.executable, "-B", "-m", "Tools.Architecture.ownership")
ARCHITECTURE = (
    ("bash", "Tools/Architecture/bumper.sh"),
    (sys.executable, "-B", "-m", "Tools.Architecture.direct_imports"),
)
MAC_LINT = (
    ("./sync-agents", "--check"),
    ("mise", "exec", "--", "ruby", "Tools/InstallerKit/Fastlane/imports.rb"),
    ("./shellcheck",),
    ("./swiftformat", "--lint"),
    ("mise", "exec", "--", "./sf-symbols", "--lint"),
    ("./xcstrings", "--lint"),
    ("./attribution", "--check"),
    OWNERSHIP,
)
CHECKS = (
    *MAC_LINT,
    (sys.executable, "-B", "-m", "Tools.Architecture.swift_layout_lint"),
    ("mise", "exec", "--", "npm", "run", "lint"),
    ("mise", "exec", "--", "npm", "run", "check", "--workspaces"),
    *ARCHITECTURE,
)


def main():
    parser = argparse.ArgumentParser(prog="./lint", description=__doc__)
    parser.add_argument(
        "scope",
        choices=["architecture", "ownership"],
        nargs="?",
        help="limit checks to architecture rules or ownership of native inputs",
    )
    scope = parser.parse_args().scope
    return run(
        {"architecture": ARCHITECTURE, "ownership": (OWNERSHIP,), None: CHECKS}[scope]
    )


def run(commands):
    root = repository_root(__file__)
    for command in commands:
        print(f"==> {shlex.join(command)}", flush=True)
        try:
            status = process_group.run(command, cwd=root).returncode
        except OSError as error:
            print(f"lint: {shlex.join(command)}: {error}", file=sys.stderr)
            return 127 if isinstance(error, FileNotFoundError) else 126
        if status:
            print(f"lint: failed: {shlex.join(command)}", file=sys.stderr)
            return status if status > 0 else 128 - status
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except KeyboardInterrupt:
        sys.exit(130)
