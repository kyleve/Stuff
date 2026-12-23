"""Check the predicted controls against the validation workflows."""

import json
from pathlib import Path
import subprocess
import tempfile
import unittest

from Tools.CI.Sources.ci_changes import Decision, full
from Tools.CI.Sources.ci_controls import RUNTIME, controls, select_tool_setup
from Tools.CI.Sources.ci_suites import assignments
from Tools.repository import repository_root


ROOT = repository_root(__file__)
JOBS = json.loads((ROOT / "Tools/CI/ci-validation-jobs.json").read_text())
CIRCLE = JOBS["circleci"]


class ControlTests(unittest.TestCase):
    def test_skip_needs_a_complete_graph_and_unrelated_changes(self):
        from Tools.CI.Sources.ci_actions_ownership import allow_review_skip
        from Tools.CI.Sources.ci_paths import MR_REVIEW_RUNNER

        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            runner = root / MR_REVIEW_RUNNER
            runner.parent.mkdir(parents=True)
            runner.touch()
            output = root / "outputs"
            path = "Apple/Apps/Fourth/App/Sources/View.swift"
            entry = dict(
                kind="owned", products={"Fourth": []}, chains={"ReaderTests": []}
            )
            info = dict(
                paths={path: entry}, products=["MrReview", "Fourth"], warnings=[]
            )
            report = dict(
                mode="affected",
                selected=["ReaderTests"],
                host_tests=[],
                changed_paths=[path],
                explanation=info,
            )
            for selection, change in [
                ("native", {}),
                ("native", dict(mode="full")),
                ("native", dict(host_tests=["MrReviewHostTests"])),
                ("native", dict(changed_paths=[path, "Unknown"])),
                ("native", dict(explanation=dict(info, products=[]))),
                (
                    "native",
                    dict(
                        explanation=dict(
                            info, paths={path: dict(entry, products={"MrReview": []})}
                        )
                    ),
                ),
                ("full", {}),
                ("nightly", {}),
                ("review", {}),
            ]:
                output.write_text("")
                changes = dict(
                    result="success",
                    outputs=dict(selection=selection, verified="success"),
                )
                env = dict(CI_SELECTION=json.dumps(changes), GITHUB_OUTPUT=str(output))
                allow_review_skip(root, env, dict(report, **change))
                expected = (
                    "review_unaffected=true\n"
                    if selection == "native" and not change
                    else ""
                )
                self.assertEqual(output.read_text(), expected)

    def test_dependency_setup_matches_consumers_and_preserves_lint(self):
        rows = controls(ROOT, JOBS, Decision("tools", ""))
        for groups, npm, bundler in (
            ("Reports", False, False),
            ("Reports Flyover", True, False),
            ("InstallerKit", True, True),
            ("Unknown", True, True),
            ("all", True, True),
        ):
            with self.subTest(groups=groups):
                selected = select_tool_setup(ROOT, rows, groups)
                steps = {row["step"] for row in selected}
                self.assertEqual("Install site dependencies" in steps, npm)
                self.assertEqual("Install locked Ruby dependencies" in steps, bundler)
                self.assertIn("Install web lint dependencies", steps)
        with tempfile.TemporaryDirectory() as empty:
            self.assertEqual(select_tool_setup(Path(empty), rows, "Reports"), rows)

    def test_preview_refuses_an_unusable_toolchain_pin(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            pin = root / ".xcode-version"
            pin.write_text("invalid")
            with self.assertRaisesRegex(ValueError, "Xcode pin"):
                controls(root, JOBS, full("manual"))
            pin.unlink()
            pin.symlink_to(ROOT / ".xcode-version")
            with self.assertRaisesRegex(ValueError, "Xcode pin"):
                controls(root, JOBS, full("manual"))

    def test_documentation_preview_keeps_both_linux_jobs_and_explicit_skip(self):
        report = dict(
            mode="empty",
            tla_specs=[],
            selected=[],
            host_tests=[],
            unit_bundles=[],
            snapshot_bundles=[],
        )
        trace = {"README.md": dict(kind="documentation", chains={}, checks=[])}
        result = assignments(
            ROOT, report, trace, set(), audit=False, graph=None, review_available=False
        )
        self.assertEqual(result["effective"], [])
        rows = result["controls"]
        self.assertEqual({row["environment"] for row in rows}, {"Linux"})
        self.assertEqual(
            {row["job"] for row in rows},
            {
                JOBS["github_actions"]["classifier"],
                "select-workflows",
                "Web Checks & Tests",
                CIRCLE["skipped_job"],
            },
        )
        self.assertIn(
            "mise exec ruby -- ./check-agents", [row["command"] for row in rows]
        )
        self.assertEqual(rows[-1]["role"], "skip")
        self.assertEqual(
            rows[-1]["command"], "python3 -m Tools.CI.Sources.ci_circleci_policy skip"
        )

    def test_native_and_focused_routes_cover_every_swift_input_check(self):
        config = json.loads(
            subprocess.check_output(
                [
                    "ruby",
                    "-ryaml",
                    "-rjson",
                    "-e",
                    "puts JSON.generate(YAML.load_file(ARGV.first))",
                    ROOT / ".circleci/continue.yml",
                ]
            )
        )
        command = config["commands"]["check_swift_inputs"]["steps"][0]["run"]
        runtime = config["commands"]["validate_simulator_environment"]["steps"][0][
            "run"
        ]
        self.assertIn(f"CI_VALIDATED_RUNTIME={RUNTIME}", runtime["command"])
        for route, builder in (
            ("native", CIRCLE["jobs"][0]),
            ("review", CIRCLE["mr_review_job"]),
        ):
            with self.subTest(route=route):
                rows = controls(ROOT, JOBS, Decision(route, ""))
                checks = [row for row in rows if row["step"] == command["name"]]
                self.assertEqual(
                    [row["command"] for row in checks], command["command"].splitlines()
                )
                for row in checks:
                    self.assertEqual(row["provider"], "circleci")
                    self.assertEqual(row["job"], builder)
                    self.assertEqual(
                        row["xcode"], (ROOT / ".xcode-version").read_text().strip()
                    )
                    self.assertEqual(row["runtime"], RUNTIME)
                self.assertFalse(any(row["role"] == "publication" for row in rows))
                if route == "review":
                    self.assertIn(
                        "python3 -m Tools.CI.Sources.ci_circleci_policy mr_review",
                        [row["command"] for row in rows],
                    )
                    self.assertFalse({row["job"] for row in rows} & set(CIRCLE["jobs"]))
                    self.assertIn(
                        "python3 .circleci/mr_review_tests.py verify",
                        [row["command"] for row in rows],
                    )

    def test_snapshot_inputs_enumeration_and_verifier_have_distinct_owners(self):
        rows = controls(ROOT, JOBS, full("manual"))
        builder, units, snapshots, verifier = CIRCLE["jobs"]
        (fixture,) = (row for row in rows if row["role"] == "fixture")
        self.assertEqual(fixture["job"], builder)
        self.assertEqual(fixture["consumer"], "ToolsSnapshotTests")
        self.assertIn("snapshot scheme", fixture["when"])
        (inventory,) = (row for row in rows if row["role"] == "enumeration")
        self.assertEqual(inventory["job"], units)
        self.assertIn("pinned PR", inventory["when"])
        commands = {row["command"]: row for row in rows}
        self.assertEqual(
            commands["python3 .circleci/selection.py preflight"]["job"], builder
        )
        self.assertEqual(
            commands["./snapshot-shards verify-execution"]["job"], snapshots
        )
        gate = commands["python3 .circleci/verify_coverage.py"]
        self.assertEqual((gate["job"], gate["environment"]), (verifier, "Linux"))

    def test_inventory_distinguishes_nightly_controller_and_publication_triggers(self):
        rows = controls(ROOT, JOBS, full("inventory", nightly=True))
        (controller,) = (row for row in rows if row["role"] == "orchestration")
        self.assertEqual(controller["provider"], "github_actions")
        self.assertEqual(controller["environment"], "Linux")
        self.assertEqual(
            controller["step"], JOBS["github_actions"]["nightly_native_step"]
        )
        publishing = [row for row in rows if row["role"] == "publication"]
        self.assertEqual(len(publishing), 2)
        for row in publishing:
            self.assertEqual(row["provider"], "circleci")
            self.assertIn("separate", row["when"])
        self.assertNotIn(
            "runtime",
            next(row for row in publishing if row["command"] == "./signing archive"),
        )
