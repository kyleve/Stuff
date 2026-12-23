"""Build Station Type for an explicit public URL and a new output directory."""

import argparse
import os
from pathlib import Path
import sys
import tempfile
from urllib.parse import urlsplit

from Tools.repository import MOSAIC_WORKSPACE, repository_root
from Tools.Web.Sources.astro_site import (
    build_environment,
    run_build,
    site_files,
    stage_workspace,
    write_site,
)


def build(base_url, output):
    url = urlsplit(base_url)
    if (
        url.scheme != "https"
        or not url.hostname
        or url.username is not None
        or url.query
        or url.fragment
        or not url.path.endswith("/")
        or {"..", "."}.intersection(url.path.split("/"))
    ):
        raise ValueError("Expected an HTTPS base URL ending in /")
    if os.path.lexists(output):
        raise ValueError("Site output directory must not exist")
    project = repository_root(__file__) / MOSAIC_WORKSPACE
    build_root = project / ".build"
    build_root.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="render-", dir=build_root) as temporary:
        workspace = Path(temporary)
        stage_workspace(project, workspace)
        environment = {
            **build_environment(),
            "SUBWAY_TILE_URL": base_url,
            "SUBWAY_TILE_CACHE": str(workspace / "cache"),
        }
        site = workspace / "site"
        run_build(project, workspace, environment, site)
        paths = site_files(
            site, required=("index.html", "station-type.jpg", "tile.svg")
        )
        write_site({name: path.read_bytes() for name, path in paths.items()}, output)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--base-url", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    try:
        build(args.base_url, args.output)
    except (OSError, ValueError) as error:
        sys.exit(f"error: {error}")


if __name__ == "__main__":
    main()
