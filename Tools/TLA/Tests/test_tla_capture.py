import hashlib
import json
from pathlib import Path
import subprocess
import tempfile
import unittest

from Tools.TLA import tla_capture, tla_check, tla_trace


class ProtocolCaptureTests(unittest.TestCase):
    def test_pinned_checkout_owns_every_input_even_with_local_changes(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            subprocess.run(["git", "init", "-q", str(root)], check=True)
            model = root / "Models" / "Traffic"
            model.mkdir(parents=True)
            values = {
                "manifest.json": b"{}",
                "Model.tla": b"original",
                "Case.cfg": b"bounds",
                "Dependency.tla": b"dependency",
                "README.md": b"notes",
            }
            for name, data in values.items():
                (model / name).write_bytes(data)
            subprocess.run(["git", "-C", str(root), "add", "Models"], check=True)
            subprocess.run(
                [
                    "git",
                    "-C",
                    str(root),
                    "-c",
                    "user.name=Test",
                    "-c",
                    "user.email=test@example.invalid",
                    "-c",
                    "core.hooksPath=/dev/null",
                    "commit",
                    "-qm",
                    "inputs",
                ],
                check=True,
            )
            commit = (
                subprocess.check_output(["git", "-C", str(root), "rev-parse", "HEAD"])
                .decode()
                .strip()
            )
            (model / "Case.cfg").write_bytes(b"local edits")
            inputs = tla_capture.capture_inputs(
                root, commit, "Models/Traffic", root / "snapshot"
            )
            self.assertEqual(
                inputs,
                {
                    k: hashlib.sha256(v).hexdigest()
                    for k, v in values.items()
                    if k != "README.md"
                },
            )
            self.assertEqual((root / "snapshot" / "Case.cfg").read_bytes(), b"bounds")
            for name in ("../Traffic", "Models//Traffic", "/Models/Traffic"):
                with self.assertRaises(ValueError):
                    tla_capture.capture_inputs(root, commit, name, root / "invalid")

    def test_trace_stops_at_gap_and_preserves_loop_and_stuttering(self):
        initial = (
            "State 1: <Initial predicate>\n/\\ active = FALSE\n/\\ stored = FALSE\n\n"
        )
        transition = "State 2: <Begin line 3, col 1 to line 5, col 4 of module Example>\n/\\ active = TRUE\n\n"
        trace, reason = tla_trace.states(
            initial + transition + "State 3: Stuttering\n\nBack to state 2: Loop\n",
            "Example",
            [],
            [],
            False,
        )
        self.assertIsNone(reason)
        self.assertTrue(trace[2]["stuttering"])
        self.assertEqual(trace[2]["loopTo"], 2)
        self.assertEqual(trace[1]["values"], {"active": "TRUE", "stored": "FALSE"})
        self.assertEqual(trace[1]["changed"], ["active"])
        gap = transition.replace("State 2", "State 3")
        trace, reason = tla_trace.states(initial + gap, "Example", [], [], False)
        self.assertEqual(len(trace), 1)
        self.assertIn("contiguous", reason)
        self.assertIn("State 3", tla_capture.trace_excerpt(initial + gap, 2))

    def test_only_an_exact_single_authored_step_gets_a_source_line(self):
        source = ["fair process (Begin = 1) {", "BeginStep:", "}"]
        generated = ["Begin == flag = TRUE"]
        self.assertEqual(
            tla_trace._source_action(1, "Foo", "Foo", source, generated, False),
            ("BeginStep", 2),
        )
        self.assertEqual(
            tla_trace._source_action(1, "Foo", "Else", source, generated, False),
            (None, None),
        )
        self.assertEqual(
            tla_trace._source_action(
                1, "Foo", "Foo", source + ["AnotherStep:"], generated, False
            ),
            (None, None),
        )

    def test_pass_summary_and_unrelated_failure_never_create_a_successful_witness(self):
        case = tla_check.TlaCase("current", "C.cfg", "pass", None)
        passed = tla_capture.case_output(
            case, tla_check.CLEAN_CHECK_MESSAGE, 0, "Module", [], [], False
        )
        self.assertEqual(
            (passed["outcome"], passed["steps"], passed["matchedExpectation"]),
            ("boundedPass", [], True),
        )
        failed = tla_capture.case_output(
            case, "TLC crashed", 1, "Module", [], [], False, "Quiescent"
        )
        self.assertEqual(
            (failed["outcome"], failed["matchedExpectation"]), ("inconclusive", False)
        )
        wrong = tla_capture.case_output(
            case,
            "Error: Invariant Wrong is violated.",
            12,
            "Module",
            [],
            [],
            False,
            "Quiescent",
        )
        self.assertEqual(
            (wrong["outcome"], wrong["matchedExpectation"]), ("violation", False)
        )

    def test_keeps_result_when_detailed_trace_exceeds_the_import_budget(self):
        from unittest.mock import patch

        recorded = [{"number": i + 1, "value": "A" * 4096} for i in range(12)]
        case = {"outcome": "violation", "steps": recorded.copy(), "detail": None}
        with (
            tempfile.TemporaryDirectory() as td,
            patch.object(tla_capture, "MAX_RECEIPT", 10000),
        ):
            directory = Path(td)
            run = tla_capture.publish({"cases": [case]}, directory)
            saved = json.loads((directory / (run + ".json")).read_text())["cases"][0]
        self.assertEqual(saved["outcome"], "violation")
        self.assertGreater(len(saved["steps"]), 0)
        self.assertLess(len(saved["steps"]), len(recorded))
        self.assertEqual(saved["steps"], recorded[: len(saved["steps"])])
        self.assertIn("size limit", saved["detail"])

    def test_historical_raw_manifest_requires_unambiguous_source(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            (root / "manifest.json").write_text(
                json.dumps(
                    {
                        "cases": [{"name": "c", "expect": "pass", "config": "C.cfg"}],
                        "module": "X.tla",
                    }
                )
            )
            (root / "X.tla").write_text("(* --algorithm A ... *)")
            with self.assertRaises(ValueError):
                tla_capture.checked_manifest(root)
            (root / "X.tla").write_text("---- MODULE X ----")
            self.assertEqual(tla_capture.checked_manifest(root).source, "tla")
