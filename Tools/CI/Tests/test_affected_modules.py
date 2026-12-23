"""Independent reader controls. No selection result can prove a reader ran."""

from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest


class ReaderControls(unittest.TestCase):
    def test_same_read_with_and_without_a_loop_needs_the_actual_input(self):
        # Use a fictional group. A real repository path here could itself
        # become a dependency under the current selector.
        private = "Tools/Ledger/Tests/test_example.py"
        shared = "Tools/Tests/Support/example.py"
        for target in (private, shared):
            for body in (
                f"assert Path({target!r}).read_bytes()",
                f"for name in ({target!r},):\n    assert Path(name).read_bytes()",
            ):
                with self.subTest(body=body), TemporaryDirectory() as folder:
                    root = Path(folder)
                    source = root / target
                    source.parent.mkdir(parents=True)
                    source.write_text("# expected data\n")
                    reader = root / "Tools/Consumer/Tests/test_reader.py"
                    reader.parent.mkdir(parents=True)
                    reader.write_text("from pathlib import Path\n" + body + "\n")

                    def run():
                        return subprocess.run(
                            [sys.executable, "-I", "-B", str(reader)],
                            cwd=root,
                            capture_output=True,
                            text=True,
                        )

                    self.assertEqual(run().returncode, 0)
                    source.write_bytes(b"")
                    self.assertIn("AssertionError", run().stderr)
                    source.write_text("# expected data\n")
                    source.unlink()
                    self.assertIn("FileNotFoundError", run().stderr)
