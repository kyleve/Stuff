"""Check the current CircleCI jobs and the original pre-scheduling request."""

import os
from pathlib import Path
import sys


if __name__ == "__main__":
    root = Path(__file__).resolve().parents[1]
    sys.path.insert(0, str(root))
    from Tools.CI import ios_handoff

    ios_handoff.verify(root, os.environ)
