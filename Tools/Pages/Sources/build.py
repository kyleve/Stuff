"""Assemble the installer and registered websites before Flyover composition."""

import argparse
import json
import os
from pathlib import Path
import subprocess
import sys
from time import monotonic

from Tools.InstallerKit.Catalog.Sources.installer_installation import site_url
from Tools.InstallerKit.Website.Sources.installer_update_site import render_site
from Tools.Pages.Sources.assets import validate_assets
from Tools.Pages.SiteRegistry.Sources.sites import publication_sites
from Tools.repository import (
    MOSAIC_WORKSPACE,
    checkout_reader,
    repository_root,
    web_workspaces,
)
from Tools.Web.Astro.Sources.astro_site import (
    build_environment,
    resolve_mise,
    site_files,
    stage_files,
    staged_output,
)


def registered_sites(root):
    read = checkout_reader(root)
    packages = web_workspaces(read)
    sites = publication_sites(packages, read_entry=read)
    # Losing a registration must never turn an existing deployment into a
    # successful installer-only build. This URL is already public.
    if not any(
        packages[name]["path"] == str(MOSAIC_WORKSPACE) and mount == "subway-tile/"
        for name, mount in sites.items()
    ):
        raise ValueError("Station Type must publish under subway-tile/")
    return sites


def build_workspace(root, name, base_url, output):
    result = subprocess.run(
        [
            resolve_mise(),
            "exec",
            "node",
            "--",
            "npm",
            "run",
            "build",
            "--workspace",
            name,
            "--ignore-scripts",
            "--offline",
            "--",
            "--base-url",
            base_url,
            "--output",
            str(output),
        ],
        cwd=root,
        env=build_environment(),
        capture_output=True,
        text=True,
    )
    if result.returncode:
        raise ValueError(
            f"{name} failed (exit {result.returncode}):\n{result.stdout}{result.stderr}"
        )


def assemble(root, sites, *, catalog, repository, feed_url, output):
    timings = {}
    base = site_url(feed_url)
    with staged_output(output) as staging:
        started = monotonic()
        stage_files(render_site(catalog, repository, feed_url), staging)
        required = ["apps/index.html", "updates.json"]
        validate_assets(site_files(staging, required=required), base)
        timings["InstallerKit"] = monotonic() - started
        for name, mount in sites.items():
            started = monotonic()
            target = staging / mount
            if os.path.lexists(target):
                raise ValueError(f"Conflicting Pages directory: {mount}")
            # Give each workspace an empty destination outside the artifact.
            # A partial tree cannot become part of the published output.
            private = staging.parent / "contribution"
            build_workspace(root, name, base + mount, private)
            contribution = site_files(private, required=("index.html",))
            validate_assets(contribution, base + mount)
            private.rename(target)
            timings[name] = monotonic() - started
        required.extend(mount + "index.html" for mount in sites.values())
        paths = site_files(staging, required=required)
        if (staging / "flyover").exists():
            raise ValueError(
                "The flyover/ directory is reserved for release composition"
            )
    elapsed = ", ".join(f"{name} {seconds:.2f}s" for name, seconds in timings.items())
    print(f"Prepared {len(paths)} Pages files in {output} ({elapsed})")


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    source = parser.add_mutually_exclusive_group(required=True)
    source.add_argument("--catalog", type=Path, help="Read a local catalog offline")
    source.add_argument(
        "--published-catalog",
        action="store_true",
        help="Read the published GitHub catalog using GH_TOKEN",
    )
    parser.add_argument("--repository", required=True)
    parser.add_argument("--feed-url", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    try:
        if os.path.lexists(args.output):
            raise ValueError("Site output directory must not exist")
        root = repository_root(__file__)
        sites = registered_sites(root)
        if args.published_catalog:
            # Local assembly must not load the release client or its credentials.
            from Tools.InstallerKit.Distribution.Sources.installer_update_feed import (
                GitHubUpdateFeed,
            )

            catalog = GitHubUpdateFeed(
                args.repository, os.environ.get("GH_TOKEN", "")
            ).load_for_deployment()
        else:
            catalog = json.loads(args.catalog.read_text())
        assemble(
            root,
            sites,
            catalog=catalog,
            repository=args.repository,
            feed_url=args.feed_url,
            output=args.output,
        )
    except (OSError, ValueError, KeyError, TypeError) as error:
        print(f"error: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
