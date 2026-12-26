"""Stage InstallerKit and Station Type offline before Flyover joins the Pages build."""

import argparse
from pathlib import Path
from subprocess import CalledProcessError
import sys

from Tools.InstallerKit.catalog_snapshot import CatalogSnapshot
from Tools.InstallerKit.installer_installation import site_url, validate_repository
from Tools.InstallerKit.installer_update_site import build_installer
from Tools.SubwayMosaic.site import build_editor
from Tools.Web.site_files import join_files, require_new_output, write_site


EDITOR_ROUTE = "subway-tile/"


def stage(snapshot_path, repository, feed_url, output):
    require_new_output(output)
    validate_repository(repository)
    root = site_url(feed_url)
    snapshot = CatalogSnapshot.read(snapshot_path, repository)

    installer = build_installer(snapshot.catalog, repository, feed_url)
    editor = build_editor(root + EDITOR_ROUTE)
    if "apps/index.html" not in installer or "index.html" not in editor:
        raise ValueError("Pages requires both the app library and Station Type")
    files = join_files(
        installer, {EDITOR_ROUTE + name: data for name, data in editor.items()}
    )
    write_site(files, output)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument("--snapshot", required=True, type=Path)
    parser.add_argument("--repository", required=True)
    parser.add_argument("--feed-url", required=True)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args(argv)
    try:
        stage(args.snapshot, args.repository, args.feed_url, args.output)
    except (OSError, ValueError, KeyError, TypeError, CalledProcessError) as error:
        print(f"error: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
