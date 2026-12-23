"""The comparison must detect losses independently of a green full assignment."""

import json
from pathlib import Path
from tempfile import TemporaryDirectory
from types import SimpleNamespace
import unittest

from Tools.CI.Sources.ci_affected import AffectedModules
from Tools.CI.Sources.ci_declarations import Declarations
from Tools.CI.Sources.ci_inventory import Inventory
from Tools.CI.Sources.ci_paths import HELPERS, SHARDS
from Tools.CI.Tests.Support.compare_affected import Comparison, children, expanded
from Tools.Tests.Support.git_repository import GitRepository


class ComparisonTests(unittest.TestCase):
    def test_another_edit_cannot_mask_a_dropped_group_or_a_direct_check(self):
        self.assert_guard_detects_missing(
            "Tools/CI/Tests/test_a.py",
            "Tools/CI/Tests/test_b.py",
            {"group:CI", HELPERS},
        )

    def test_a_second_signing_input_cannot_mask_either_missing_controller(self):
        self.assert_guard_detects_missing(
            "signing", "Gemfile", {"installer:deployed", "installer:proposed"}
        )

    def assert_guard_detects_missing(self, first, second, required):
        coverage = expanded(
            [{"suite": "python:Tools/Tests"}, {"suite": HELPERS}],
            {"CI": {"python"}, "Other": {"ruby"}},
        )
        self.assertEqual(coverage, {"python:group:CI", HELPERS})
        with TemporaryDirectory() as folder:
            repo = GitRepository(folder)
            for path in (first, second):
                repo.write(path, "")
            revision = repo.commit()
            compare = Comparison(
                SimpleNamespace(
                    inventory=Inventory(Path(folder)),
                    roles={"head": revision},
                    revisions=(revision,),
                    additions=Declarations({}),
                )
            )
            tools = {
                "chains": {first: {}, second: {}},
                "region_checks": {},
                "direct_checks": {},
            }
            native = {p: {"kind": "independent", "chains": {}} for p in (first, second)}
            for removed in required:
                result = compare.index.select(native, native=native)
                del result.reasons[first][removed]
                for path, entry in native.items():
                    compare._positive(path, entry, tools, result)
                self.assertEqual(result.violations, {f"{first} lost {removed}"})

    def test_aggregate_language_and_site_coverage_cannot_hide_a_missing_child(self):
        groups = {"Reports": {"python", "ruby"}}
        sites = {"example": {"npm:example:check", "npm:example:test:unit"}}
        positive = children({"group:Reports", "site:example"}, groups, sites)
        actual = expanded(
            [{"suite": "python:Tools/Tests"}, {"suite": "npm:example:check"}], groups
        )
        self.assertEqual(
            positive - actual, {"ruby:group:Reports", "npm:example:test:unit"}
        )

    def test_real_declared_site_dependency_only_propagates_production(self):
        with TemporaryDirectory() as folder:
            repo = GitRepository(folder)
            repo.write("package.json", '{"workspaces":["Web/One","Web/Two"]}')
            for site in ("One", "Two"):
                manifest = {"name": site.lower()}
                if site == "Two":
                    manifest["dependencies"] = {"one": "*"}
                repo.write(f"Web/{site}/package.json", json.dumps(manifest))
            source = "Web/One/src/index.js"
            unit = "Web/One/tests/widget.test.ts"
            policy = ".circleci/snapshot-shards.json"
            for path in (source, unit, policy):
                repo.write(path, "")
            revision = repo.commit()
            graph = AffectedModules(
                Inventory(Path(folder)), {"head": revision}, "head", Declarations({})
            )
            result = graph.select(["package.json", policy, source, unit])
            self.assertIn("full", result.widen)
            self.assertIn(SHARDS, result.reasons[policy])
            self.assertEqual(result.reasons[source].keys(), {"site:one", "site:two"})
            self.assertEqual(result.reasons[unit].keys(), {"site:one"})

    def test_only_the_execution_manifest_can_reach_swiftpm(self):
        from unittest.mock import patch

        from Tools.CI.Tests.Support.compare_affected import native, prepare_comparison

        with (
            TemporaryDirectory() as folder,
            patch.object(native, "prepare_selection") as prepare,
        ):
            repo = GitRepository(folder)
            manifest = repo.root / "Package.swift"
            manifest.write_text("// pinned")
            pinned = {"head_commit": repo.commit(), "includes_local_changes": False}
            local = {**pinned, "includes_local_changes": True}
            prepare_comparison(Inventory(repo.root), pinned)
            prepare.assert_called_once()
            prepare.reset_mock()

            manifest.write_text("// working copy")
            with self.assertRaisesRegex(ValueError, "Package.swift"):
                prepare_comparison(Inventory(repo.root), pinned)
            prepare.assert_not_called()
            prepare_comparison(Inventory(repo.root), local)
            prepare.assert_called_once()
            prepare.reset_mock()

            manifest.unlink()
            with self.assertRaisesRegex(ValueError, "Package.swift"):
                prepare_comparison(Inventory(repo.root), local)
            manifest.symlink_to("README.md")
            with self.assertRaisesRegex(ValueError, "Package.swift"):
                prepare_comparison(Inventory(repo.root), local)
            manifest.unlink()
            manifest.write_text("// pinned")
            repo.write("Package@swift-6.swift", "// alternate")
            with self.assertRaisesRegex(ValueError, "version-specific"):
                prepare_comparison(Inventory(repo.root), pinned)
            historical = {**pinned, "head_commit": repo.commit()}
            (repo.root / "Package@swift-6.swift").unlink()
            with self.assertRaisesRegex(ValueError, "version-specific"):
                prepare_comparison(Inventory(repo.root), historical)
            prepare.assert_not_called()
