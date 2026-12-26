"""Run the boundary converters' offline tests with their pinned GIS wheels."""

from collections import Counter
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
import venv


BOUNDARIES = Path(__file__).resolve().parents[1]


def case_ids(suite):
    for test in suite:
        if isinstance(test, unittest.TestSuite):
            yield from case_ids(test)
        else:
            yield test.id()


def verify(suite):
    # unittest consumes the suite as it runs. Snapshot the expected cases first.
    expected = Counter(case_ids(suite))
    if not expected or any(count != 1 for count in expected.values()):
        raise ValueError("Expected unique, nonempty RegionKit GIS tests")
    completed = Counter()

    class Results(unittest.TextTestResult):
        def addSuccess(self, test):
            completed[test.id()] += 1
            super().addSuccess(test)

    result = unittest.TextTestRunner(resultclass=Results).run(suite)
    if not result.wasSuccessful() or completed != expected:
        raise ValueError(
            "RegionKit GIS tests failed or did not complete every discovered case"
        )


def main():
    if sys.version_info[:2] != (3, 12):
        sys.exit("RegionKit GIS tests require Python 3.12")
    with tempfile.TemporaryDirectory(prefix="regionkit-gis-") as directory:
        venv.create(directory, with_pip=True)
        python = Path(directory) / "bin/python"
        subprocess.run(
            [
                python,
                "-Im",
                "pip",
                "install",
                "--disable-pip-version-check",
                "--only-binary=:all:",
                "-r",
                BOUNDARIES / "requirements-boundaries.txt",
            ],
            check=True,
        )
        subprocess.run(
            [python, "-EBs", Path(__file__).resolve(), "--verify"],
            cwd=directory,
            check=True,
        )
        # An imported module can exit zero before the runner sees any cases.
        if not (Path(directory) / "verified").is_file():
            sys.exit("Missing RegionKit GIS test results")


if __name__ == "__main__":
    if sys.argv[1:] == ["--verify"]:
        if sys.prefix == sys.base_prefix or not Path.cwd().samefile(sys.prefix):
            sys.exit("Expected a temporary GIS environment")
        verify(unittest.TestLoader().discover(str(BOUNDARIES / "Tests")))
        Path("verified").touch()
    else:
        main()
