"""Build, verify and install the RegionKit catalog and boundary releases."""

import argparse
from contextlib import contextmanager
import fcntl
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import unicodedata


if __name__ == "__main__" and not __package__:
    # An isolated script started outside the checkout has no package search root.
    for ancestor in Path(__file__).resolve().parents:
        marker = ancestor / ".git"
        if marker.is_file() or marker.is_dir():
            sys.path.insert(0, str(ancestor))
            break

from Apple.Apps.Where.RegionKit.Tools import release_format as fmt


class _Once(argparse.Action):
    """Never let a later flag silently redirect a write or change a vintage."""

    def __call__(self, parser, namespace, values, option_string=None):
        if getattr(namespace, self.dest) is not None:
            raise argparse.ArgumentError(self, "choose a single value")
        setattr(namespace, self.dest, values)


def _year(text):
    if not re.fullmatch("20[0-9]{2}", text):
        raise argparse.ArgumentTypeError(
            "expected a four-digit source year from 2000 to 2099"
        )
    return int(text)


def _parser():
    parser = argparse.ArgumentParser(
        prog="regions", description=__doc__, allow_abbrev=False
    )
    commands = parser.add_subparsers(dest="command", required=True)

    def add_command(group, name, description):
        return group.add_parser(
            name, help=description, description=description, allow_abbrev=False
        )

    for name, description in (
        ("check", "Rebuild offline and compare with the installed resources."),
        ("generate", "Install resources built from the checked-in releases."),
        ("recover", "Restart an interrupted install from the saved files."),
    ):
        add_command(commands, name, description)

    def region(name, description):
        group = add_command(commands, name, description)
        return group.add_subparsers(dest="action", required=True)

    def conversion(group, name, description):
        action = add_command(group, name, description)
        action.add_argument(
            "--output",
            type=Path,
            action=_Once,
            metavar="DIR",
            required=True,
            help="New directory outside RegionKit.",
        )
        action.add_argument(
            "--cache",
            type=Path,
            action=_Once,
            metavar="DIR",
            help="Exact cache directory for this release.",
        )
        return action

    north = region("north-america", "Prepare or install US and Canadian boundaries.")
    refresh = conversion(
        north, "refresh", "Download from publishers and prepare a candidate."
    )
    for option in ("--us-year", "--us-display-year", "--ca-year"):
        refresh.add_argument(
            option, type=_year, action=_Once, required=True, metavar="YEAR"
        )
    replay = conversion(
        north, "replay", "Reproduce a candidate from a lock and cached downloads."
    )
    replay.add_argument("lock", type=Path, metavar="LOCK")
    adopt = add_command(
        north, "adopt", "Verify and install a reviewed candidate offline."
    )
    adopt.add_argument("directory", type=Path, metavar="DIR")
    europe = region("europe", "Prepare European data for separate review.")
    conversion(
        europe, "fetch", "Download the reviewed rows and prepare European inputs."
    )
    conversion(europe, "replay", "Reproduce European inputs from the cache.")
    return parser


@contextmanager
def _locked(root, *, recovering=False):
    with fmt.regular(root / "regions").open("rb") as launcher:
        fcntl.flock(launcher, fcntl.LOCK_EX)
        journal = root / fmt.JOURNAL
        if fmt.present(journal) and not recovering:
            raise ValueError(
                f"Pending installation at {journal}. Run ./regions recover first."
            )
        yield


def _existing(path):
    while not fmt.present(path):
        path = path.parent
    return path


def _resolve(path):
    # Resolve existing ancestors strictly, including dangling links above a new path.
    path = Path.cwd() / path
    fmt.require(not path.is_symlink(), f"Refusing linked path {path}")
    ancestor = _existing(path)
    suffix = path.relative_to(ancestor)
    fmt.require(".." not in suffix.parts, f"Ambiguous output or cache path {path}")
    try:
        return ancestor.resolve(strict=True) / suffix
    except FileNotFoundError as error:
        raise ValueError(f"Refusing dangling link at {ancestor}") from error


def _comparison_path(path):
    # resolve() preserves the user's spelling even on a case-insensitive Mac.
    # Include uncreated children when checking two new, possibly nested paths.
    if sys.platform == "darwin":
        return Path(unicodedata.normalize("NFD", str(path)).casefold())
    return path


def _inside(path, directory):
    # A directory on macOS can also be reachable through the Data volume,
    # even after resolving symlinks. Compare existing directories by identity.
    anchor = _existing(directory)
    suffix = _comparison_path(directory.relative_to(anchor))
    for parent in (path, *path.parents):
        if fmt.present(parent) and parent.samefile(anchor):
            return _comparison_path(path.relative_to(parent)).is_relative_to(suffix)
    return False


def _unused(path):
    fmt.require(
        not fmt.present(path), f"Use a new output directory. Already exists: {path}"
    )


@contextmanager
def _publication(root, args):
    cache = args.cache
    if cache is None:
        cache = Path.home() / ".cache/regionkit-boundaries"
        if args.command == "europe":
            cache /= "europe"
    cache = _resolve(cache)
    output = _resolve(args.output)
    _unused(output)
    if fmt.present(cache):
        fmt.directory(cache)
    fmt.require(
        not (
            _inside(cache, root)
            or _inside(output, root)
            or _inside(cache, output)
            or _inside(output, cache)
        ),
        "Choose separate cache and output directories outside RegionKit",
    )
    output.parent.mkdir(parents=True, exist_ok=True)
    workspace = Path(tempfile.mkdtemp(dir=output.parent, prefix=".regions-"))
    try:
        stage = workspace / "candidate"
        stage.mkdir()
        yield cache, stage
        # The caller reserves the name for the final check and rename.
        _unused(output)
        stage.rename(output)
    finally:
        try:
            shutil.rmtree(workspace)
        except OSError as error:
            print(f"Remove temporary directory {workspace}: {error}", file=sys.stderr)
    print(f"Ready for review: {output}")


def _prepare(root, args):
    if args.command == "europe":
        with _publication(root, args) as (cache, stage):
            from Apple.Apps.Where.RegionKit.Tools.gis import europe

            europe.prepare(
                root / "Tools/europe.json", cache, stage, fetch=args.action == "fetch"
            )
        return

    # Snapshot the report inputs as a pair. Slow conversion and network I/O
    # must leave the install lock available for other commands.
    with _locked(root):
        from Apple.Apps.Where.RegionKit.Tools import candidate

        previous = candidate.baseline(root)
        if args.action == "replay":
            lock = fmt.read_json(args.lock)
    with _publication(root, args) as (cache, stage):
        if args.action == "replay":
            candidate.replay(root, stage, previous, cache, lock)
        else:
            candidate.refresh(
                root,
                stage,
                previous,
                cache,
                args.us_year,
                args.us_display_year,
                args.ca_year,
            )


def _run(root, args):
    if args.command == "europe" or (
        args.command == "north-america" and args.action != "adopt"
    ):
        _prepare(root, args)
        return

    with _locked(root, recovering=args.command == "recover"):
        if args.command == "check":
            from Apple.Apps.Where.RegionKit.Tools import bundle

            with tempfile.TemporaryDirectory() as temp:
                output = Path(temp) / "resources"
                bundle.build(root, root / "Tools/source/release", output)
                bundle.compare(output, root / "Sources/Resources")
            print("RegionKit resources match the reviewed sources.")
            return

        from Apple.Apps.Where.RegionKit.Tools import installer

        if args.command == "recover":
            if not fmt.present(root / fmt.JOURNAL):
                print("No pending region installation.")
                return
            installer.recover(root)
        elif args.command == "generate":
            installer.generate(root)
        else:
            installer.adopt(root, args.directory)
        print("RegionKit installation complete.")


def main(argv):
    parser = _parser()
    if not argv:
        parser.print_help()
        return 0
    args = parser.parse_args(argv)
    try:
        _run(Path(__file__).resolve().parent.parent, args)
    except subprocess.CalledProcessError as error:
        print(f"regions: {error}", file=sys.stderr)
        return error.returncode if error.returncode > 0 else 128 - error.returncode
    except ModuleNotFoundError as error:
        print(
            f"regions: {error}. Check the Python environment in the RegionKit README.",
            file=sys.stderr,
        )
        return 1
    except (
        OSError,
        ValueError,
        RuntimeError,
        EOFError,
        KeyError,
        TypeError,
        AttributeError,
        IndexError,
        OverflowError,
    ) as error:
        print(f"regions: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
