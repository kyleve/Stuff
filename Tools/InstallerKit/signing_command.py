"""Manage app signing locally or export an app with existing profiles."""

import argparse
import os
from pathlib import Path
import re
import sys

from Tools.InstallerKit.signing_lane import lane_command, require_local
from Tools.repository import repository_root


class SigningParser(argparse.ArgumentParser):
    def error(self, message):
        self.exit(1, f"error: {message}\n")


def parse_args(argv, caller):
    def directory(value):
        # Keep a dangling output symlink visible to the existence check.
        return Path(os.path.abspath(caller / os.path.expanduser(value)))

    parser = SigningParser(prog="./signing", description=__doc__, allow_abbrev=False)
    commands = parser.add_subparsers(dest="command", required=True)

    def add_command(name, summary):
        command = commands.add_parser(name, help=summary, allow_abbrev=False)
        command.add_argument("--app", required=True, help="Registered iOS app ID")
        return command

    setup = add_command("setup", "Refresh profiles and enable distribution for one app")
    setup.add_argument(
        "--dry-run",
        action="store_true",
        help="Check registration and eligibility without changes",
    )
    selection = setup.add_mutually_exclusive_group()
    selection.add_argument(
        "--pr",
        metavar="NUMBER",
        help="Use the PR head and request a build of all enabled apps present on the PR",
    )

    refresh = add_command("refresh", "Refresh the app’s signing profiles")
    device = add_command("register-device", "Register a device and refresh profiles")
    device.add_argument("--name", required=True)
    device.add_argument("--udid", required=True)
    archive = add_command("archive", "Export a signed build using existing profiles")
    archive.add_argument(
        "--output",
        type=directory,
        required=True,
        metavar="DIR",
        help="New archive output directory",
    )
    for options in (selection, refresh, device, archive):
        options.add_argument(
            "--source",
            type=directory,
            metavar="DIR",
            help="Source checkout (defaults to this checkout)",
        )

    args = parser.parse_args(argv)
    if args.command == "setup" and args.pr is not None:
        if not re.fullmatch(r"[1-9][0-9]*", args.pr):
            parser.error("--pr must be a positive integer")
        args.pr = int(args.pr)
    if args.command == "register-device":
        if not args.name.strip():
            parser.error("--name must be a nonblank device name")
        if not re.fullmatch(
            r"[0-9A-Fa-f]{40}|[0-9A-Fa-f]{8}-[0-9A-Fa-f]{16}", args.udid
        ):
            parser.error("Invalid device UDID")
    if args.command == "archive" and os.path.lexists(args.output):
        parser.error("Output directory already exists")
    return args


def main(argv=None):
    try:
        caller = Path(os.environ.pop("SIGNING_CALLER_DIRECTORY", os.getcwd()))
        args = parse_args(argv, caller)
        root = repository_root(__file__)
        if args.command == "setup":
            from Tools.InstallerKit.installer_setup import SetupFailure, setup

            try:
                setup(
                    root,
                    args.app,
                    args.source,
                    args.dry_run,
                    pr_number=args.pr,
                )
            except SetupFailure as error:
                print(f"error: {error}", file=sys.stderr)
                return error.status
            return 0

        if args.command != "archive":
            require_local()
        lane = args.command
        options = {}
        if lane == "register-device":
            lane = "register_install_device"
            options = {"name": args.name, "udid": args.udid}
        elif lane == "archive":
            options = {"output": args.output}
        command, environment = lane_command(
            root, lane, args.app, args.source or root, os.environ, **options
        )
        os.execvpe(command[0], command, environment)
    except KeyboardInterrupt:
        print(
            "error: Signing interrupted. Check signing and Actions state before retrying.",
            file=sys.stderr,
        )
        return 130
    except (OSError, ValueError, KeyError, TypeError) as error:
        print(f"error: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
