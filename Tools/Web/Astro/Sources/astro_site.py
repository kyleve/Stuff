"""Pinned Astro execution shared by repository websites; no publication policy."""

from contextlib import contextmanager
import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import tempfile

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
    raise ValueError(
        "mise is required to build static websites. Run ./ide --bootstrap --no-open."
    )


def astro_command(site, workspace, *arguments):
    """Run a site's Astro configuration with the repository's locked toolchain."""
    entry = SOURCE_ROOT / "node_modules/.bin/astro"
    if not entry.is_file():
        raise ValueError("Install the web dependencies: mise exec -- npm ci")
    return [
        resolve_mise(),
        "exec",
        "node",
        "--",
        "node",
        str(entry),
        *arguments,
        "--root",
        str(workspace),
        "--config",
        os.path.relpath(site / "astro.config.mjs", workspace),
    ]


def stage_workspace(site, workspace):
    """Isolate generated Astro state while sharing read-only installed dependencies."""
    (workspace / "node_modules").symlink_to(SOURCE_ROOT / "node_modules")
    for name in ("package.json", "tsconfig.json"):
        (workspace / name).symlink_to(site / name)


@contextmanager
def build_directory(project):
    # Vite watches the project for tsconfig changes. A transient tsconfig in
    # that tree can reload an active preview and discard the user's edits.
    parent = SOURCE_ROOT / ".build"
    parent.mkdir(exist_ok=True)
    if not stat.S_ISDIR(parent.lstat().st_mode):
        raise ValueError("Expected an unlinked .build directory in the checkout")
    with tempfile.TemporaryDirectory(
        prefix=f"{project.name}-", dir=parent
    ) as temporary:
        yield Path(temporary)


def build_environment():
    """Builds need the installed tools and temporary storage, never CI credentials."""
    keys = (
        "PATH",
        "HOME",
        "TMPDIR",
        "LANG",
        "XDG_DATA_HOME",
        "XDG_CACHE_HOME",
        "XDG_CONFIG_HOME",
        "MISE_DATA_DIR",
        "MISE_CACHE_DIR",
        "MISE_STATE_DIR",
    )
    return {
        **{key: os.environ[key] for key in keys if key in os.environ},
        "MISE_NO_HOOKS": "1",
        "ASTRO_TELEMETRY_DISABLED": "1",
        "PYTHONDONTWRITEBYTECODE": "1",
    }


def run_build(project, workspace, environment, output):
    result = subprocess.run(
        astro_command(project, workspace, "build", "--outDir", str(output)),
        # Astro can also prerender into cwd/.astro when output is outside cwd.
        cwd=workspace,
        env=environment,
        capture_output=True,
        text=True,
    )
    if result.returncode:
        raise ValueError(
            f"Astro build failed (exit {result.returncode}):\n{result.stdout}{result.stderr}"
        )


def _safe_component(name):
    return name == ".nojekyll" or re.fullmatch(r"[A-Za-z0-9_~-][A-Za-z0-9_.~-]*", name)


def site_files(root, *, required):
    """Check every entry before opening any file or descending into a directory."""
    files = {}

    def visit(directory):
        names = set()
        for path in directory.iterdir():
            if not _safe_component(path.name) or path.name.casefold() in names:
                raise ValueError(f"Unsafe or conflicting site path: {path}")
            names.add(path.name.casefold())
            info = path.lstat()
            if stat.S_ISDIR(info.st_mode):
                visit(path)
            elif stat.S_ISREG(info.st_mode) and info.st_nlink == 1:
                files[path.relative_to(root).as_posix()] = path
            else:
                raise ValueError(f"Linked or unsupported site output: {path}")

    if not stat.S_ISDIR(root.lstat().st_mode):
        raise ValueError(f"Expected an unlinked site directory: {root}")
    visit(root)
    for name in required:
        if name not in files or not files[name].stat().st_size:
            raise ValueError(f"Build did not produce {name}")
    return files


@contextmanager
def staged_output(output):
    """Expose a new directory only once every contributor has finished."""
    if os.path.lexists(output):
        raise ValueError("Site output directory must not exist")
    with tempfile.TemporaryDirectory(prefix="static-site-", dir=output.parent) as temp:
        staging = Path(temp).resolve() / "site"
        yield staging
        if os.path.lexists(output):
            raise ValueError("Site output directory must not exist")
        staging.rename(output)


def stage_files(files, staging):
    staging.mkdir()
    for relative, contents in files.items():
        if not all(_safe_component(part) for part in relative.split("/")):
            raise ValueError(f"Unsafe site path: {relative}")
        target = staging / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(contents)


def write_site(files, output):
    with staged_output(output) as staging:
        stage_files(files, staging)
