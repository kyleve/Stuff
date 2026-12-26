"""Prove selection independently of any broad assignment or legacy selector."""

from contextlib import ExitStack
import json
import subprocess
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

from Tools.CI.Requirements.Sources import ci_affected
from Tools.CI.Requirements.Sources.ci_affected import AffectedModules, execution_package
from Tools.CI.Sources import ci_inventory, ci_suites, tool_consumers, web_selection
from Tools.CI.Sources.ci_controls import filter_tool_setup, TOOL_INSTALLS
from Tools.CI.Sources.ci_inventory import Inventory
from Tools.CI.Sources.ci_paths import HELPERS, SHARDS
from Tools.CI.Tests.Support.compare_affected import (
    children,
    expanded,
    local_changes,
    replay,
)
from Tools.Testing.Selection.Sources import test_selection
from Tools.Tests.Support.checkout import copy_inputs
from Tools.Tests.Support.git_repository import GitRepository
from Tools.Tests.Support.native_manifests import APP, manifests
from Tools.repository import git_changes


class ComparisonTests(unittest.TestCase):
    def setUp(self):
        folder = TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.repo = GitRepository(folder.name)
        self.root = self.repo.root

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
        for path in (first, second):
            self.repo.write(path, "")
        version = self.repo.commit()
        index = AffectedModules(Inventory(self.root), {"head": version}, "head")
        for removed in required:
            result = index.select([first, second], unsafe={first})
            self.assertTrue(result.widen["full"])
            self.assertFalse(required - result.suites(first))
            self.assertFalse(required - result.suites(second))
            for evidence in (result.reasons, result.policy):
                evidence.get(first, {}).pop(removed, None)
            self.assertEqual(required - result.suites(first), {removed})
            self.assertFalse(required - result.suites(second))

    def test_removing_a_real_copy_loses_its_reason_even_with_full_coverage(self):
        self.repo.write("install", "")
        self.repo.write("Tools/Where/Tests/test_copy.py", "")
        listing = "Tools/Where/Tests/test_copy.inputs.txt"
        self.repo.write(listing, "install")
        self.repo.write("Tools/PublicCommands/Tests/test_public.py", "")
        (self.root / "install").chmod(0o755)
        for path_present in (True, False):
            if not path_present:
                (self.root / listing).unlink()
            index = AffectedModules(
                Inventory(self.root), {"worktree": ":worktree"}, "worktree"
            )
            result = index.select(["install"])
            self.assertTrue(result.widen["full"])
            self.assertIn("group:PublicCommands", result.policy["install"])
            self.assertEqual("group:Where" in result.reasons["install"], path_present)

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
        self.repo.write("package.json", '{"workspaces":["Web/One","Web/Two"]}')
        for site in ("One", "Two"):
            manifest = {"name": site.lower()}
            if site == "Two":
                manifest["dependencies"] = {"one": "*"}
            self.repo.write(f"Web/{site}/package.json", json.dumps(manifest))
        source = "Web/One/src/index.js"
        unit = "Web/One/tests/widget.test.ts"
        policy = ".circleci/snapshot-shards.json"
        for path in (source, unit, policy):
            self.repo.write(path, "")
        revision = self.repo.commit()
        graph = AffectedModules(Inventory(self.root), {"head": revision}, "head")
        result = graph.select(["package.json", policy, source, unit])
        self.assertIn("full", result.widen)
        self.assertIn(SHARDS, result.reasons[policy])
        self.assertEqual(result.suites(source), {"site:one", "site:two"})
        self.assertEqual(result.suites(unit), {"site:one"})

    @patch.object(ci_affected.sys, "platform", "darwin")
    @patch.object(ci_affected, "read_package")
    def test_only_the_execution_manifest_can_reach_swiftpm(self, dump):
        manifest = self.root / "Package.swift"
        manifest.write_text("// pinned")
        pinned = self.repo.commit()

        def read(version):
            inventory = Inventory(self.root)
            execution_package(inventory, inventory.tree(version))

        read(pinned)
        dump.assert_called_once()
        dump.reset_mock()
        manifest.write_text("// working copy")
        with self.assertRaisesRegex(ValueError, "Package.swift"):
            read(pinned)
        dump.assert_not_called()
        read(":worktree")
        dump.assert_called_once()
        dump.reset_mock()
        manifest.unlink()
        with self.assertRaisesRegex(ValueError, "Package.swift"):
            read(":worktree")
        manifest.symlink_to("README.md")
        with self.assertRaisesRegex(ValueError, "Package.swift"):
            read(":worktree")
        manifest.unlink()
        manifest.write_text("// pinned")
        self.repo.write("Package@swift-6.swift", "// alternate")
        with self.assertRaisesRegex(ValueError, "version-specific"):
            read(pinned)
        historical = self.repo.commit()
        (self.root / "Package@swift-6.swift").unlink()
        with self.assertRaisesRegex(ValueError, "version-specific"):
            read(historical)
        dump.assert_not_called()

    def test_independent_replay_never_calls_live_readers_or_assignments(self):
        case = "Tools/Reports/Tests/test_case.py"
        self.repo.write(case, "")
        self.repo.write("Tools/CI/Tests/test_case.py", "")
        copy_inputs(__file__, self.root)
        self.repo.write("package.json", '{"workspaces":["Web/One"]}')
        self.repo.write(
            "Web/One/package.json",
            '{"name":"one","scripts":{"check":"true","test:unit":"true"}}',
        )
        source = "Web/One/src/item.ts"
        self.repo.write(source, "export const answer = 42")
        self.repo.write("Apps/Project.swift", APP)
        package, project = manifests()
        self.repo.write("Tests/Project.swift", project)
        self.repo.write("Package.swift", "// pinned")
        self.repo.write(
            ".github/installer-apps.json",
            '[{"id":"where","name":"Where","bundleIdentifier":"com.stuff.where"}]',
        )
        revision = self.repo.commit()
        _, info, error = git_changes(self.root, revision, revision)
        self.assertFalse(error)
        cases = [{case: True}, {source: True}]
        targets = {
            tool_consumers: (
                "_parse",
                "_graph",
                "_Consumers",
                "tool_comparison",
                "tool_setup",
            ),
            web_selection: (
                "workspaces",
                "_consumers",
                "_projects",
                "_required",
                "web_comparison",
            ),
            test_selection: ("prepare_selection", "evaluate", "repository_selection"),
            test_selection.Graph: ("select",),
            ci_suites: ("assignments", "project_consumers"),
        }
        with (
            patch.object(ci_affected.sys, "platform", "darwin"),
            patch.object(ci_affected, "read_package", return_value=package) as dump,
        ):
            with ExitStack() as stack:
                traps = [
                    stack.enter_context(
                        patch.object(
                            module, name, side_effect=ValueError("live reader")
                        )
                    )
                    for module, names in targets.items()
                    for name in names
                ]
                candidate = replay(
                    Inventory(self.root), info, cases, candidate_only=True
                )
                for trap in traps:
                    trap.assert_not_called()
            dump.assert_called_once()
            dump.reset_mock()
            compared = replay(Inventory(self.root), info, cases)
            dump.assert_called_once()
            # A broken local checkout may block the live selector after the
            # complete pinned answer has already been collected.
            self.repo.write("Tests/Project.swift", "// no test targets")
            broken = replay(Inventory(self.root), info, cases)
            self.assertEqual(broken["counts"]["active_errors"], len(cases))
            self.assertEqual(broken["execution"], candidate["execution"])
            for got, expected in zip(broken["comparisons"], candidate["comparisons"]):
                self.assertEqual(got["proposed"], expected["proposed"])
                self.assertIn("Live comparison unavailable", got["active"]["errors"][0])
        self.assertEqual(candidate["execution"], compared["execution"])
        for left, right in zip(candidate["comparisons"], compared["comparisons"]):
            self.assertEqual(left["proposed"], right["proposed"])
            self.assertFalse(
                left["proposed"]["widen"] or left["proposed"]["violations"]
            )
            self.assertNotIn("active", left)
            self.assertIn("positive", right["active"], right["active"])

    def test_setup_reuses_execution_graph_even_when_earlier_versions_have_other_readers(
        self,
    ):
        case = "Tools/Reports/Tests/test_case.py"
        self.repo.write("Tools/Web/Astro/Sources/astro_site.py", "")
        self.repo.write(
            "Tools/Other/Tests/test_case.py",
            "import Tools.Web.Astro.Sources.astro_site",
        )
        self.repo.write("Gemfile", "")
        self.repo.write(case, "import Tools.Web.Astro.Sources.astro_site")
        inputs = case.removesuffix(".py") + ".inputs.txt"
        self.repo.write(inputs, "Gemfile")
        base = self.repo.commit()
        self.repo.write(case, "")
        self.repo.git("mv", inputs, inputs.replace("Reports", "Other"))
        head = self.repo.commit()
        roles = {"head": head, "target": head, "ancestor": base}
        inventory = Inventory(self.root)
        with (
            patch.object(
                ci_inventory, "read_sources", wraps=ci_inventory.read_sources
            ) as sources,
            patch.object(ci_affected, "Targets", wraps=ci_affected.Targets) as build,
        ):
            index = AffectedModules(inventory, roles, "head")
            result = index.select(["Gemfile"])
            setup = index.execution_inputs()["setup"]
            self.assertEqual(sources.call_count, 2)
            self.assertEqual(build.call_count, 2)
        self.assertIn("group:Reports", result.reasons["Gemfile"])
        rows = [dict(provider="github_actions", **s) for s in TOOL_INSTALLS.values()]
        for group, expected in (("Reports", []), ("Other", rows)):
            enabled = {key: group in groups for key, groups in setup.items()}
            self.assertEqual(filter_tool_setup(rows, enabled), expected)

    def test_missing_or_ambiguous_astro_launcher_cannot_omit_setup(self):
        self.repo.write("Tools/Reports/Tests/test_case.py", "")
        self.repo.write("Tools/Web/Tests/test_case.py", "")
        self.repo.write("Tools/Web/Tests/test_case.inputs.txt", "package.json")
        self.repo.write("package.json", '{"workspaces":["Web/Example"]}')
        self.repo.write(
            "Web/Example/package.json",
            '{"name":"example","scripts":{"check":"true","test:unit":"true"}}',
        )
        for launcher in (
            None,
            "Tools/Web/Astro/Sources/astro_site.py",
            "Tools/Web/Sources/astro_site.py",
        ):
            if launcher:
                self.repo.write(launcher, "")
            index = AffectedModules(
                Inventory(self.root), {"worktree": ":worktree"}, "worktree"
            )
            groups = index.execution_inputs()["setup"]["npm"]
            self.assertEqual(
                groups,
                ["Web"] if launcher and "/Astro/" in launcher else ["Reports", "Web"],
            )

    def test_conflict_retains_all_comparable_trees(self):
        path = "Tools/Reports/Tests/test_case.py"
        self.repo.write(path, "value = 1")
        base = self.repo.commit()
        self.repo.write(path, "value = 2")
        head = self.repo.commit()
        self.repo.git("switch", "--detach", base)
        self.repo.write(path, "value = 3")
        target = self.repo.commit()
        changes, info, error = git_changes(self.root, target, head)
        self.assertFalse(error)
        report = replay(Inventory(self.root), info, [changes], candidate_only=True)
        result = report["comparisons"][0]["proposed"]
        self.assertIn("merge", " ".join(result["widen"]["full"]))
        self.assertEqual(
            result["reasons"][path]["group:Reports"][0]["roles"],
            ["ancestor", "head", "target"],
        )

    def test_unmerged_index_keeps_committed_staged_and_untracked_edits(self):
        self.repo.write("README.md", "other")
        target = self.repo.commit()
        self.repo.git("switch", "--detach", self.repo.base)
        self.repo.write("README.md", "ours")
        committed = "Tools/Ledger/Tests/test_value.py"
        self.repo.write(committed, "")
        self.repo.commit()
        with self.assertRaises(subprocess.CalledProcessError):
            self.repo.git("merge", "--no-edit", target)
        staged = "Tools/Reports/Tests/test_case.py"
        source = "Tools/Ledger/Sources/price.py"
        config = "Tools/Ledger/Sources/.ciconfig"
        self.repo.write(source, "amount = 2")
        self.repo.write(staged, "from Tools.Ledger.Sources import price")
        self.repo.write(config, "invalid")
        self.repo.git("add", staged, source, config)
        self.repo.write(staged, "")
        self.repo.write(config, '{"version": 2, "alsoSuites": ["group:Ledger"]}')
        local = "Tools/Export/Tests/test_example.py"
        self.repo.write(local, "")
        inventory = Inventory(self.root)
        changes, info, reason = local_changes(inventory, self.repo.base)
        self.assertEqual(
            set(changes), {"README.md", committed, staged, local, source, config}
        )
        output = replay(
            inventory, info, [changes], candidate_only=True, fallback=reason
        )
        result = output["comparisons"][0]["proposed"]
        self.assertIn("Unmerged index", " ".join(result["widen"]["full"]))
        self.assertEqual(
            result["reasons"][source]["group:Reports"][0]["roles"], ["index"]
        )
        self.assertTrue(
            any(config in msg and "index" in msg for msg in result["violations"]),
            result,
        )
        with self.assertRaisesRegex(ValueError, "Unmerged index"):
            inventory.tree(":index")
        for path, group in (
            (committed, "Ledger"),
            (staged, "Reports"),
            (local, "Export"),
        ):
            self.assertIn("group:" + group, result["reasons"][path])

    def test_unresolved_input_is_not_a_proven_deletion(self):
        path = "Tools/Ledger/Sources/price.py"
        self.repo.write(path, "value = 0")
        self.repo.write("Tools/Reports/Tests/test_value.py", "")
        self.repo.write("Tools/Reports/Tests/test_value.inputs.txt", path)
        base = self.repo.commit()
        self.repo.write(path, "value = 1")
        target = self.repo.commit()
        self.repo.git("switch", "--detach", base)
        self.repo.write(path, "value = 2")
        self.repo.commit()
        with self.assertRaises(subprocess.CalledProcessError):
            self.repo.git("merge", "--no-edit", target)
        self.repo.write(path, "value = 3")
        inventory = Inventory(self.root)
        changes, info, reason = local_changes(inventory, base)
        output = replay(
            inventory, info, [changes], candidate_only=True, fallback=reason
        )
        result = output["comparisons"][0]["proposed"]
        self.assertIn("Unmerged index", " ".join(result["widen"]["full"]))
        self.assertIn("group:Reports", result["reasons"][path])
        self.assertEqual(result["violations"], [])

    def test_a_readable_target_still_contributes_without_a_common_ancestor(self):
        reader = "Tools/Reports/Tests/test_case.py"
        source = "Tools/Ledger/Sources/price.py"
        self.repo.write(reader, "from Tools.Ledger.Sources import price")
        self.repo.write(source, "value = 1")
        self.repo.commit()
        # The target tree exists, but no history connects its root to HEAD.
        target = self.repo.git("commit-tree", "HEAD^{tree}", "-m", "detached")
        self.repo.write(reader, "")
        self.repo.write(source, "value = 2")
        self.repo.commit()
        self.repo.write(source, "value = 3")
        inventory = Inventory(self.root)
        changes, info, reason = local_changes(inventory, target)
        output = replay(
            inventory, info, [changes], candidate_only=True, fallback=reason
        )
        result = output["comparisons"][0]["proposed"]
        self.assertTrue(result["widen"]["full"])
        self.assertEqual(
            result["reasons"][source]["group:Reports"][0]["roles"], ["target"]
        )

    def test_missing_base_retains_local_readers_and_ignored_mode_changes(self):
        reader = "Tools/Reports/Tests/test_case.py"
        self.repo.write(reader, "")
        self.repo.commit()
        self.repo.git("config", "core.filemode", "false")
        (self.root / reader).chmod(0o755)
        self.repo.write("README.md", "Documentation")
        inventory = Inventory(self.root)
        changes, info, reason = local_changes(inventory, "missing-branch")
        self.assertFalse(changes[reader])
        self.assertIn("README.md", changes)
        output = replay(
            inventory, info, [changes], candidate_only=True, fallback=reason
        )
        result = output["comparisons"][0]["proposed"]
        self.assertIn("group:Reports", result["reasons"][reader])
        self.assertIn("worktree", " ".join(result["widen"]["full"]))
        self.assertIn("Git comparison unavailable", " ".join(result["widen"]["full"]))

    def test_native_globs_use_only_the_captured_tree_and_reject_test_overlap(self):
        self.repo.write("Apps/Project.swift", APP)
        _, project = manifests()
        self.repo.write("Tests/Project.swift", project)
        base = self.repo.commit()
        path = "Shared/Core/Tests/New.swift"
        self.repo.write(path, "// new test")
        self.repo.write(
            "Tuist/ProjectDescriptionHelpers/TestSuites.swift",
            'fatalError("must not run")',
        )
        pinned = AffectedModules(Inventory(self.root), {"head": base}, "head")
        local = AffectedModules(
            Inventory(self.root), {"head": base, "worktree": ":worktree"}, "worktree"
        )
        self.assertNotIn("CoreTests", pinned.select([path]).suites(path))
        self.assertIn("CoreTests", local.select([path]).suites(path))
        self.repo.write(
            "Tests/Project.swift",
            project.replace(
                "Shared/Core/Tests/**/*.swift", "Tools/Reports/Tests/**/*.swift"
            ),
        )
        edited = AffectedModules(
            Inventory(self.root), {"worktree": ":worktree"}, "worktree"
        )
        self.assertIn("overlaps", " ".join(edited.violations))
