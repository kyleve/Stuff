"""Upgrade a Where ZIP or unpacked folder and verify the new ZIP with the app."""

import argparse
import json
from pathlib import Path
import signal
import subprocess
import sys

from Tools import process_group
from Tools.Apple.xcode import exit_status
from Tools.repository import repository_root

from .backup import BackupError, CURRENT_VERSION, read_mapping, save_backup
from .backup_decoder import verify_with_where


def _arguments(directory, args):
    def path(name):
        return directory / name

    parser = argparse.ArgumentParser(
        prog="./Apple/Apps/Where/upgrade-backup",
        description=__doc__,
        allow_abbrev=False,
        epilog="Requires a prepared Mac and Xcode. A failed Swift check leaves the ZIP unverified. Retry to a new path.",
    )
    parser.add_argument(
        "input",
        type=path,
        metavar="INPUT",
        help="source ZIP or folder containing manifest.json",
    )
    parser.add_argument(
        "output",
        type=path,
        metavar="OUTPUT",
        nargs="?",
        help="new file (default: <input>-upgraded.zip beside the input)",
    )
    parser.add_argument(
        "--source-profile",
        type=path,
        metavar="FILE",
        help="original installation selection or full profile JSON",
    )
    parser.add_argument(
        "--device-models",
        type=path,
        metavar="FILE",
        help="JSON map of installation UUIDs to hardware models",
    )
    options = parser.parse_args(args)
    if options.output is None:
        source = options.input
        name = source.stem if source.suffix.lower() == ".zip" else source.name
        options.output = source.with_name(name + "-upgraded.zip")
    return options


def _upgrade(root, options):
    catalog = root / "Apple/Apps/Where/RegionKit/Sources/Resources/regions.json"
    regions = {
        entry["id"] for entry in json.loads(catalog.read_bytes()) if entry["isLoggable"]
    }
    return save_backup(
        options.input,
        options.output,
        regions=regions,
        source_profile=read_mapping(options.source_profile)
        if options.source_profile
        else None,
        device_models=read_mapping(options.device_models)
        if options.device_models
        else None,
    )


def main(directory, args):
    options = _arguments(directory, args)
    root = repository_root(__file__)
    backup = None
    try:
        backup = _upgrade(root, options)
        print(f"Saved {backup.path} (v{backup.source_version} -> v{CURRENT_VERSION}).")
        for warning in backup.warnings:
            print(f"Warning: {warning}", file=sys.stderr)
        print(
            "Records: "
            + ", ".join(f"{name}={count}" for name, count in backup.counts.items())
        )
        print(
            "ZIP integrity and record checks passed. Unverified until Where confirms the archive.",
            flush=True,
        )
        verify_with_where(root, backup)
    except (
        Exception,
        KeyboardInterrupt,
        process_group.Interrupted,
        process_group.UnconfirmedStop,
    ) as error:
        # Neither Python exceptions nor Xcode diagnostics are safe to print.
        # A failed decoder can include record values in its error text.
        if isinstance(error, BackupError):
            message = str(error)
        elif isinstance(error, (KeyboardInterrupt, process_group.Interrupted)):
            message = "Interrupted."
        elif backup is not None:
            message = (
                "Where could not verify this archive. Check the Mac and Xcode setup."
            )
        elif isinstance(error, OSError):
            message = f"Could not read the input or save the ZIP. {error.strerror}"
        else:
            message = "Invalid or unreadable ZIP, backup manifest or device mapping."
        print(f"upgrade-backup: {message}", file=sys.stderr)
        if backup is not None:
            print(
                f"Unverified ZIP: {backup.path}. Retry to a new path.", file=sys.stderr
            )
        elif not isinstance(error, BackupError):
            # The exclusive link might already exist if private cleanup failed
            # or the process was interrupted between publication and return.
            print(
                f"If this run created {options.output}, it is unverified. Retry to a new path.",
                file=sys.stderr,
            )
        if isinstance(error, subprocess.CalledProcessError):
            return exit_status(error.returncode)
        if isinstance(error, SystemExit):
            return error.code
        return 130 if isinstance(error, KeyboardInterrupt) else 1
    print(f"Verified by Where: {backup.path}")
    return 0


if __name__ == "__main__":

    def terminate(number, _frame):
        raise process_group.Interrupted(number)

    signal.signal(signal.SIGTERM, terminate)
    sys.exit(main(Path(sys.argv[1]), sys.argv[2:]))
