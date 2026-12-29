"""Open an existing Flyover capture or local export without loading the recorder."""

import argparse
import sys

from Tools.Flyover.flyover_artifact_access import resolve_destination
from Tools.repository import repository_root

DEFAULT_APP_ID = "where"


def default_output(app_id: str) -> str:
    # The launcher restores the caller's directory after parsing the arguments.
    return f".build/flyover/{app_id}"


class CommandParser(argparse.ArgumentParser):
    def error(self, message):
        self.print_usage(sys.stderr)
        self.exit(1, f"flyover: {message}\n")


def port(value: str) -> int:
    if not value.isascii() or not value.isdecimal() or not 0 <= int(value) <= 65535:
        raise argparse.ArgumentTypeError("--port must be a number from 0 through 65535")
    return int(value)


def add_commands(commands):
    for name in ("preview", "dev"):
        preview = commands.add_parser(
            name,
            allow_abbrev=False,
            epilog="LAN preview has no authentication or TLS. "
            "Defaults to localhost and Tailscale when available. Press Ctrl-C to stop.",
        )
        preview.add_argument(
            "--output",
            default=default_output(DEFAULT_APP_ID),
            help="Existing capture or export directory (default: %(default)s)"
            if name == "dev"
            else "Existing export with its viewer (default: %(default)s)",
        )
        preview.add_argument("--port", type=port, default=0)
        preview.add_argument(
            "--lan", action="store_true", help="listen on all IPv4 interfaces"
        )


def run(options):
    # Capture-only commands can parse the shared options without the web tools.
    from Tools.Flyover.flyover_site import serve

    try:
        directory = resolve_destination(
            options.output, repository_root(__file__), action="serve"
        )
        return serve(options.command, directory, options.port, options.lan)
    except KeyboardInterrupt:
        return 130
    except (OSError, ValueError) as error:
        print(f"flyover: {error}", file=sys.stderr)
        return 1


def main(arguments=None):
    parser = CommandParser(prog="./flyover", allow_abbrev=False)
    add_commands(parser.add_subparsers(dest="command", required=True))
    return run(parser.parse_args(arguments))


if __name__ == "__main__":
    sys.exit(main())
