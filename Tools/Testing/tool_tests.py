"""Discover and run the repository's Python tool tests."""

import argparse
from collections import Counter
import importlib
import json
from pathlib import Path
import subprocess
import sys
import unittest

from Tools.repository import checkout_files, repository_root, test_group


def discover(root, groups=()):
    """Find committed tests and local additions, including unstaged new groups."""
    if not (root / "Tools/Tests").is_dir():
        raise ValueError("Missing shared test root Tools/Tests")
    files = {}
    for path in checkout_files(root, "Tools", "Apple"):
        group = test_group(path)
        if not group or (groups and group not in groups):
            continue
        source = root / path
        if not source.is_file() or source.resolve() != source:
            raise ValueError(f"Missing or linked tool test: {path}")
        if path in files:
            raise ValueError(f"Duplicate tool test: {path}")
        files[path] = group
    missing = set(groups) - set(files.values())
    if missing:
        raise ValueError(f"Unknown or empty test group: {', '.join(sorted(missing))}")
    if not files:
        raise ValueError("No Python tool tests discovered")
    return files


def cases(suite):
    for item in suite:
        if isinstance(item, unittest.TestSuite):
            yield from cases(item)
        else:
            yield item


def python_suite(root, files):
    loader = unittest.TestLoader()
    suite = unittest.TestSuite()
    expected = {}
    for path, group in files.items():
        name = ".".join(Path(path).with_suffix("").parts)
        module = importlib.import_module(name)
        if Path(module.__file__).resolve() != root / path:
            raise ValueError(f"Shadowed module {name}: loaded {module.__file__}")
        tests = loader.loadTestsFromModule(module)
        if loader.errors:
            raise ValueError("\n".join(loader.errors))
        if not tests.countTestCases():
            raise ValueError(f"No tests loaded from {path}")
        for case in cases(tests):
            if case.id() in expected:
                raise ValueError(f"Duplicate test: {case.id()}")
            if type(case).__module__ != name:
                raise ValueError(f"Unexpected test {case.id()} in {path}")
            expected[case.id()] = {"file": path, "group": group}
        suite.addTests(tests)
    return suite, expected


def run(root, files, *, list_only=False, report=None):
    """Match one terminal result to every discovered case."""
    suite, expected = python_suite(root, files)
    if list_only:
        for name, source in expected.items():
            print(json.dumps(dict(source, id=name, language="python")), flush=True)
        return 0

    passed = []

    class Results(unittest.TextTestResult):
        def addSuccess(self, test):
            passed.append(test.id())
            super().addSuccess(test)

    result = unittest.TextTestRunner(resultclass=Results).run(suite)
    for test, reason in result.skipped:
        print(f"Skipped {test.id()} ({reason})", file=sys.stderr)
    if not result.wasSuccessful():
        return 1
    # startTest alone cannot prove completion. Match exactly one terminal result
    # per case before accepting the group, including intentional expected failures.
    completed = passed + [test.id() for test, _ in result.expectedFailures]
    observed = Counter(completed + [test.id() for test, _ in result.skipped])
    if observed != Counter(expected.keys()):
        raise ValueError("Python tool test results differ from discovery")
    missing = set(files.values()) - {expected[name]["group"] for name in completed}
    if missing:
        raise ValueError(f"All Python tests skipped in {', '.join(sorted(missing))}")
    if report is not None:
        with report.open("x") as stream:
            json.dump(passed, stream)
    return 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--group", action="append", help="Group to run (repeatable)")
    output = parser.add_mutually_exclusive_group()
    output.add_argument(
        "--report",
        type=Path,
        help="Write the IDs of passing tests after a successful run",
    )
    output.add_argument(
        "--list", action="store_true", help="Print one JSON record per test"
    )
    args = parser.parse_args()
    root = repository_root(__file__)
    files = discover(root, args.group or ())
    try:
        return run(root, files, list_only=args.list, report=args.report)
    except SystemExit as error:
        # An exit during import or a custom test run bypasses result accounting.
        if error.code:
            raise
        raise ValueError("Python test exited before reporting results") from error


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (ValueError, ImportError, OSError, subprocess.CalledProcessError) as error:
        sys.exit(f"error: {error}")
