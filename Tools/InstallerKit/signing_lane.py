"""Prepare Fastlane invocations in the trusted checkout for direct use or setup."""

import os
import subprocess
import sys

from Tools.InstallerKit.installer_apps import archive_product
from Tools.InstallerKit.workspace import require_launcher


def require_local():
    if "CI" in os.environ or "CIRCLECI" in os.environ:
        raise ValueError("Signing maintenance is local only")


def lane_command(root, lane, app_id, source, environment, **options):
    # PR tool installation happens after setup’s initial checks.
    archive_product(app_id, root)
    require_launcher(source)
    env = {
        **environment,
        "INSTALLER_SIGNING_PYTHON": sys.executable,
        "BUNDLE_GEMFILE": str(root / "Gemfile"),
        "BUNDLE_PATH": str(root / "vendor/bundle"),
        "BUNDLE_FROZEN": "true",
        "FASTLANE_SKIP_UPDATE_CHECK": "1",
        "FASTLANE_OPT_OUT_USAGE": "1",
    }
    bundle = ["mise", "exec", "--", "bundle"]
    try:
        subprocess.run(
            [*bundle, "check"],
            cwd=root,
            env=env,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            check=True,
        )
    except (OSError, subprocess.CalledProcessError) as error:
        raise ValueError(
            f"Locked Fastlane dependencies are missing. Run ./setup in the controller checkout at {root}."
        ) from error

    return [
        *bundle,
        "exec",
        "fastlane",
        lane,
        f"source:{source}",
        f"app:{app_id}",
        *(f"{key}:{value}" for key, value in options.items()),
    ], env
