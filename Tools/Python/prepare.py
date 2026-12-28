"""Prepare the checkout's private tool dependencies during setup and in CI."""

import os
import subprocess
import sys

from Tools.Python.environment import environment
from Tools.repository import repository_root


def main():
    root = repository_root(__file__)
    directory = environment(root)
    # An active environment may belong to an unrelated project.
    env = {**os.environ, "UV_PROJECT_ENVIRONMENT": str(directory)}
    env.pop("VIRTUAL_ENV", None)
    sync = [
        "uv",
        "sync",
        "--project",
        "Tools/Python",
        "--locked",
        "--no-build",
        "--no-python-downloads",
        "--python",
        sys.executable,
    ]
    probe = [directory / "bin/python", "-EsB", "-m", "Tools.Python.environment"]
    subprocess.run(sync, cwd=root, env=env, check=True)
    # uv can see intact distribution metadata even if the module is gone.
    if subprocess.run(probe, cwd=root, stderr=subprocess.DEVNULL).returncode:
        print("Repairing the checkout's PyYAML installation.", file=sys.stderr)
        subprocess.run(
            [*sync, "--reinstall-package", "pyyaml"], cwd=root, env=env, check=True
        )
        subprocess.run(probe, cwd=root, check=True)


if __name__ == "__main__":
    try:
        main()
    except subprocess.CalledProcessError as error:
        sys.exit(error.returncode)
    except (OSError, ValueError) as error:
        sys.exit(f"error: {error}")
