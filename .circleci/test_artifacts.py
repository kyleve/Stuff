#!/usr/bin/env python3
from pathlib import Path
import sys


if __name__ == "__main__":
    sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
    from Tools.Testing.Sources.test_artifacts import main

    raise SystemExit(main())
