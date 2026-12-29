"""The original request, build and execution must all agree."""

from contextlib import redirect_stdout
import hashlib
import io
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
from xml.etree import ElementTree as ET

from Tools.Apple import artifacts
from Tools.Apple.ios_inputs import GROUP
from Tools.CI import ios, ios_coverage, ios_scope


HOST = "Tests/Host"
A = "Tests/OrchardTests"
B = "Tests/BasketTests"
OWNERS = {"Pear": "OrchardTests", "Apple": "OrchardTests", "Fruit": "BasketTests"}
SCHEME = artifacts.FULL


class CoverageTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.directory = self.root / ".build/ci-test-build"
        self.results = self.directory / "results"
        self.results.mkdir(parents=True)
        inventory = ios_scope.Scope({HOST}, set(), {A, B}, set(), {A, B})
        declaration = patch.object(ios_scope, "inventory", return_value=inventory)
        declaration.start()
        self.addCleanup(declaration.stop)
        products = {HOST: {"bundleId": "host"}, GROUP: {"bundleId": "tests"}}
        self.request = {
            "merge": "tested",
            "work": {
                "mode": "focused",
                "apps": [HOST],
                "units": [A],
                "images": [],
                "products": products,
                "owners": OWNERS,
            },
        }
        self.write("request.json", self.request)
        self.write(
            "manifest.json",
            {
                "formatVersion": artifacts.FORMAT_VERSION,
                "artifactRoot": "/mac/.build/ci-test-build",
                "productsRoot": str(artifacts.PRODUCTS),
                "builtProducts": str(artifacts.BUILT_PRODUCTS),
                "checkout": "/mac",
                "workflow": "current",
                "commit": "tested",
                "schemes": {SCHEME: "unit.xctestrun"},
                "groupedSuiteOwners": OWNERS,
            },
        )
        self.build = {
            "workflow": "current",
            "job": "mac",
            "commit": "tested",
            "layout": "serial",
            "request": ios.digest(self.request),
            "manifest": ios_coverage.manifest_id(self.directory),
            "swiftChecks": ["layout", "implicit"],
            "products": json.loads(json.dumps(products)),
        }
        self.write("build.json", self.build)
        self.receipt = {
            "worker": "units",
            "job": "mac",
            "build": ios.digest(self.build),
            "compiled": {
                SCHEME: {
                    "errors": [],
                    "values": [
                        {
                            "testPlan": SCHEME,
                            "enabledTests": [
                                {"identifier": f"GroupedLibraryTests/{name}/ripens()"}
                                for name in OWNERS
                            ],
                            "disabledTests": [],
                        }
                    ],
                }
            },
            "invocation": {
                "scheme": SCHEME,
                "product": "/mac/.build/ci-test-build/unit.xctestrun",
                "filters": [
                    f"-only-testing:GroupedLibraryTests/{name}"
                    for name in ("Apple", "Pear")
                ],
                "response": None,
            },
        }
        self.report = ET.Element("testsuites")
        for name in ("Apple", "Pear"):
            suite = f"OrchardTests/{name}"
            ET.SubElement(self.report, "testcase", file=suite, id=suite + "/ripens()")

    def write(self, name, value):
        (self.directory / name).write_bytes(ios.canonical(value))

    def verify(self):
        xml = ET.tostring(self.report)
        (self.results / "units.xml").write_bytes(xml)
        self.write(
            "results/units.json",
            dict(self.receipt, xml=hashlib.sha256(xml).hexdigest()),
        )
        with redirect_stdout(io.StringIO()):
            ios_coverage.verify(
                self.root,
                self.directory,
                self.request,
                "serial",
                workflow="current",
                jobs={"build-ios-tests": "mac"},
            )

    def test_compile_the_group_and_run_every_case_of_the_selected_member(self):
        self.verify()
        self.report.remove(self.report[0])
        with self.assertRaisesRegex(ValueError, "compiled cases"):
            self.verify()

    def test_even_a_passing_case_cannot_replace_the_requested_filters(self):
        self.receipt["invocation"]["filters"] = [
            "-only-testing:GroupedLibraryTests/Apple/ripens()"
        ]
        with self.assertRaisesRegex(ValueError, "Unit filter"):
            self.verify()

    def test_old_attempt_or_different_product_cannot_verify(self):
        self.receipt["job"] = "old"
        with self.assertRaisesRegex(ValueError, "misplaced"):
            self.verify()
        self.receipt["job"] = "mac"
        self.build["products"][HOST]["bundleId"] = "wrong"
        self.write("build.json", self.build)
        with self.assertRaisesRegex(ValueError, "Built products"):
            self.verify()

    def test_cannot_rewrite_the_request_and_recompute_a_matching_digest(self):
        changed = dict(self.request, work=dict(self.request["work"], units=[B]))
        self.write("request.json", changed)
        self.write("build.json", dict(self.build, request=ios.digest(changed)))
        with self.assertRaisesRegex(ValueError, "original request"):
            self.verify()

    def test_snapshots_alone_still_require_listing_and_empty_intake(self):
        scope = ios_scope.Scope(
            {HOST}, set(), set(), {"Tests/ArtSnapshotTests"}, {A, B}
        )
        partition = [["OtherSnapshotTests/Scene"], ["ArtSnapshotTests/Scene"], [], []]
        with (
            patch.object(ios_scope, "load_plan"),
            patch.object(
                ios_scope, "execution_partition", return_value=([], partition)
            ),
        ):
            self.assertEqual(
                scope.assignments(self.root, "sharded"),
                {
                    "units": set(),
                    "snapshots-0": set(),
                    "snapshots-1": {"ArtSnapshotTests/Scene"},
                    "snapshots-2": set(),
                    "snapshots-3": set(),
                },
            )
            self.assertEqual(
                scope.assignments(self.root, "serial"),
                {"units": set(), "snapshots-0": {"ArtSnapshotTests/Scene"}},
            )

    def test_zero_build_requires_both_swift_checks_and_no_products(self):
        request = {
            "work": {
                "mode": "empty",
                "apps": [],
                "units": [],
                "images": [],
                "products": {},
                "prerequisites": [],
                "inputs": ["matching", "matching"],
                "paths": ["Plans/Example.md"],
            },
            "swiftChecks": ["layout", "implicit"],
        }
        path = self.root / "empty"
        (path / "checks").mkdir(parents=True)

        def verify():
            ios_coverage.verify(
                self.root, path, request, "none", workflow="current", jobs={}
            )

        verify()
        request["swiftChecks"].pop()
        with self.assertRaisesRegex(ValueError, "Swift"):
            verify()
        request["swiftChecks"].append("implicit")
        (path / "manifest.json").touch()
        with self.assertRaisesRegex(ValueError, "unexpected products"):
            verify()

    def test_explicit_zero_is_different_from_failed_or_incomplete_reporting(self):
        for report in (
            "<partial/>",
            '<testsuites><testsuite errors="1"/></testsuites>',
        ):
            with self.assertRaises(ValueError):
                ios_coverage.check_cases(ET.fromstring(report), "snapshots-3", set())
        self.report.set("tests", "3")
        with self.assertRaisesRegex(ValueError, "inconsistent tests"):
            self.verify()
