"""Run one registered recording in the process group owned by Flyover."""

import argparse
import os
import subprocess
import sys

from Tools.Apple import xcode


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument("method")
    parser.add_argument("--prepared", action="store_true")
    request = parser.parse_args()
    bundle = request.method.partition("/")[0]
    scheme = xcode.Scheme(f"Flyover-{bundle}", (request.method,))
    settings = {
        key: value
        for key, value in os.environ.items()
        if key.startswith("FLYOVER_EXPORT_")
    }
    settings["SNAPSHOT_RECORD"] = "never"
    xcode.check_snapshot_version()
    work = xcode.work_directory("test", "TEST_WORKDIR")
    if not request.prepared:
        xcode.generate(work)
    destination = xcode.Simulator().destination()
    scheme.build(destination, work)
    output = xcode.run_tests(scheme, destination, work, settings=settings)
    print(f"Logs and result bundles: {work}")
    return output.status


if __name__ == "__main__":
    try:
        sys.exit(main())
    except subprocess.CalledProcessError as error:
        sys.exit(xcode.exit_status(error.returncode))
    except (OSError, ValueError) as error:
        sys.exit(f"flyover: {error}")
