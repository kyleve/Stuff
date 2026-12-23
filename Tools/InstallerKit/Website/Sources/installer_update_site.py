"""Build the app library, OTA manifests and feed from a local catalog."""

import argparse
import json
import os
from pathlib import Path
import sys

from Tools.InstallerKit.Registry.Sources.installer_inputs import CATALOG_ENV
from Tools.InstallerKit.Website.Sources.installer_site_data import prepare_site
from Tools.repository import INSTALLER_WORKSPACE, repository_root
from Tools.Web.Astro.Sources.astro_site import (
    build_directory,
    build_environment,
    run_build,
    site_files,
    stage_workspace,
    write_site,
)


SOURCE_ROOT = repository_root(__file__)
ASTRO_ROOT = SOURCE_ROOT / INSTALLER_WORKSPACE


def stage_input(prepared, workspace):
    """Keep each build's catalog and public assets isolated from other invocations."""
    public = workspace / "public"
    public.mkdir()
    for relative, contents in prepared.files.items():
        target = public / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(contents)
    data = workspace / "site.json"
    data.write_text(json.dumps(prepared.data, ensure_ascii=False))
    # Astro's generated .astro directory follows root, independently of cacheDir.
    # Isolate it so dev previews and snapshot builds can run at the same time.
    stage_workspace(ASTRO_ROOT, workspace)
    return {
        **build_environment(),
        CATALOG_ENV: str(data),
        "INSTALLER_SITE_PUBLIC": str(public),
        "INSTALLER_SITE_WORKSPACE": str(workspace),
        "INSTALLER_SITE_CACHE": str(workspace / "cache"),
    }


def build_astro(environment, output):
    run_build(ASTRO_ROOT, environment["INSTALLER_SITE_WORKSPACE"], environment, output)


def render_site(catalog, repository, feed_url, registered_apps=None):
    prepared = prepare_site(catalog, repository, feed_url, registered_apps)
    with build_directory(ASTRO_ROOT) as workspace:
        environment = stage_input(prepared, workspace)
        output = workspace / "site"
        build_astro(environment, output)
        pages = ["apps/index.html"]
        for app in prepared.data["apps"]:
            prefix = f"apps/{app['id']}/"
            pages.append(prefix + "index.html")
            pages.extend(
                prefix + channel["name"] + "/index.html" for channel in app["channels"]
            )
        paths = site_files(output, required=pages)
        files = {name: path.read_bytes() for name, path in paths.items()}
        if any(files.get(name) != data for name, data in prepared.files.items()):
            raise ValueError("Installer build omitted or changed a prepared file")
        return files


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument(
        "--catalog", type=Path, required=True, help="Read a local catalog"
    )
    parser.add_argument("--repository", required=True)
    parser.add_argument("--feed-url", required=True)
    parser.add_argument("--output", type=Path, required=True)
    arguments = sys.argv[1:] if argv is None else argv
    # A retry can use an old workflow with a new checkout. It must never
    # succeed with just the installer where a complete Pages site is required.
    if "--published-catalog" in arguments:
        parser.error(
            "--published-catalog requires python3 -m Tools.Pages.Sources.build. Start a fresh Pages run."
        )
    args = parser.parse_args(arguments)
    try:
        if os.path.lexists(args.output):
            raise ValueError("Site output directory must not exist")
        catalog = json.loads(args.catalog.read_text())
        files = render_site(catalog, args.repository, args.feed_url)
        write_site(files, args.output)
        print(f"Prepared {len(files)} installer files in {args.output}")
    except (OSError, ValueError, KeyError, TypeError) as error:
        print(f"error: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
