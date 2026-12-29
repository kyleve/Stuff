"""Run Mr Review's optional Mac tests from a checkout that includes its API."""

from __future__ import annotations

import sys

from Tools import process_group
from Tools.Apple import xcode


def host_command() -> tuple[str, ...] | None:
    product = xcode.ROOT / "Apple/Apps/MrReview"
    # An API without its runner is missing test coverage and must fail.
    if not (product / "API/Package.swift").is_file():
        return None
    return (sys.executable, "-B", str(product / "Tools/host_tests.py"))


if __name__ == "__main__":
    command = host_command()
    if command is not None:
        result = process_group.run(command, env=xcode.clean_environment())
        sys.exit(xcode.exit_status(result.returncode))
