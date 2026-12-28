"""Build Flyover's Astro viewer and run isolated development or artifact previews."""

import argparse
import json
import os
from pathlib import Path
import shutil
import sys
import tempfile

from Tools.Web.astro_preview import serve_astro
from Tools.Web.astro_site import (
    build_astro,
    build_environment,
    stage_workspace,
)
from Tools.Flyover.flyover_manifest import validate_artifact, validate_capture
from Tools.Flyover.flyover_artifact_access import open_artifact_root
from Tools.file_access import open_file_beneath
from Tools.repository import FLYOVER_WORKSPACE, repository_root

ROOT = repository_root(__file__)
SITE = ROOT / FLYOVER_WORKSPACE
BUILD_ROOT = SITE / ".build"


def prepare_workspace(workspace, public, env):
    stage_workspace(SITE, workspace)
    return {
        **env,
        "ASTRO_TELEMETRY_DISABLED": "1",
        "FLYOVER_SITE_CACHE": str(workspace / "cache"),
        "FLYOVER_SITE_PUBLIC": str(public),
    }


def build_shell(output):
    """Build the viewer independently, then add its files to the staged capture."""
    BUILD_ROOT.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="build-", dir=BUILD_ROOT) as temporary:
        workspace = Path(temporary)
        public = workspace / "public"
        public.mkdir()
        env = prepare_workspace(workspace, public, build_environment())
        target = build_astro(SITE, workspace, env)
        actual = {
            str(path.relative_to(target))
            for path in target.rglob("*")
            if path.is_file()
        }
        if "index.html" not in actual or any(
            path != "index.html" and not path.startswith("assets/") for path in actual
        ):
            raise ValueError(f"Unexpected Astro assets: {sorted(actual)}")
        for relative in actual:
            destination = output / relative
            destination.parent.mkdir(parents=True, exist_ok=True)
            with (
                (target / relative).open("rb") as source,
                destination.open("xb") as file,
            ):
                shutil.copyfileobj(source, file)
        with (output / "web-assets.json").open("x") as inventory:
            json.dump(sorted(actual - {"index.html"}), inventory)


def copy_artifact(artifact, output):
    """Copy the validated allowlist through no-follow descriptors into a private server root."""
    with open_artifact_root(artifact) as descriptor:
        for relative in sorted(artifact.allowed_paths):
            destination = output / relative
            destination.parent.mkdir(parents=True, exist_ok=True)
            with (
                open_file_beneath(descriptor, relative) as source,
                destination.open("xb") as target,
            ):
                shutil.copyfileobj(source, target)


def serve(mode, directory, port, lan):
    # Validate before allocating a workspace or starting Node. Never serve the source checkout.
    artifact = (
        validate_capture(directory) if mode == "dev" else validate_artifact(directory)
    )

    def prepare(workspace):
        public = workspace / "public"
        public.mkdir()
        output = workspace / "site"
        copy_artifact(artifact, public if mode == "dev" else output)
        env = prepare_workspace(workspace, public, os.environ)
        if lan:
            print(
                "Warning: LAN preview has no authentication or TLS. Use a trusted network.",
                flush=True,
            )
        print(f"Flyover {mode}: {directory}", flush=True)
        return env

    return serve_astro(
        SITE, mode, prepare=prepare, port=port, host="0.0.0.0" if lan else "127.0.0.1"
    )


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("build",))
    parser.add_argument("directory", type=Path)
    args = parser.parse_args(argv)
    try:
        build_shell(args.directory)
        return 0
    except KeyboardInterrupt:
        return 130
    except (OSError, ValueError) as error:
        print(f"error: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
