"""Discover and run the repository's Python and Ruby tool tests."""

import argparse
from collections import Counter
import importlib
import json
from pathlib import Path
import subprocess
import unittest

from Tools.repository import repository_root, test_group as test_group


def discover(root, groups=(), *, language=None):
    """Find committed tests and local additions, including unstaged new groups."""
    if not (root / "Tools/Tests").is_dir():
        raise ValueError("Missing shared test root Tools/Tests")
    # A glob alone silently loses tests missing from a sparse checkout.
    paths = subprocess.check_output(
        [
            "git",
            "ls-files",
            "--cached",
            "--others",
            "--exclude-standard",
            "-z",
            "--",
            "Tools",
            "Apple",
        ],
        cwd=root,
        text=True,
    )
    files = {}
    for path in sorted(paths.split("\0")):
        group = test_group(path)
        if not group or (groups and group not in groups):
            continue
        if language and not path.endswith(".py" if language == "python" else ".rb"):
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
        raise ValueError(f"No {language or 'tool'} tests discovered")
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


def _python(root, files, list_only):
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
    if not result.wasSuccessful():
        return 1
    # startTest alone cannot prove completion. Match exactly one terminal result
    # per case before accepting the group, including intentional expected failures.
    completed = passed + [test.id() for test, _ in result.expectedFailures]
    observed = Counter(completed + [test.id() for test, _ in result.skipped])
    if observed != Counter(expected.keys()):
        raise ValueError("Python tool test results differ from discovery")
    # Pages is also a required integration suite on the web worker. An
    # unrelated passing case cannot substitute for a skipped publication.
    for name, source in expected.items():
        if source["group"] == "Pages" and name not in passed:
            raise ValueError(f"Required Pages test did not pass: {name}")
    missing = set(files.values()) - {expected[name]["group"] for name in completed}
    if missing:
        raise ValueError(f"All Python tests skipped in {', '.join(sorted(missing))}")
    return 0


def _ruby(root, files, list_only):
    return subprocess.run(
        [
            "mise",
            "exec",
            "--",
            "ruby",
            str(Path(__file__).with_suffix(".rb")),
            "list" if list_only else "run",
            json.dumps(files),
        ],
        cwd=root,
    ).returncode


def run(root, files, *, list_only=False):
    """Run the discovered files and verify each case before reporting success."""
    python = {path: group for path, group in files.items() if path.endswith(".py")}
    ruby = {path: group for path, group in files.items() if path.endswith(".rb")}
    if not files or len(python) + len(ruby) != len(files):
        raise ValueError("Expected Python or Ruby tool tests")
    if python and _python(root, python, list_only):
        return 1
    return _ruby(root, ruby, list_only) if ruby else 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--group", action="append", help="Group to run (repeatable)")
    parser.add_argument("--language", choices=("python", "ruby"))
    parser.add_argument(
        "--list", action="store_true", help="Print one JSON record per test"
    )
    args = parser.parse_args()
    root = repository_root(__file__)
    files = discover(root, args.group or (), language=args.language)
    return run(root, files, list_only=args.list)
