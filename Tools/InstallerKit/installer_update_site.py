"""Stage the app library, OTA manifests, catalog and Station Type for GitHub Pages."""

import argparse
import json
import os
from pathlib import Path
from subprocess import CalledProcessError
import sys
import tempfile

from Tools.InstallerKit.github_catalog import GitHubUpdateFeed
from Tools.InstallerKit.installer_files import assemble
from Tools.InstallerKit.installer_installation import site_url, validate_repository
from Tools.InstallerKit.installer_site_data import prepared_sites
from Tools.repository import INSTALLER_WORKSPACE, repository_root
from Tools.SubwayMosaic.site import build_editor
from Tools.Web.astro_site import build_astro, build_environment, stage_workspace
from Tools.Web.site_files import join_files, read_tree, require_new_output, write_site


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


def build_installer(catalog, repository, feed_url, *, bootstrap=False):
    with prepared_sites(
        [catalog], repository, feed_url, install=True, bootstrap=bootstrap
    ) as (site,):
        return assemble(render_site(site.web), read_tree(site.install), feed_url)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    source = parser.add_mutually_exclusive_group(required=True)
    source.add_argument("--catalog", type=Path, help="Read a local catalog")
    source.add_argument(
        "--published-catalog",
        action="store_true",
        help="Read the GitHub catalog, or use an empty catalog before the first publication",
    )
    parser.add_argument("--repository", required=True)
    parser.add_argument("--feed-url", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    try:
        require_new_output(args.output)
        root = site_url(args.feed_url)
        validate_repository(args.repository)
        if args.published_catalog:
            feed = GitHubUpdateFeed(args.repository, os.environ.get("GH_TOKEN", ""))
            catalog = feed.load_for_deployment().catalog
        else:
            catalog = json.loads(args.catalog.read_text())
        installer = build_installer(
            catalog, args.repository, args.feed_url, bootstrap=args.published_catalog
        )
        route = "subway-tile/"
        editor = build_editor(root + route)
        files = join_files(
            installer, {route + name: content for name, content in editor.items()}
        )
        write_site(files, args.output)
        print(f"Prepared {len(files)} Pages files in {args.output}")
    except (OSError, ValueError, KeyError, TypeError, CalledProcessError) as error:
        print(f"error: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
