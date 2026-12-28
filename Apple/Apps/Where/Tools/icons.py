"""Manage Where's alternate app icons and picker previews."""

import argparse
from pathlib import Path
import signal
import subprocess
import sys

from Tools import file_transaction, process_group
from Tools.Icons.catalog import Catalog
from Tools.repository import repository_root

from .audiences import read_audiences


REGENERATE = "Run ./xcode --no-open to regenerate the project."


def _arguments():
    parser = argparse.ArgumentParser(
        prog="./icons",
        description=__doc__,
        allow_abbrev=False,
        epilog=(
            "Use paths relative to the checkout root. Supply 1024x1024 PNGs. "
            "Adding and refreshing use sips for 840x840 previews. "
            "Removal checks every audience with the pinned Tuist, including dry runs. "
            "Classic and configured primaries cannot be removed."
        ),
    )
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument(
        "--list", action="store_true", help="show IDs, display names and asset names"
    )
    mode.add_argument(
        "--add", type=Path, metavar="PNG", help="add an icon with this light appearance"
    )
    mode.add_argument(
        "--remove", metavar="ICON", help="remove by ID, display name or asset name"
    )
    mode.add_argument(
        "--refresh-previews", action="store_true", help="regenerate all picker previews"
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="stage and check the change without installing it",
    )
    addition = parser.add_argument_group("options for --add")
    addition.add_argument("--name", help="picker name (default: derived from filename)")
    addition.add_argument(
        "--id", help="stable ID (default: lowercase letters and digits from name)"
    )
    addition.add_argument("--dark", type=Path, metavar="PNG", help="dark appearance")
    addition.add_argument(
        "--tinted", type=Path, metavar="PNG", help="tinted appearance for the app only"
    )
    options = parser.parse_args()
    if options.add is None and any(
        value is not None
        for value in (options.name, options.id, options.dark, options.tinted)
    ):
        parser.error("--name, --id, --dark and --tinted require --add")
    if options.list and options.dry_run:
        parser.error("--dry-run requires a change")
    if options.remove is not None and not options.remove.strip():
        parser.error("--remove requires an icon name or ID")
    return options


def _list(icons):
    if not icons:
        print("(no icons in the manifest)")
        return
    id_width = max(len(i["id"]) for i in icons)
    name_width = max(len(i["displayName"]) for i in icons)
    for icon in icons:
        print(
            f"  {icon['id']:<{id_width}}  {icon['displayName']:<{name_width}}  {icon['assetName']}"
        )


def main():
    options = _arguments()
    root = repository_root(__file__)
    where = root / "Apple/Apps/Where"
    resources = where / "WhereUI/Sources/Resources"
    catalog = Catalog(
        app=where / "App/Resources/AppIcon.xcassets",
        previews=resources / "AppIconPreviews.xcassets",
        manifest=resources / "AppIcons.json",
    )
    dry_run = options.dry_run
    if options.list:
        _list(catalog.entries())
        return
    if options.add is not None:
        icon = catalog.add(
            options.add,
            name=options.name,
            identifier=options.id,
            dark=options.dark,
            tinted=options.tinted,
            dry_run=dry_run,
        )
        verb = "Would add" if dry_run else "Added"
        print(
            f'{verb} "{icon["displayName"]}" (id: {icon["id"]}, asset: {icon["assetName"]}).'
        )
    elif options.remove is not None:
        primaries = {a.primary_icon for a in read_audiences(root).values()}
        icon = catalog.remove(options.remove, primaries=primaries, dry_run=dry_run)
        verb = "Would remove" if dry_run else "Removed"
        print(f'{verb} "{icon["displayName"]}" (id: {icon["id"]}).')
        if not dry_run:
            print(
                "If this icon was active, Where uses its configured primary on next launch."
            )
    else:
        count = catalog.refresh(dry_run=dry_run)
        print(f"{'Would refresh' if dry_run else 'Refreshed'} {count} icon previews.")
    print("Dry run — nothing was changed." if dry_run else REGENERATE)


if __name__ == "__main__":

    def interrupt(number, _frame):
        raise process_group.Interrupted(number)

    signal.signal(signal.SIGTERM, interrupt)
    try:
        main()
    except file_transaction.InterruptedAfterCommit as error:
        print(f"icons: {error} {REGENERATE}", file=sys.stderr)
        sys.exit(128 + error.number)
    except file_transaction.CleanupError as error:
        sys.exit(f"icons: {error}\n{REGENERATE}")
    except (OSError, ValueError) as error:
        sys.exit(f"icons: {error}")
    except subprocess.CalledProcessError as error:
        print(f"icons: {error.cmd[0]} failed. No changes installed.", file=sys.stderr)
        sys.exit(error.returncode if error.returncode >= 0 else 128 - error.returncode)
    except KeyboardInterrupt:
        sys.exit(130)
