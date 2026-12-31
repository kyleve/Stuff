"""Graph decisions use small, independent target and merge inventories."""

from copy import deepcopy
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
from unittest.mock import patch

from Tools.Apple.artifacts import GROUP
from Tools.Apple.ios_inputs import Graph
from Tools.Apple import ios_inputs
from Tools.Architecture.ownership_rules import CONFIG
from Tools.CI import ios, mac_lint
from Tools.Testing.grouped_tests import only_expectations
from Tools.InstallerKit.Examples.fixture_files import fixture_inputs


EDIT = "Apple/Feature.swift"
APP = "Apps/Reader"
HOST = "Tests/Host"
UNIT = "Tests/FeatureTests"
SIBLING = "Tests/OtherTests"
IMAGE = "Tests/FeatureSnapshotTests"


def graph():
    links = {
        APP: {"./Common"},
        "Apps/Other": {"./Common"},
        HOST: set(),
        UNIT: {"./Feature", HOST},
        IMAGE: {HOST},
        SIBLING: {HOST},
        GROUP: {"./Feature", HOST},
        "./Common": set(),
        "./Feature": set(),
    }
    products = {name: {} for name in links if not name.startswith("./")}
    return Graph(
        links,
        {EDIT: {"./Feature"}},
        products,
        {APP, "Apps/Other", HOST},
        {UNIT, SIBLING},
        {IMAGE},
        {UNIT, SIBLING},
    )


class SelectionTests(unittest.TestCase):
    def test_unchanged_exception_forces_full_work_for_edits_and_removals(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            ios.git(root, "init", "-q", "-b", "trial")
            source = root / EDIT
            source.parent.mkdir()
            config = root / CONFIG
            config.parent.mkdir(parents=True)
            config.write_text(
                json.dumps(
                    {
                        "exceptions": [
                            {
                                "path": EDIT,
                                "rule": "unowned-source",
                                "reason": "Move fixture",
                                "issue": "https://linear.app/kve/issue/STU-123",
                            }
                        ]
                    }
                )
            )

            def tree():
                ios.git(root, "add", "-A")
                return ios.git(root, "write-tree").strip()

            source.write_text("let value = 1")
            base = tree()
            source.write_text("let value = 2")
            edited = tree()
            source.unlink()
            removed = tree()
            for left, right in ((base, edited), (base, removed), (removed, base)):
                with self.subTest(left=left, right=right):
                    work = ios.predict(root, left, right, prepare=self.fail)
                    self.assertEqual(work["mode"], "full")
                    self.assertIn(f"Ownership exception: {EDIT}", work["reason"])

    def test_neither_full_fallback_nor_successful_lint_can_hide_changed_pins(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory).resolve()
            ios.git(root, "init", "-q", "-b", "test")
            pin = root / "Package.resolved"
            pin.write_text("reviewed")
            ios.git(root, "add", "Package.resolved")
            ios.git(
                root,
                "-c",
                "user.name=Test",
                "-c",
                "user.email=test@example.org",
                "-c",
                "commit.gpgSign=false",
                "-c",
                "core.hooksPath=/dev/null",
                "commit",
                "-qm",
                "Initial",
            )
            revision = ios.git(root, "rev-parse", "HEAD").strip()
            installer = root / "Tools/Apple/install-packages.sh"
            installer.parent.mkdir(parents=True)
            installer.write_text("echo different > Package.resolved\n")
            with (
                patch.object(ios, "ROOT", root),
                patch.object(
                    ios_inputs,
                    "export",
                    side_effect=ios_inputs.UnknownInput("missing suite"),
                ),
                self.assertRaisesRegex(ValueError, "resolved pins changed"),
            ):
                ios.evaluate(root, revision, {})
            pin.write_text("reviewed")
            with (
                patch.object(mac_lint, "ROOT", root),
                patch.object(mac_lint.lint, "run", return_value=0),
                self.assertRaisesRegex(ValueError, "resolved pins changed"),
            ):
                mac_lint.run(revision)
            pin.write_text("reviewed")
            installer.write_text("exit 17\n")
            with (
                patch.object(mac_lint, "ROOT", root),
                patch.object(mac_lint.lint, "run", side_effect=self.fail),
                self.assertRaises(subprocess.CalledProcessError) as failure,
            ):
                mac_lint.run(revision)
            self.assertEqual(failure.exception.returncode, 17)

    def test_checkout_readers_match_the_audited_input_boundaries(self):
        # Otherwise a change to a shared helper can silently disable every
        # later selection, including those on unrelated branches.
        ios_inputs.Checkout(ios.ROOT, ios.files_at(ios.ROOT, "HEAD")).check_readers()

    def test_source_paths_can_hide_runtime_inputs(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            reader = root / "Reader.swift"
            reader.write_text("let id = #fileID")
            ios_inputs.check_runtime_inputs(root, [reader.name])
            reader.write_text("let root = URL(fileURLWithPath: #filePath)")
            with self.assertRaisesRegex(ios_inputs.UnknownInput, reader.name):
                ios_inputs.check_runtime_inputs(root, [reader.name])

    def test_a_preexisting_scheme_script_can_read_outside_the_graph(self):
        def action():
            return {"preActions": [], "postActions": []}

        schemes = [
            dict(name=name, buildAction=action(), testAction=action())
            for name in (ios_inputs.UNIT, ios_inputs.FULL, ios_inputs.SNAPSHOTS)
        ]
        ios_inputs.aggregate_schemes(schemes)
        with self.assertRaisesRegex(ValueError, "one aggregate scheme"):
            ios_inputs.aggregate_schemes(schemes + [schemes[-1]])
        schemes[-1]["testAction"]["preActions"].append({"script": "cat Plans/today.md"})
        with self.assertRaisesRegex(ios_inputs.UnknownInput, "Unaccounted"):
            ios_inputs.aggregate_schemes(schemes)

    def select(self, left, right, old=None, new=None, isolated=False):
        return ios.select(
            left,
            right,
            {EDIT: "a"} if old is None else old,
            {EDIT: "b"} if new is None else new,
            isolated=lambda names: isolated,
        )

    def test_consumer_paths_never_join_across_revisions(self):
        old, new = graph(), graph()
        old.links[APP].add("./Feature")
        new.links[IMAGE].add(APP)
        for source in (old, new):
            self.assertNotIn(IMAGE, source.consumers([EDIT])[EDIT])
        for path in (EDIT, "Plans/Example.md"):
            self.assertEqual(
                self.select(old, new, {path: "a"}, {path: "b"})["mode"], "full"
            )

    def test_building_a_shared_prerequisite_does_not_select_its_other_consumers(self):
        source = graph()
        source.links[APP].add("./Feature")
        result = self.select(source, source)
        self.assertEqual(result["apps"], [APP, HOST])
        self.assertIn("./Common", result["prerequisites"])
        self.assertIn("Apps/Other", result["omitted"]["apps"])

    def test_broad_impact_keeps_the_evidence_for_both_revisions(self):
        source = graph()
        source.owners[EDIT] = source.outputs
        request = self.select(source, source)
        self.assertEqual(request["mode"], "full")
        for side in ("base", "merge"):
            self.assertIn([IMAGE], request["chains"][EDIT][side])

    def test_unchanged_sources_can_have_new_evaluated_inputs(self):
        old, new = graph(), graph()
        new.configuration[APP] = ios_inputs.build_settings(
            {"settings": {"base": {"SWIFT_ACTIVE_COMPILATION_CONDITIONS": "REVIEW"}}}
        )
        self.assertEqual(
            self.select(old, new, {"Plans/Notes.md": "a"}, {"Plans/Notes.md": "b"})[
                "mode"
            ],
            "full",
        )
        with self.assertRaises(ios_inputs.UnknownInput):
            ios_inputs.build_settings(
                {
                    "settings": {
                        "configurations": [{"name": "Debug"}, {"xcconfig": "outside"}]
                    }
                }
            )

    def test_host_swaps_change_the_request_even_with_identical_products(self):
        app, other, ext = "Apps/One", "Apps/Two", "Apps/Widget"
        apps = {app, other}
        products = {UNIT: {"product": "unit_tests"}, ext: {"product": "app_extension"}}
        links = {UNIT: {app}, other: {ext}, app: set()}
        self.assertEqual(
            dict(ios_inputs.embedding_apps(products, links, apps)),
            {UNIT: app, ext: other},
        )
        links[UNIT] = {other}
        links[app], links[other] = links[other], links[app]
        self.assertEqual(
            dict(ios_inputs.embedding_apps(products, links, apps)),
            {UNIT: other, ext: app},
        )
        links[other].add(ext)
        with self.assertRaises(ios_inputs.UnknownInput):
            dict(ios_inputs.embedding_apps(products, links, apps))

    def test_removing_an_input_still_obligates_its_old_readers(self):
        old, new = graph(), graph()
        old.owners[EDIT] = {APP, IMAGE}
        new.owners.clear()
        # A resource copy alone cannot justify narrowing a repair.
        self.assertEqual(self.select(old, new, new={})["mode"], "full")
        old.source_owners[EDIT] = {APP}
        result = self.select(old, new, new={})
        self.assertEqual(result["images"], [IMAGE])
        self.assertEqual(result["units"], [])
        self.assertEqual(result["apps"], [APP, HOST])
        new.apps.remove(APP)
        self.assertEqual(self.select(old, new, new={})["mode"], "full")

    def test_an_unchanged_reader_can_gain_a_second_role(self):
        old, new = graph(), graph()
        old.source_owners[EDIT] = new.source_owners[EDIT] = {"./Feature"}
        new.resource_owners[EDIT] = {"./Feature"}
        for graph_before, graph_after in ((old, new), (new, old)):
            work = self.select(
                graph_before,
                graph_after,
                {EDIT: "same"},
                {EDIT: "same", "Plans/Example.md": "new"},
            )
            self.assertEqual(work["mode"], "full")

    def test_unsupported_file_inputs_prevent_reductions(self):
        flags = {
            "string": {
                "_0": "-Wl,-sectcreate,__TEXT,__notes,$(SRCROOT)/../Plans/Notes.md"
            }
        }
        for name, content in (
            ("OTHER_LDFLAGS[sdk=iphonesimulator*]", flags),
            ("INFOPLIST_PREFIX_HEADER", {"string": {"_0": "../Plans/Notes.md"}}),
        ):
            with self.subTest(name), self.assertRaises(ios_inputs.UnknownInput):
                ios_inputs.build_settings({"settings": {"base": {name: content}}})

    def test_shared_compile_survives_an_isolated_execution(self):
        both = graph()
        both.products[GROUP]["host"] = HOST
        both.owners[EDIT] = {UNIT, GROUP}
        both.source_owners[EDIT] = {UNIT, GROUP}
        request = self.select(both, both, isolated=True)
        self.assertEqual(request["units"], [UNIT])
        self.assertEqual(set(request["products"]), {HOST, GROUP})
        self.assertEqual(request["compiledOnly"], [SIBLING])
        report = "\n".join(ios.explain(request))
        self.assertIn(f"Build {HOST}\n  Embed {GROUP}", report)
        self.assertRegex(report, rf"Compile only +{SIBLING}")
        self.assertNotIn("Omit units", report)
        self.assertEqual(set(self.select(both, both)["units"]), {UNIT, SIBLING})
        copied = deepcopy(both)
        copied.resource_owners[EDIT] = {UNIT, GROUP}
        for old, new in ((copied, copied), (both, copied), (copied, both)):
            self.assertEqual(
                set(self.select(old, new, isolated=True)["units"]), {UNIT, SIBLING}
            )
        both.owners[EDIT].add(SIBLING)
        self.assertEqual(
            set(self.select(both, both, isolated=True)["units"]), {UNIT, SIBLING}
        )

    def test_unexplained_inventory_changes_prevent_both_kinds_of_reduction(self):
        doc = "Plans/project/notes.md"
        old = graph()
        new = deepcopy(old)
        for include_source in (False, True):
            base = {EDIT: "a"}
            merge = {doc: "new", EDIT: "b" if include_source else "a"}
            self.assertEqual(
                self.select(old, old, base, merge)["mode"],
                "focused" if include_source else "empty",
            )
            new.owners["other"] = {APP}
            self.assertEqual(self.select(old, new, base, merge)["mode"], "full")
        self.assertEqual(
            self.select(old, old, new={"Apple/unknown.swift": "new"})["mode"], "full"
        )
        self.assertEqual(self.select(old, old, {}, {})["mode"], "full")

    def test_root_commands_modes_links_and_tool_changes_take_the_early_full_path(self):
        regular = "100644 blob a"
        for name in (
            "test",
            "tool.py",
            ".circleci/config.yml",
            "Apps/Project.swift",
            "Tools/CI/ios.py",
            "Package.swift",
        ):
            for old, new in (
                ({}, {name: regular}),
                ({name: regular}, {}),
                ({name: regular}, {name: "100755 blob a"}),
            ):
                with self.subTest(name=name):
                    self.assertIn(name, ios.preflight(old, new))
        self.assertIn("link", ios.preflight({}, {"Plans/example.md": "120000 blob x"}))
        for old, new in ((regular, "100755 blob a"), ("100755 blob a", regular)):
            self.assertIn(
                "root command", ios.preflight({"tool.py": old}, {"tool.py": new})
            )
        self.assertIn("root input", ios.preflight({}, {"LICENSE": regular}))

    def test_a_plan_illustration_can_also_be_an_app_resource(self):
        path = "Plans/Example/diagram.svg"
        initial = {EDIT: "100644 blob source", path: "100644 blob a"}
        diff = (initial, {**initial, path: "100644 blob b"})
        self.assertFalse(ios.preflight(*diff))
        source = graph()
        empty = self.select(source, source, *diff)
        self.assertEqual(empty["mode"], "empty")
        self.assertIn("Skip all iOS builds and tests", "\n".join(ios.explain(empty)))
        source.owners[path] = {APP}
        self.assertEqual(self.select(source, source, *diff)["apps"], [APP])

    def test_site_install_follows_the_lockfile_consumer_through_the_build(self):
        source = graph()
        old, new = [{EDIT: v, "package-lock.json": "pin"} for v in ("a", "b")]
        source.owners["package-lock.json"] = {IMAGE}
        self.assertFalse(self.select(source, source, old, new)["installNpm"])
        source.owners["package-lock.json"] = {HOST}
        self.assertTrue(self.select(source, source, old, new)["installNpm"])

    def test_workspace_inputs_use_one_boundary_at_any_depth(self):
        manifest = "Web/Editor/package.json"
        files = [
            manifest,
            "Web/Editor/src/package.json",
            "Plans/Tools/InstallerKit/example.md",
            "Web/Editor/src/page.ts",
        ]
        self.assertEqual(list(fixture_inputs(files)), [manifest])

    @unittest.skipUnless(shutil.which("xcrun"), "requires Xcode's SwiftSyntax")
    def test_only_existing_plain_expectations_can_narrow_the_shared_module(self):
        with tempfile.TemporaryDirectory() as directory:
            old, new = Path(directory, "old"), Path(directory, "new")
            old.mkdir()
            new.mkdir()
            source = 'struct Tests { @Test func run() { #expect(value == "one") } }'
            (old / "Case.swift").write_text(source)
            for text, expected in (
                (source.replace("one", "two"), True),
                (source.replace('"one"', '#"one"#'), True),
                (source.replace("#expect", "shared.value = 2; #expect"), False),
                (source.replace("one", r"\(mutate())"), False),
                (source.replace("one", "two") + "\nstruct Helper {}", False),
            ):
                (new / "Case.swift").write_text(text)
                self.assertEqual(
                    only_expectations(old, new, ["Case.swift"]), expected, text
                )
            for original in (
                '@Test(arguments: values { #expect(value == "one") }) func run() {}',
                'let shared = "café"',
            ):
                (old / "Case.swift").write_text(original)
                (new / "Case.swift").write_text(
                    original.replace("one", "two").replace("é", "e\u0301")
                )
                self.assertFalse(only_expectations(old, new, ["Case.swift"]))
