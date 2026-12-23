"""Run the web worker on a merge checkout even when the PR uses an older workflow."""

import os
import sys

from Tools.CI.Sources.web_worker import main


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:], os.environ))
