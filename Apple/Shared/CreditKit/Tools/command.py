"""Generate the attribution reports for all configured apps or just the listed configs."""

import argparse
import subprocess
import sys

from Tools.repository import repository_root

from .attribution import check_report, generate_report


CONFIGS = ("Apple/Apps/Where/App/attribution-sources.json",)


def main():
    parser = argparse.ArgumentParser(
        prog="./attribution",
        description=__doc__,
        epilog="Swift manifests require Swift. Generation needs an authenticated gh. "
        "Regenerate after any pin changes, even if --check passes.",
        allow_abbrev=False,
    )
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--list", action="store_true", help="list the default configs")
    mode.add_argument(
        "--check",
        action="store_true",
        help="check local fields and notice presence offline",
    )
    parser.add_argument(
        "configs", nargs="*", help="checkout-relative attribution config paths"
    )
    options = parser.parse_args()
    if options.list:
        if options.configs:
            parser.error("--list takes no configs")
        print(*CONFIGS, sep="\n")
        return 0

    root = repository_root(__file__)
    run = check_report if options.check else generate_report
    written = []
    try:
        for config in options.configs or CONFIGS:
            output, credits = run(root, config)
            path = output.relative_to(root)
            if options.check:
                print(f"{path}: up to date ({len(credits)} credits)")
            else:
                written.append(str(path))
                print(f"{path}: {len(credits)} credits")
                for credit in credits:
                    print(f"  {credit.kind}: {credit.name} {credit.version}")
    except (
        OSError,
        ValueError,
        subprocess.CalledProcessError,
        KeyboardInterrupt,
    ) as error:
        print(f"attribution: {config}: {str(error) or 'interrupted'}", file=sys.stderr)
        if written:
            print(f"Already written: {', '.join(written)}", file=sys.stderr)
        if isinstance(error, subprocess.CalledProcessError):
            return error.returncode if error.returncode > 0 else 128 - error.returncode
        return 130 if isinstance(error, KeyboardInterrupt) else 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
