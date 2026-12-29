"""Public Flyover command dispatch; policy lives in the imported owners."""

import argparse
import os
import subprocess
import sys

from Tools.Flyover import flyover_preview
from Tools.Flyover.flyover_artifact_access import resolve_destination
from Tools.Flyover.flyover_schema_values import DEFAULT_PROFILES, PROFILES
from Tools.process_group import Interrupted
from Tools.repository import repository_root


def profile(value: str) -> str:
    if value not in PROFILES:
        raise argparse.ArgumentTypeError(f"unknown profile '{value}'")
    return value


def parser() -> argparse.ArgumentParser:
    result = flyover_preview.CommandParser(
        prog="./flyover",
        description="Record app screens, export a complete viewer or run a local preview.",
        epilog="./flyover capture | ./flyover export | ./flyover preview | ./flyover dev",
        allow_abbrev=False,
    )
    commands = result.add_subparsers(dest="command", required=True)
    for name in ("capture", "export"):
        export = commands.add_parser(
            name,
            help="Record only the manifest and images."
            if name == "capture"
            else "Record and build a browsable website.",
            allow_abbrev=False,
            formatter_class=argparse.RawTextHelpFormatter,
            epilog="Profiles: " + ", ".join(PROFILES),
        )
        export.add_argument(
            "--app",
            default=flyover_preview.DEFAULT_APP_ID,
            help="Registered app ID (default: %(default)s)",
        )
        export.add_argument(
            "--output",
            required=name == "capture",
            help="New capture directory"
            if name == "capture"
            else "Generated directory (default: .build/flyover/<app>)",
        )
        export.add_argument(
            "--profile",
            action="append",
            type=profile,
            help="Repeat to add profiles; the defaults are phone-light and phone-dark.",
        )
    flyover_preview.add_commands(commands)
    return result


def record(options):
    from Tools.Flyover.flyover_apps import load_app
    from Tools.Flyover.flyover_export import (
        ExportRequest,
        export_atlas,
        interruption_handling,
    )

    workspace = repository_root(__file__)
    app = load_app(options.app)
    output = options.output
    if output is None:
        output = flyover_preview.default_output(app.app_id)
    destination = resolve_destination(output, workspace, action="write to")
    profiles = tuple(dict.fromkeys(options.profile or DEFAULT_PROFILES))
    with interruption_handling():
        export_atlas(
            ExportRequest(destination, profiles, app),
            workspace,
            viewer=options.command == "export",
        )
    return 0


def main(arguments=None) -> int:
    options = parser().parse_args(arguments)
    try:
        # The launcher selects this checkout's modules before restoring the caller's cwd.
        caller = os.environ.pop("FLYOVER_CALLER_DIRECTORY", None)
        if caller is not None:
            os.chdir(caller)
        if options.command in ("capture", "export"):
            return record(options)
        return flyover_preview.run(options)
    except Interrupted as error:
        return 128 + error.number
    except subprocess.CalledProcessError as error:
        return error.returncode if error.returncode >= 0 else 128 - error.returncode
    except (OSError, ValueError) as error:
        print(f"flyover: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
