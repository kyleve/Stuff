"""Where forwards archive requests to the shared signing command."""

from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

from Tools.repository import repository_root


class WhereArchiveTests(unittest.TestCase):
    def test_archive_help_needs_the_pinned_interpreter_only(self):
        with tempfile.TemporaryDirectory(prefix="archive ü ") as directory:
            tools = Path(directory)
            caller = tools / "outside"
            caller.mkdir()
            mise = tools / "mise"
            mise.write_text(
                '#!/bin/bash\n[[ -n "$PIN" ]] || exit 1\ncase "$1" in\nconfig) echo fixture;;\nwhich) echo "$PIN";;\n*) exit 1;;\nesac\n'
            )
            mise.chmod(0o755)
            wrapper = repository_root(__file__) / "Apple/Apps/Where/archive"
            for pin in ("", sys.executable):
                with self.subTest(pin=pin):
                    result = subprocess.run(
                        [wrapper, "--help"],
                        cwd=caller,
                        env={
                            "HOME": directory,
                            "PATH": f"{directory}:/usr/bin:/bin",
                            "PIN": pin,
                        },
                        capture_output=True,
                        text=True,
                    )
                    if pin:
                        self.assertEqual(result.returncode, 0, result.stderr)
                        self.assertIn("--output", result.stdout)
                        self.assertEqual(result.stderr, "")
                    else:
                        self.assertEqual(result.returncode, 1)
                        self.assertEqual(result.stdout, "")
                        self.assertIn("mise install python", result.stderr)
                    self.assertEqual(list(caller.iterdir()), [])

    def test_selects_where_and_forwards_arguments_and_status(self):
        with tempfile.TemporaryDirectory(prefix="archive ü ") as directory:
            caller = Path(directory)
            root = caller / "controller"
            wrapper = Path("Apple/Apps/Where/archive")
            (root / wrapper.parent).mkdir(parents=True)
            shutil.copy2(repository_root(__file__) / wrapper, root / wrapper)
            signing = root / "signing"
            signing.write_text('#!/bin/bash\nprintf "%s\\n" "$PWD" "$@"\nexit 47\n')
            signing.chmod(0o755)
            args = ["--source", "selected source", "--output", "new output"]
            result = subprocess.run(
                [root / wrapper, *args],
                cwd=caller,
                env={"PATH": "/usr/bin:/bin"},
                capture_output=True,
                text=True,
            )
            self.assertEqual(result.returncode, 47, result.stderr)
            self.assertEqual(
                result.stdout.splitlines(),
                [str(caller.resolve()), "archive", "--app", "where", *args],
            )
            self.assertEqual(result.stderr, "")
