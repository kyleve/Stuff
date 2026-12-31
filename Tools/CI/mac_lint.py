"""Run the same Mac source checks for full and upper PR validation."""

import os
import subprocess
from time import monotonic

from Tools import lint
from Tools.CI.ios_request import ROOT, unchanged_checkout


def run(revision):
    with unchanged_checkout(ROOT, revision):
        started = monotonic()
        subprocess.run(
            ["/bin/bash", "Tools/Apple/install-packages.sh"], cwd=ROOT, check=True
        )
        prepared = monotonic()
        print(f"Tuist package preparation: {prepared - started:.2f}s", flush=True)
        result = lint.run(lint.MAC_LINT)
        print(f"Mac lint: {monotonic() - prepared:.2f}s", flush=True)
        return result


if __name__ == "__main__":
    raise SystemExit(run(os.environ["CI_VERIFIED_REVISION"]))
