"""Exercise the public model launcher without downloading or running TLC."""

from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import shutil
import subprocess
import tempfile
from textwrap import dedent
import unittest

from Tools.repository import repository_root
from Tools.TLA.Tests.Support.model_fixture import write_model
from Tools.TLA.tla_check import TLC_SHA256, TLC_VERSION


class TlaCheckCommandTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="TLA tools ü ")
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name).resolve() / "repository with spaces"
        self.outside = Path(temporary.name) / "outside cwd"
        self.bin = self.root / "fake bin"
        for directory in (
            self.bin,
            self.outside,
            self.root / "home",
            self.root / "tmp",
        ):
            directory.mkdir(parents=True)
        for file in (
            "tla-check",
            "Tools/TLA/tla_check.py",
            "Tools/TLA/model_inventory.py",
        ):
            target = self.root / file
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(repository_root(__file__) / file, target)
        self.spec = write_model(self.root, "Example")
        self.jar = self.root / f".build/tla/v{TLC_VERSION}/tla2tools.jar"
        self.calls = self.root / "manifests"
        self.calls.touch()
        self.tool(
            "curl",
            r"""
            while [[ $1 != --output ]]; do shift; done
            printf '%s\n' "$2" >> "$HOME/downloads"
            if [[ -n "$CONCURRENT" ]]; then
                # Neither download can publish until both callers have started.
                for ((i=0; i<100; i++)); do
                    [[ $(wc -l < "$HOME/downloads") -eq 2 ]] && break
                    sleep 0.05
                done
                [[ $i -lt 100 ]] || exit 42
            fi
            printf '%s' "$CONTENTS" > "$2"
            exit "$CURL_STATUS"
        """,
        )
        self.tool(
            "shasum",
            f"""
            if [[ $(cat "$3") == "complete jar" ]]; then
                echo {TLC_SHA256}
            else
                echo bad
            fi
        """,
        )
        self.tool(
            "python3",
            r"""
            if [[ "$1" == "-m" ]]; then exec /usr/bin/python3 "$@"; fi
            printf '%s\n' "$2" >> "$MANIFESTS"
            [[ "$2" != "$FAIL_MANIFEST" ]]
        """,
        )

    def tool(self, name, body):
        script = self.bin / name
        script.write_text("#!/bin/bash\nset -e\n" + dedent(body))
        script.chmod(0o755)

    def check(self, *arguments, **overrides):
        return subprocess.run(
            [self.root / "tla-check", *arguments],
            cwd=self.outside,
            env={
                "HOME": str(self.root / "home"),
                "LC_ALL": "C",
                "PATH": f"{self.bin}:/usr/bin:/bin",
                "TMPDIR": str(self.root / "tmp"),
                "MANIFESTS": str(self.calls),
                "CONTENTS": "complete jar",
                "CURL_STATUS": "0",
                **overrides,
            },
            capture_output=True,
            text=True,
            timeout=15,
        )

    def assert_no_partial_download(self):
        self.assertFalse(self.jar.exists())
        self.assertEqual(list(self.jar.parent.glob("*.download.*")), [])
        self.assertEqual(self.calls.read_text(), "")

    def test_failed_download_preserves_curl_status_and_removes_partial_file(self):
        result = self.check("Example", CURL_STATUS="23")
        self.assertEqual(result.returncode, 23)
        self.assertIn("Downloading TLC", result.stdout)
        self.assertEqual(result.stderr, "")
        self.assert_no_partial_download()

    def test_checksum_failures_never_publish_or_run_a_bad_jar(self):
        result = self.check("Example", CONTENTS="truncated")
        self.assertEqual(result.returncode, 1)
        self.assertIn("TLC download checksum did not match", result.stderr)
        self.assert_no_partial_download()

        self.jar.write_text("corrupt")
        result = self.check("Example")
        self.assertEqual(result.returncode, 1)
        self.assertIn("Cached TLC checksum did not match", result.stderr)
        self.assertEqual(self.jar.read_text(), "corrupt")
        self.assertEqual(self.calls.read_text(), "")

    def test_concurrent_first_downloads_publish_one_complete_jar(self):
        with ThreadPoolExecutor(max_workers=2) as workers:
            runs = [
                workers.submit(self.check, "Example", CONCURRENT="1") for _ in range(2)
            ]
            for run in runs:
                result = run.result()
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(self.jar.read_text(), "complete jar")
        self.assertEqual(list(self.jar.parent.glob("*.download.*")), [])
        self.assertEqual(len(self.calls.read_text().splitlines()), 2)

    def test_default_runs_every_model_and_preserves_an_early_failure(self):
        second = write_model(self.root, "Second")
        manifests = [str(folder / "manifest.json") for folder in (self.spec, second)]
        for failure in ("", manifests[0]):
            with self.subTest(failure=failure):
                self.calls.write_text("")
                result = self.check(FAIL_MANIFEST=failure)
                self.assertEqual(result.returncode == 0, not failure, result.stderr)
                self.assertEqual(self.calls.read_text().splitlines(), manifests)
        self.assertEqual(
            len((self.root / "home/downloads").read_text().splitlines()), 1
        )

    def test_invalid_model_stops_before_download_or_execution(self):
        result = self.check("--list")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout, "Example\n")
        (self.spec / "Other.tla").symlink_to("Example.tla")
        for arguments in ((), ("Example",), ("--list",)):
            with self.subTest(arguments=arguments):
                result = self.check(*arguments)
                self.assertNotEqual(result.returncode, 0)
                self.assertEqual(result.stdout, "")
                self.assertIn("Unsafe model input", result.stderr)
        self.assertFalse((self.root / "home/downloads").exists())
        self.assert_no_partial_download()
