"""Build and install Where on a connected iPhone or iPad."""

import argparse
import json
from pathlib import Path
import subprocess
import sys
import tempfile

from Tools import process_group
from Tools.Apple import xcode
from Tools.Environments.device_selection import select_device

from .audiences import CONFIGURATIONS, read_audiences


def _arguments():
    parser = argparse.ArgumentParser(
        prog="./Apple/Apps/Where/install",
        description=__doc__,
        allow_abbrev=False,
        epilog="Requires macOS, the pinned Tuist and a signing team. Configure once with ./ide --team-id TEAM_ID.",
    )
    parser.add_argument(
        "--device",
        metavar="NAME",
        help="exact name, hardware UDID or identifier (default: sole device)",
    )
    parser.add_argument(
        "--configuration",
        metavar="NAME",
        default="Debug",
        help=f"Where configuration from {', '.join(CONFIGURATIONS)} (default: Debug)",
    )
    parser.add_argument(
        "--optimize",
        action=argparse.BooleanOptionalAction,
        default=True,
        help="force compiler optimizations (default: enabled)",
    )
    parser.add_argument(
        "--cloudkit",
        action="store_true",
        help="build Debug with CloudKit validation, including after relaunch",
    )
    parser.add_argument(
        "--no-launch", action="store_true", help="install without launching"
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="check the signing team, read the Tuist project and select a device without generating, building or installing",
    )
    parser.add_argument(
        "-y", "--yes", action="store_true", help="skip the unlock prompt"
    )
    options = parser.parse_args()
    if options.configuration not in CONFIGURATIONS:
        raise ValueError(
            f"unsupported Where configuration {options.configuration!r}. Choose {', '.join(CONFIGURATIONS)}."
        )
    if options.device is not None and not options.device.strip():
        parser.error("--device requires an exact name or ID")
    return options


def _run(*args, stdout=None):
    return process_group.run(
        list(args), cwd=xcode.ROOT, stdout=stdout, check=True
    ).stdout


def _require_team():
    # A failing mise command must keep its own diagnostic and exit status.
    team = _run(
        "mise",
        "exec",
        "--",
        "sh",
        "-c",
        'printf %s "$TUIST_DEVELOPMENT_TEAM"',
        stdout=subprocess.PIPE,
    )
    if not team.strip():
        raise ValueError(
            "No Apple Developer team configured. Run ./ide --team-id TEAM_ID once."
        )


def _build(options, audience):
    # Persistent package checkouts should survive cleanup of temporary files.
    # Two worktrees with the same basename must never select each other's app.
    derived = (
        Path.home()
        / "Library/Developer/Xcode/DerivedData"
        / f"where-install-{xcode.checkout_id()}"
        / "DerivedData"
    )
    app = derived / "Build/Products" / f"{options.configuration}-iphoneos" / "Where.app"
    description = f"{audience.scheme} ({options.configuration}{', optimized' if options.optimize else ''})"
    if options.dry_run:
        print("==> Would run ./ide --no-open")
        print(f"==> Would build {description} for device")
        return app
    print("==> ./ide --no-open", flush=True)
    _run("./ide", "--no-open", stdout=subprocess.DEVNULL)
    flags = []
    if options.optimize:
        flags.extend(["SWIFT_OPTIMIZATION_LEVEL=-O", "GCC_OPTIMIZATION_LEVEL=s"])
    if options.cloudkit:
        flags.append(
            "SWIFT_ACTIVE_COMPILATION_CONDITIONS=$(inherited) WHERE_CLOUDKIT_VALIDATION"
        )
    print(f"==> Building {description} for device", flush=True)
    _run(
        "mise",
        "exec",
        "--",
        "xcodebuild",
        "build",
        "-workspace",
        xcode.WORKSPACE,
        "-scheme",
        audience.scheme,
        "-configuration",
        options.configuration,
        "-destination",
        "generic/platform=iOS",
        "-derivedDataPath",
        derived,
        "-allowProvisioningUpdates",
        *flags,
    )
    if app.is_symlink() or not app.is_dir():
        raise ValueError(f"Built app not found at {app}.")
    return app


def _device(requested):
    with tempfile.TemporaryDirectory(prefix="where-install-") as directory:
        inventory = Path(directory) / "devices.json"
        _run(
            "xcrun",
            "devicectl",
            "list",
            "devices",
            "--json-output",
            inventory,
            stdout=subprocess.DEVNULL,
        )
        try:
            devices = json.loads(inventory.read_bytes())
        except (ValueError, FileNotFoundError) as error:
            raise ValueError("Could not read devicectl's device list.") from error
        return select_device(devices, requested)


def main():
    options = _arguments()
    _require_team()
    audience = read_audiences(xcode.ROOT)[options.configuration]
    app = _build(options, audience)
    device = _device(options.device)
    target = f"{device.name} ({device.identifier})"
    print(f"    using: {target}", file=sys.stderr)
    launch = audience.bundle_id + (
        " with CloudKit validation enabled" if options.cloudkit else ""
    )
    if options.dry_run:
        print(f"==> Would install {app} to {target}")
        if not options.no_launch:
            print(f"==> Would launch {launch}")
        return
    if not options.yes and sys.stdin.isatty():
        print(f'Make sure "{device.name}" is unlocked and trusts this Mac.')
        try:
            input("Press Enter to install, or Ctrl-C to cancel... ")
        except EOFError:
            raise ValueError("Installation cancelled.") from None
    print("==> Installing to device", flush=True)
    _run(
        "xcrun",
        "devicectl",
        "device",
        "install",
        "app",
        "--device",
        device.identifier,
        app,
    )
    if not options.no_launch:
        print(f"==> Launching {launch}", flush=True)
        _run(
            "xcrun",
            "devicectl",
            "device",
            "process",
            "launch",
            "--device",
            device.identifier,
            "--terminate-existing",
            audience.bundle_id,
        )
    print(f"Installed {app}")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError) as error:
        sys.exit(f"install: {error}")
    except subprocess.CalledProcessError as error:
        sys.exit(xcode.exit_status(error.returncode))
    except KeyboardInterrupt:
        sys.exit(130)
