"""Stage the app library, OTA manifests, catalog and Station Type for GitHub Pages."""

import argparse
import json
import os
from pathlib import Path
from subprocess import CalledProcessError, run
import sys
import tempfile

from Tools.InstallerKit.catalog_project import build_environment
from Tools.InstallerKit.installer_files import (
    assemble,
    join_files,
    read_tree,
    write_site,
)
from Tools.InstallerKit.installer_installation import site_url, validate_repository
from Tools.InstallerKit.installer_site_data import prepared_sites
from Tools.repository import INSTALLER_WORKSPACE, MOSAIC_WORKSPACE, repository_root
from Tools.Web.astro_site import astro_command as site_command, stage_workspace


SOURCE_ROOT = repository_root(__file__)
ASTRO_ROOT = SOURCE_ROOT / INSTALLER_WORKSPACE
MOSAIC_ROOT = SOURCE_ROOT / MOSAIC_WORKSPACE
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
        "INSTALLER_SITE_WORKSPACE": str(workspace),
        "INSTALLER_SITE_CACHE": str(workspace / "cache"),
    }


def build_astro(environment, output):
    run_build(ASTRO_ROOT, environment["INSTALLER_SITE_WORKSPACE"], environment, output)


def run_build(project, workspace, environment, output):
    result = run(
        site_command(project, workspace, "build", "--outDir", str(output)),
        cwd=project,
        env=environment,
        capture_output=True,
        text=True,
    )
    if result.returncode:
        raise ValueError(
            f"Astro build failed (exit {result.returncode}):\n{result.stdout}{result.stderr}"
        )


def render_site(web):
    """Render a staged website using only the supplied presentation inputs."""
    BUILD_ROOT.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="render-", dir=BUILD_ROOT) as temporary:
        workspace = Path(temporary)
        environment = stage_input(web, workspace)
        output = workspace / "site"
        build_astro(environment, output)
        return read_tree(output)


def build_installer(catalog, repository, feed_url, *, bootstrap=False):
    with prepared_sites(
        [catalog], repository, feed_url, install=True, bootstrap=bootstrap
    ) as (site,):
        return assemble(render_site(site.web), read_tree(site.install), feed_url)


def render_mosaic(feed_url):
    """Build the editor once per publication, independent of installer snapshot renders."""
    editor_url = site_url(feed_url) + "subway-tile/"
    build_root = MOSAIC_ROOT / ".build"
    build_root.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="pages-", dir=build_root) as temporary:
        workspace = Path(temporary)
        stage_workspace(MOSAIC_ROOT, workspace)
        environment = {
            **build_environment(),
            "ASTRO_TELEMETRY_DISABLED": "1",
            "SUBWAY_TILE_URL": editor_url,
            "SUBWAY_TILE_CACHE": str(workspace / "cache"),
        }
        output = workspace / "subway-tile"
        run_build(MOSAIC_ROOT, workspace, environment, output)
        if not (output / "index.html").is_file():
            raise ValueError("Station Type build did not produce an index page")
        return {f"subway-tile/{name}": data for name, data in read_tree(output).items()}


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
        if not args.output.parent.is_dir():
            raise ValueError("Pages output parent must be an existing directory")
        if args.output.exists() or args.output.is_symlink():
            raise ValueError("Pages output directory must not exist")
        site_url(args.feed_url)
        validate_repository(args.repository)
        if args.published_catalog:
            from Tools.InstallerKit.installer_update_feed import GitHubUpdateFeed

            feed = GitHubUpdateFeed(args.repository, os.environ.get("GH_TOKEN", ""))
            catalog = feed.load_for_deployment()
        else:
            catalog = json.loads(args.catalog.read_text())
        installer = build_installer(
            catalog, args.repository, args.feed_url, bootstrap=args.published_catalog
        )
        files = join_files(installer, render_mosaic(args.feed_url))
        write_site(files, args.output)
        print(f"Prepared {len(files)} Pages files in {args.output}")
    except (OSError, ValueError, KeyError, TypeError, CalledProcessError) as error:
        print(f"error: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
