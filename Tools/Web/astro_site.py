"""Pinned Astro execution shared by repository websites; no publication policy."""

import os
from pathlib import Path
import shutil
from subprocess import run

from Tools.repository import repository_root

SOURCE_ROOT = repository_root(__file__)
SYSTEM_MISE_PATHS = (Path("/opt/homebrew/bin/mise"), Path("/usr/local/bin/mise"))


def resolve_mise():
    """Find executable mise installations without requiring an interactive shell."""
    mise = shutil.which("mise")
    if mise is not None:
        return mise
    home = Path.home()
    data_home = Path(os.environ.get("XDG_DATA_HOME") or home / ".local/share")
    data_directory = Path(os.environ.get("MISE_DATA_DIR") or data_home / "mise")
    # mise-action installs its executable alongside the managed tools.
    candidates = (
        data_directory / "bin/mise",
        home / ".local/bin/mise",
        *SYSTEM_MISE_PATHS,
    )
    for candidate in candidates:
        if candidate.is_file() and os.access(candidate, os.X_OK):
            return str(candidate)
    raise ValueError("mise is required to build static websites. Run ./setup.")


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


def node_command(*arguments):
    return [resolve_mise(), "exec", "node", "--", "node", *arguments]


def astro_command(site, workspace, mode, *arguments):
    """Run a site's Astro configuration with the repository's locked toolchain."""
    entry = SOURCE_ROOT / "node_modules/.bin/astro"
    if not entry.is_file():
        raise ValueError("Install the web dependencies: mise exec -- npm ci")
    config = site / "astro.config.mjs"
    if mode == "dev" and arguments != ("stop",):
        config = Path(__file__).with_name("astro-dev.config.mjs")
    if mode == "preview":
        entry = Path(__file__).with_name("astro-static.mjs")
    else:
        arguments = (mode, *arguments)
    return node_command(
        str(entry),
        *arguments,
        "--root",
        str(workspace),
        "--config",
        os.path.relpath(config, workspace),
    )


def stage_workspace(site, workspace):
    """Isolate generated Astro state while sharing read-only installed dependencies."""
    (workspace / "node_modules").symlink_to(SOURCE_ROOT / "node_modules")
    for name in ("package.json", "tsconfig.json"):
        (workspace / name).symlink_to(site / name)


def build_astro(project, workspace, environment):
    """Build into the caller's isolated root with that project's configuration."""
    output = workspace / "site"
    result = run(
        astro_command(project, workspace, "build", "--outDir", str(output)),
        cwd=project,
        env=environment,
        capture_output=True,
        text=True,
    )
    if result.returncode:
        raise ValueError(
            f"Astro build failed (exit {result.returncode}):\n{result.stdout}{result.stderr}"
        )
    return output
