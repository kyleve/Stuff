"""Exercise the architecture command without compiling or scanning this checkout."""

from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

from Tools import lint
from Tools.repository import repository_root


class ArchitectureCommandTests(unittest.TestCase):
    def test_upper_pr_source_checks_are_part_of_local_lint(self):
        required = {
            ("./sync-agents", "--check"),
            ("mise", "exec", "--", "ruby", "Tools/InstallerKit/Fastlane/imports.rb"),
            ("./shellcheck",),
            ("./swiftformat", "--lint"),
            ("mise", "exec", "--", "./sf-symbols", "--lint"),
            ("./xcstrings", "--lint"),
            ("./attribution", "--check"),
        }
        self.assertLessEqual(required, set(lint.MAC_LINT))
        ownership = (sys.executable, "-B", "-m", "Tools.Architecture.ownership")
        self.assertEqual(lint.MAC_LINT.count(ownership), 1)
        self.assertEqual(lint.CHECKS.count(ownership), 1)
        self.assertLessEqual(set(lint.MAC_LINT), set(lint.CHECKS))
        self.assertFalse(set(lint.MAC_LINT) & set(lint.ARCHITECTURE))

    def test_lint_checks_bumper_examples_before_scanning_and_propagates_failure(self):
        with tempfile.TemporaryDirectory() as directory:
            tools = Path(directory)
            swift = tools / "swift"
            swift.write_text(
                '#!/bin/sh\necho "$*" >> "$TRACE"\nif [ "$3" = lint ]; then exit 29; fi\n'
            )
            swift.chmod(0o755)
            trace = tools / "steps"
            result = subprocess.run(
                [repository_root(__file__) / "lint", "architecture"],
                cwd=tools,
                env={"PATH": f"{tools}:/bin:/usr/bin", "TRACE": str(trace)},
                text=True,
                capture_output=True,
            )
            self.assertEqual(result.returncode, 29, result.stdout + result.stderr)
            self.assertEqual(
                trace.read_text().splitlines(),
                [
                    "run bumper config .",
                    "run bumper test .",
                    "run bumper lint . --timings",
                ],
            )
