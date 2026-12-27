"""Run a CircleCI command within its wall budget, before tool installation."""

import argparse
import subprocess
import sys
import time

from Tools import process_group


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("seconds", type=int)
    parser.add_argument("command", nargs=argparse.REMAINDER)
    args = parser.parse_args()
    if args.seconds <= 0 or not args.command:
        parser.error("provide a positive timeout and a command")

    deadline = time.monotonic() + args.seconds
    try:
        with process_group.child(args.command, grace=10) as process:
            status = process.wait(timeout=max(0, deadline - time.monotonic()))
    except subprocess.TimeoutExpired:
        unit = "second" if args.seconds == 1 else "seconds"
        print(f"error: test command exceeded {args.seconds} {unit}", file=sys.stderr)
        return 124
    return status if status >= 0 else 128 - status


if __name__ == "__main__":
    try:
        sys.exit(main())
    except OSError as error:
        sys.exit(f"error: {error}")
