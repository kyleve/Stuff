"""Check the current CircleCI jobs and the original pre-scheduling request."""

import os
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from Tools.CI import ios, ios_handoff


if __name__ == "__main__":
    ios_handoff.verify(ios.ROOT, os.environ)
