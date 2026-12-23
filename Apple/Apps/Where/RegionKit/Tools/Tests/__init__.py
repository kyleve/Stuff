"""Offline fixtures for the RegionKit boundary release tools."""

from pathlib import Path
import sys

# Discovery starts in Tools. Mirror the converter's script directory so
# the same sibling imports work in the GIS tests and in a release build.
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "Boundaries/Sources"))
