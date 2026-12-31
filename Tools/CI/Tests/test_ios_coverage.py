"""The original request, build and execution must all agree."""

from contextlib import redirect_stdout
import hashlib
import io
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import Mock, patch
from xml.etree import ElementTree as ET

from Tools.Apple import artifacts, xcode
from Tools.Apple.artifacts import GROUP
from Tools.CI import ios_coverage, ios_request, ios_run, ios_scope


HOST = "Tests/Host"
A = "Tests/OrchardTests"
B = "Tests/BasketTests"
OWNERS = {"Pear": "OrchardTests", "Apple": "OrchardTests", "Fruit": "BasketTests"}
SCHEME = artifacts.FULL
IMAGE = "Tests/ArtSnapshotTests"


def listing(scheme, identifiers):
    tests = [{"identifier": name} for name in identifiers]
    return {
        scheme: dict(
            errors=[],
            values=[dict(testPlan=scheme, enabledTests=tests, disabledTests=[])],
        )
    }


class InventoryTests(unittest.TestCase):
    def test_ios_inventory_excludes_desktop_products_but_keeps_catalyst_apps(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            (root / "Apps").mkdir()
            (root / "Tests").mkdir()
            (root / "Apps/Project.swift").write_text(
                '.target(name: "Server", destinations: [.mac], product: .app),'
                '.target(name: "Updates", destinations: [.mac], product: .bundle),'
                '.target(name: "Reader", destinations: [.iPad, .macCatalyst], product: .app),'
            )
            (root / "Tests/Project.swift").write_text(
                'unitTests(name: "ReaderTests", sources: []),'
                'unitTests(name: "ArtSnapshotTests", sources: []),'
            )
            with patch.object(ios_scope, "grouped_bundles", return_value=set()):
                self.assertEqual(ios_scope.inventory(root).apps, {"Apps/Reader"})


class CoverageTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.directory = self.root / ".build/ci-test-build"
        self.results = self.directory / "results"
        self.results.mkdir(parents=True)
        self.source = ios_scope.Scope(
            {HOST}, set(), {A, B}, {IMAGE}, {A, B}, install_npm=True
        )
        products = {HOST: {"bundleId": "host"}, GROUP: {"bundleId": "tests"}}
        self.prepare(
            dict(units=[A], images=[], products=products, owners=OWNERS),
            {SCHEME: "unit.xctestrun"},
            "serial",
        )
        cases = [f"GroupedLibraryTests/{name}/ripens()" for name in OWNERS]
        cases.append("GroupedLibraryTests/Apple/blooms()")
        self.receipt = dict(
            job="mac",
            compiled=listing(SCHEME, cases),
            invocation=dict(
                scheme=SCHEME,
                product="/mac/.build/ci-test-build/unit.xctestrun",
                filters=[
                    f"-only-testing:GroupedLibraryTests/{name}"
                    for name in ("Apple", "Pear")
                ],
                response=None,
            ),
        )
        self.report = ET.Element("testsuites")
        for name, method in (
            ("Apple", "blooms"),
            ("Apple", "ripens"),
            ("Pear", "ripens"),
        ):
            suite = f"OrchardTests/{name}"
            ET.SubElement(self.report, "testcase", file=suite, id=f"{suite}/{method}()")

    def prepare(self, work, schemes, layout):
        self.request = dict(
            merge="tested",
            work=dict(work, mode="focused", apps=[HOST], installNpm=False),
        )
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
                "schemes": schemes,
                "groupedSuiteOwners": work.get("owners", {}),
            },
        )
        self.build = {
            "workflow": "current",
            "job": "mac",
            "commit": "tested",
            "layout": layout,
            "request": ios_request.digest(self.request),
            "manifest": ios_coverage.manifest_id(self.directory),
            "swiftChecks": ["layout", "implicit"],
            "products": json.loads(json.dumps(work["products"])),
        }
        self.write("build.json", self.build)

    def write(self, name, value):
        (self.directory / name).write_bytes(ios_request.canonical(value))

    def record(self, worker, receipt, report):
        xml = ET.tostring(report)
        (self.results / f"{worker}.xml").write_bytes(xml)
        self.write(
            f"results/{worker}.json",
            dict(
                receipt,
                worker=worker,
                build=ios_request.digest(self.build),
                xml=hashlib.sha256(xml).hexdigest(),
            ),
        )

    def verify(self):
        self.record("units", self.receipt, self.report)
        self.verify_results()

    def verify_results(self):
        with redirect_stdout(io.StringIO()):
            ios_coverage.verify(
                self.root,
                self.directory,
                self.request,
                self.build["layout"],
                source=self.source,
                workflow="current",
                jobs={
                    "build-ios-tests": "mac",
                    "test-ios": "list",
                    "snapshot": "images",
                },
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
        self.write("build.json", dict(self.build, request=ios_request.digest(changed)))
        with self.assertRaisesRegex(ValueError, "original request"):
            self.verify()

    def test_snapshots_alone_still_require_listing_and_empty_intake(self):
        case = "ArtSnapshotTests/Scene/paints()"
        scene = "ArtSnapshotTests/Scene"
        partition = [["OtherSnapshotTests/Scene"], [scene], [], []]
        image = artifacts.SNAPSHOTS
        self.prepare(
            dict(units=[], images=[IMAGE], products={HOST: {}, IMAGE: {}}),
            {image: "image.xctestrun"},
            "sharded",
        )

        def enumerate_images(folder, *args):
            self.assertIn("--snapshots", args)
            output = args[args.index("--enumerate-cases") + 1]
            folder.mkdir(parents=True)
            output.write_bytes(ios_request.canonical(listing(image, [case])[image]))

        def run_images(directory, work, scheme, flags, common, output):
            assignment = flags[flags.index("--only-file") + 1]
            hydrate.assert_called_once_with(
                ["./snapshot-shards", "hydrate", "--assignment", assignment], check=True
            )
            self.assertEqual(flags[flags.index("--record") + 1], "never")
            self.assertTrue({"--snapshots", "--review", "--timings"} <= set(flags))
            painted = ET.Element("testsuites")
            ET.SubElement(painted, "testcase", file=scene, id=case)
            output.parent.mkdir()
            output.write_bytes(ET.tostring(painted))
            return dict(
                scheme=scheme,
                product="/mac/.build/ci-test-build/image.xctestrun",
                filters=["-only-testing", "@assignment"],
                response=assignment.read_text().splitlines(),
            )

        with (
            patch.object(ios_scope, "load_plan"),
            patch.object(
                ios_scope, "execution_partition", return_value=([], partition)
            ),
            patch.object(ios_request, "ROOT", self.root),
            patch.object(ios_run.subprocess, "run") as hydrate,
            patch.object(ios_run, "invoke", side_effect=enumerate_images),
            patch.object(ios_run, "run_tests", side_effect=run_images) as runner,
        ):
            scope = ios_scope.resolve(self.source, self.request["work"], "sharded")
            for name, assigned in scope.assignments(self.root, "sharded").items():
                folder = self.root / name
                folder.mkdir()
                job = "list" if name == "units" else "images"
                with patch.dict(os.environ, CIRCLE_WORKFLOW_JOB_ID=job):
                    ios_run.execute(
                        self.directory,
                        folder,
                        scope,
                        self.build,
                        name,
                        assigned,
                        full=False,
                        shared=True,
                    )
            self.verify_results()
            hydrate.assert_called_once()
            runner.assert_called_once()
            listed = ios_coverage.read(self.results / "units.json")
            self.write("results/units.json", dict(listed, compiled={}))
            with self.assertRaisesRegex(ValueError, "Missing compiled inventory"):
                self.verify_results()
            self.write("results/units.json", listed)
            result = ios_coverage.read(self.results / "snapshots-1.json")
            with patch.dict(result["invocation"], response=partition[0]):
                self.write("results/snapshots-1.json", result)
                with self.assertRaisesRegex(ValueError, "Wrong test assignment"):
                    self.verify_results()
            self.write("results/snapshots-1.json", result)
            (self.results / "snapshots-3.json").unlink()
            with self.assertRaisesRegex(ValueError, "Missing or unexpected worker"):
                self.verify_results()

    def test_generation_uses_only_the_selected_inputs_without_workspace_hooks(self):
        for focused, npm, selection in (
            (False, True, ""),
            (True, True, f"{IMAGE},{HOST}"),
            (True, False, HOST),
        ):
            scope = ios_scope.Scope(
                {HOST}, set(), set(), {IMAGE} if npm else set(), set(), install_npm=npm
            )
            run = Mock(return_value=Mock(returncode=0))
            with (
                self.subTest(selection=selection),
                redirect_stdout(io.StringIO()),
                patch.dict(os.environ, TUIST_IOS_SELECTION="stale"),
            ):
                ios_run.generate(
                    xcode.Session(self.root, run=run), scope, focused=focused
                )
                commands = [call.args[0] for call in run.call_args_list]
                self.assertEqual(commands.pop(), ["./xcode", "--no-open"])
                self.assertEqual(
                    run.call_args.kwargs["env"]["TUIST_IOS_SELECTION"], selection
                )
                self.assertEqual(
                    commands,
                    [["mise", "exec", "--", "npm", "ci", "--ignore-scripts"]]
                    if npm
                    else [],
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
                "swiftChecks": ["layout", "implicit"],
            },
        }
        path = self.root / "empty"
        (path / "checks").mkdir(parents=True)

        def verify():
            ios_coverage.verify(
                self.root,
                path,
                request,
                "none",
                source=self.source,
                workflow="current",
                jobs={},
            )

        verify()
        request["work"]["swiftChecks"].pop()
        with self.assertRaisesRegex(ValueError, "Swift"):
            verify()
        request["work"]["swiftChecks"].append("implicit")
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
        self.report.set("tests", "4")
        with self.assertRaisesRegex(ValueError, "inconsistent tests"):
            self.verify()
