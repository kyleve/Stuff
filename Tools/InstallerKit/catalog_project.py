"""Install the private catalog once per batch, without using a developer's environment."""

import argparse
from contextlib import contextmanager
import os
from pathlib import Path
import subprocess
import sys
import tempfile

from Tools.repository import repository_root
from Tools.Web.astro_site import resolve_mise


ROOT = repository_root(__file__)


def build_environment():
    """Only the tool locations and local scratch space cross the fetch boundary."""
    keys = (
        "HOME",
        "PATH",
        "TMPDIR",
        "LANG",
        "LC_ALL",
        "MISE_DATA_DIR",
        "MISE_CACHE_DIR",
        "MISE_STATE_DIR",
        "MISE_CONFIG_DIR",
        "XDG_DATA_HOME",
        "XDG_CACHE_HOME",
        "XDG_STATE_HOME",
        "XDG_CONFIG_HOME",
    )
    return {
        **{key: os.environ[key] for key in keys if key in os.environ},
        "MISE_NO_HOOKS": "1",
        "MISE_AUTO_INSTALL": "0",
        "MISE_OFFLINE": "1",
    }


def tool_paths(*, bootstrap):
    mise = resolve_mise()
    env = dict(build_environment(), MISE_ENABLE_TOOLS="python,uv")

    def locate(name):
        result = subprocess.run(
            [mise, "which", name], cwd=ROOT, env=env, capture_output=True, text=True
        )
        if result.returncode < 0:
            # Interrupted discovery is not evidence that a download is needed.
            result.check_returncode()
        if result.returncode:
            raise ValueError(f"Run mise install python uv. {result.stderr.strip()}")
        return result.stdout.strip()

    try:
        return locate("python"), locate("uv")
    except ValueError:
        if not bootstrap:
            raise
    # A queued Pages workflow may have installed only Node before checking out main.
    subprocess.run(
        [mise, "install", "python", "uv"],
        cwd=ROOT,
        env=dict(env, MISE_OFFLINE="0"),
        check=True,
        stdout=sys.stderr,
    )
    return locate("python"), locate("uv")


@contextmanager
def installed_python(*, bootstrap=False):
    python, uv = tool_paths(bootstrap=bootstrap)
    with tempfile.TemporaryDirectory(prefix="installer-catalog-") as temporary:
        project = Path(temporary).resolve() / "env"
        # uv can reuse a local wheel after only the package's source changed.
        subprocess.run(
            [
                uv,
                "sync",
                "--locked",
                "--offline",
                "--no-cache",
                "--no-editable",
                "--package",
                "installer-catalog",
                "--quiet",
            ],
            cwd=ROOT,
            env=dict(
                build_environment(),
                UV_PYTHON=python,
                UV_PYTHON_DOWNLOADS="never",
                UV_PROJECT_ENVIRONMENT=str(project),
            ),
            check=True,
        )
        yield project / "bin/python"


def main():
    parser = argparse.ArgumentParser(description="Run the installed catalog tests.")
    parser.add_argument("command", choices=["test"])
    parser.parse_args()
    try:
        with installed_python() as python:
            status = subprocess.run(
                [
                    python,
                    "-I",
                    "-B",
                    ROOT / "Tools/Testing/run_unittests.py",
                    ROOT / "Tools/InstallerKit/Catalog/tests",
                ],
                cwd=python.parent.parent,
                env=build_environment(),
            ).returncode
            return status if status >= 0 else 128 - status
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        print(f"error: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
