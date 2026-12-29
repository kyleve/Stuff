"""Build the app library, OTA manifests and update feed from one local catalog."""

import argparse
import json
from pathlib import Path
from subprocess import CalledProcessError
import sys
import tempfile

from Tools.InstallerKit.installer_files import assemble
from Tools.InstallerKit.installer_installation import site_url, validate_repository
from Tools.InstallerKit.installer_site_data import prepared_sites, registered_branding
from Tools.repository import INSTALLER_WORKSPACE, repository_root
from Tools.Web.astro_site import build_astro, build_environment, stage_workspace
from Tools.Web.site_files import read_tree, require_new_output, write_site


SOURCE_ROOT = repository_root(__file__)
ASTRO_ROOT = SOURCE_ROOT / INSTALLER_WORKSPACE
BUILD_ROOT = ASTRO_ROOT / ".build"


def stage_input(web, workspace):
    # Astro's generated .astro directory follows root, independently of cacheDir.
    # Isolate it so dev previews and snapshot builds can run at the same time.
    stage_workspace(ASTRO_ROOT, workspace)
    return {
        **build_environment(),
        "ASTRO_TELEMETRY_DISABLED": "1",
        "INSTALLER_SITE_DATA": str(web / "site.json"),
        "INSTALLER_SITE_PUBLIC": str(web / "public"),
        "INSTALLER_SITE_CACHE": str(workspace / "cache"),
    }


def render_site(web):
    """Render a staged website using only the supplied presentation inputs."""
    BUILD_ROOT.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="render-", dir=BUILD_ROOT) as temporary:
        workspace = Path(temporary)
        environment = stage_input(web, workspace)
        return read_tree(build_astro(ASTRO_ROOT, workspace, environment))


def build_installer(catalog, repository, feed_url):
    with prepared_sites(
        [catalog], repository, feed_url, branding=registered_branding(), install=True
    ) as (site,):
        return assemble(render_site(site.web), read_tree(site.install), feed_url)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    commands = parser.add_subparsers(dest="command", required=True)
    build = commands.add_parser(
        "build", help="Build from a local --catalog file", allow_abbrev=False
    )
    build.add_argument("--catalog", type=Path, required=True)
    build.add_argument("--repository", required=True)
    build.add_argument("--feed-url", required=True)
    build.add_argument("--output", type=Path, required=True)
    # A queued workflow can check out newer code. Its old invocation promised
    # both sites, so accepting it here could publish a tree without the editor.
    argv = sys.argv[1:] if argv is None else argv
    if argv and argv[0].startswith("--") and argv[0] != "--help":
        parser.error(
            "The combined command has retired. Use 'build --catalog' for the installer "
            "or start a fresh App Install Site run on main for Pages."
        )
    args = parser.parse_args(argv)
    try:
        require_new_output(args.output)
        site_url(args.feed_url)
        validate_repository(args.repository)
        catalog = json.loads(args.catalog.read_bytes())
        files = build_installer(catalog, args.repository, args.feed_url)
        write_site(files, args.output)
        print(f"Prepared {len(files)} installer files in {args.output}")
    except (OSError, ValueError, KeyError, TypeError, CalledProcessError) as error:
        print(f"error: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
