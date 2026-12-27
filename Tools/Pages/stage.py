"""Build the installer, Station Type and selected Flyover viewers offline for Pages."""

import argparse
import json
import os
from pathlib import Path
from subprocess import CalledProcessError
import sys
import tempfile
from zipfile import BadZipFile

from Tools.Flyover import flyover_apps
from Tools.Flyover.flyover_artifact_access import open_directory
from Tools.file_access import open_file_beneath
from Tools.Flyover.flyover_render import CaptureInput, render
from Tools.Flyover.flyover_selection import checked_selection, decode_selection
from Tools.InstallerKit.catalog_snapshot import CatalogSnapshot, checked_revision
from Tools.InstallerKit.installer_installation import site_url, validate_repository
from Tools.InstallerKit.installer_update_site import build_installer
from Tools.Pages.assembly import CheckedSite, Site, assemble, require_destination
from Tools.Pages.flyover_directory import directory_page
from Tools.SubwayMosaic.site import build_editor


def _selected_captures(directory):
    titles = {app.app_id: app.title for app in flyover_apps.load_apps()}
    with (
        open_directory(directory) as root,
        open_file_beneath(root, "captures.json") as file,
    ):
        selection = decode_selection(file.read())
    sources = {}
    for app_id, tag in checked_selection(selection, set(titles)).items():
        source = CaptureInput.read(app_id, directory / app_id)
        if source.capture.tag != tag or source.title != titles[app_id]:
            raise ValueError(f"Capture differs from the selection for {app_id}")
        sources[app_id] = source
    # Retention needs proof of every lookup, including explicit absences.
    return selection, sources


def _viewer_site(source, checkout):
    capture = source.capture
    return Site(
        f"flyover-{capture.app_id}",
        (capture.tag, source.asset.digest, source.title, checkout),
        mount=f"flyover/{capture.app_id}/",
        required=("index.html", "manifest.json"),
    )


def _build_viewer(source, directory, checkout):
    record = render(source, directory, viewer=checkout)
    if record["id"] != source.capture.app_id:
        raise ValueError("Rendered Flyover site belongs to a different app")
    return CheckedSite.from_directory(
        f"flyover-{record['id']}",
        (record["tag"], record["digest"], record["title"], record["viewer"]),
        directory,
        record["files"],
    )


def stage(*, snapshot, repository, feed_url, captures, checkout_sha, output):
    require_destination(output)
    validate_repository(repository)
    checked_revision(checkout_sha)
    base = site_url(feed_url)
    catalog = CatalogSnapshot.read(snapshot, repository)
    selection, sources = _selected_captures(captures)

    installer = Site(
        "installer",
        (catalog.source, repository, feed_url),
        root_paths=("updates.json", "apps/", "assets/", "_astro/", "manifests/"),
        required=("updates.json", "apps/index.html"),
    )
    editor_route = "subway-tile/"
    editor_url = base + editor_route
    editor = Site("editor", (checkout_sha, editor_url), mount=editor_route)
    viewers = {
        app_id: _viewer_site(source, checkout_sha) for app_id, source in sources.items()
    }

    with tempfile.TemporaryDirectory(
        prefix="products-", dir=output.parent
    ) as temporary:
        work = Path(temporary)
        results = [
            CheckedSite.from_bytes(
                installer.key,
                installer.inputs,
                work / installer.key,
                build_installer(catalog.catalog, repository, feed_url),
            ),
            CheckedSite.from_bytes(
                editor.key,
                editor.inputs,
                work / editor.key,
                build_editor(editor_url),
            ),
        ]
        for app_id, site in viewers.items():
            results.append(
                _build_viewer(sources[app_id], work / site.key, checkout_sha)
            )
        assemble(
            [installer, editor, *viewers.values()],
            results,
            base=base,
            directory_page=directory_page(
                {key: source.title for key, source in sources.items()}
            ),
            output=output,
        )
    return catalog.source, selection


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument("--snapshot", required=True, type=Path)
    parser.add_argument("--repository", required=True)
    parser.add_argument("--feed-url", required=True)
    parser.add_argument("--captures", required=True, type=Path)
    parser.add_argument("--checkout-sha", required=True)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args(argv)
    try:
        source, selection = stage(**vars(args))
        if "GITHUB_OUTPUT" in os.environ:
            with open(os.environ["GITHUB_OUTPUT"], "a") as stream:
                print(f"catalog-source={source}", file=stream)
                print(f"captures={json.dumps(selection)}", file=stream)
                print(
                    f"has-captures={json.dumps(any(selection.values()))}", file=stream
                )
    except (
        OSError,
        ValueError,
        KeyError,
        TypeError,
        CalledProcessError,
        BadZipFile,
    ) as error:
        print(f"error: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
