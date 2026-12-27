"""Exercise the public Where upgrade against controlled test processes and Xcode results."""

import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
from zipfile import ZipFile

from Apple.Apps.Where.Tools.Tests.backup_examples import actions, MODELS, PROFILE
from Tools.repository import repository_root


TEST = "WhereCoreTests/BackupServiceTests/upgradedBackupDecodesAndLoadsAssets()"


def results(name=TEST, result="Passed"):
    bundle, suite, case = name.split("/")
    test = {
        "nodeType": "Test Case",
        "name": case,
        "nodeIdentifier": suite + "/" + case,
        "result": result,
    }
    group = {"nodeType": "Test Suite", "name": suite, "children": [test]}
    return {
        "testNodes": [
            {"nodeType": "Unit test bundle", "name": bundle, "children": [group]}
        ]
    }


class UpgradeTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="Where ü ")
        self.addCleanup(temp.cleanup)
        self.caller = Path(temp.name).resolve()
        self.root = self.caller / "a checkout"
        self.root.mkdir()
        (self.root / ".git").touch()
        repo = repository_root(__file__)
        where = Path("Apple/Apps/Where")
        self.command = self.root / where / "upgrade-backup"
        for item in (
            where / "upgrade-backup",
            where / "Tools/upgrade_backup.py",
            where / "Tools/backup_decoder.py",
            "Tools/repository.py",
            "Tools/process_group.py",
            "Tools/file_access.py",
            "Tools/identifiers.py",
            "Tools/json_objects.py",
            "Tools/Apple/xcode.py",
            "Tools/Testing/test_targets.py",
            "Tools/Testing/xcode_results.py",
        ):
            (self.root / item).parent.mkdir(exist_ok=True, parents=True)
            shutil.copy2(repo / item, self.root / item)
        shutil.copytree(
            repo / where / "Tools/backup", self.root / where / "Tools/backup"
        )
        regions = self.root / where / "RegionKit/Sources/Resources/regions.json"
        regions.parent.mkdir(parents=True)
        regions.write_text('[{"id":"ca-ON","isLoggable":true}]')

        self.bin = self.caller / "bin"
        self.bin.mkdir()
        (self.bin / "python3").symlink_to(sys.executable)
        (self.bin / "dirname").symlink_to(shutil.which("dirname"))
        (self.bin / "Apple.py").write_text("raise AssertionError('wrong checkout')")
        reader = self.bin / "xcrun"
        reader.write_text('#!/bin/sh\necho PRIVATE_RECORD >&2\n/bin/cat "$6/results"\n')
        reader.chmod(0o755)
        runner = self.root / "test"
        runner.write_text(
            """#!/bin/sh
set -eu
test "$#" -eq 2 && test "$1" = --only && test "$2" = '%s' || exit 90
test -z "${PYTHONHOME-}${PYTHONPATH-}" || exit 91
test "$TEST_CONFIRM_SHUTDOWN" = 1 || exit 92
config="$TEST_RUNNER_WHERE_BACKUP_VERIFICATION_CONFIG"
stopped="$TEST_WORKDIR/.test-writers-stopped"
test "$config" = "$TEST_WORKDIR/configuration.json" || exit 92
printf '%%s' "$config" > observed
/bin/cp "$config" saved.json
/bin/cp "$TEST_WORKDIR/backup.zip" copy.zip
echo PRIVATE_RECORD >&2
echo PRIVATE_RECORD
case "$MODE" in
    interrupt) exec python3 -B -E -S -c '
from Tools import process_group
import os,sys
from pathlib import Path
try:
    process_group.run([sys.executable,"-B","-E","-S","writer.py",str(os.getppid())])
except process_group.Interrupted:
    (Path(os.environ["TEST_WORKDIR"])/".test-writers-stopped").touch()
    raise
' ;;
    absent) /usr/bin/touch "$stopped"; exit 0 ;;
    killed) kill -KILL $$ ;;
    unsafe) exit 143 ;;
    invalid-marker) /bin/ln -s "$config" "$stopped"; exit 65 ;;
    changed) python3 -B -E -S -c '
import os
from pathlib import Path
p=Path(os.environ["OUTPUT"])
stat=p.stat()
with p.open("r+b") as file:
    file.write(b"!")
os.utime(p,ns=(stat.st_atime_ns,stat.st_mtime_ns))
' ;;
    swap) /bin/mv "$OUTPUT" other; echo different > "$OUTPUT"; /bin/mv other "$OUTPUT" ;;
esac
bundle="$TEST_WORKDIR/test.xcresult"
/bin/mkdir "$bundle"
/bin/cp results "$bundle/results"
if test "$MODE" != unconfirmed; then /usr/bin/touch "$stopped"; fi
# Leave a workspace that rmtree must refuse. Both names are in our private TMPDIR.
case "$MODE" in
    cleanup|both)
        /bin/mv "$TEST_WORKDIR" "$TEST_WORKDIR.saved"
        /bin/ln -s "$TEST_WORKDIR.saved" "$TEST_WORKDIR" ;;
esac
case "$MODE" in nonzero|both) exit 65 ;; esac
"""
            % TEST
        )
        runner.chmod(0o755)
        # The test runner supervises another group, just like ./test with
        # xcodebuild. Its writer stays alive until the runner escalates.
        (self.root / "writer.py").write_text("""import os,signal,sys,time
from pathlib import Path
signal.signal(signal.SIGTERM,signal.SIG_IGN)
Path("pid").write_text(str(os.getpid()))
os.kill(int(sys.argv[1]),signal.SIGTERM)
time.sleep(10)
""")
        self.stale = self.caller / "old/test.xcresult"
        self.stale.mkdir(parents=True)
        (self.stale / "results").write_text(json.dumps(results()))
        (self.caller / "phone.json").write_text(json.dumps(PROFILE))
        (self.caller / "models.json").write_text(json.dumps(MODELS))
        with ZipFile(self.caller / "source.zip", "w") as source:
            source.writestr("manifest.json", json.dumps(actions()))

    def upgrade(self, mode, document=None):
        output = self.caller / (
            "source-upgraded.zip" if mode == "pass" else mode + ".zip"
        )
        (self.root / "results").write_text(
            json.dumps(results() if document is None else document)
        )
        args = [self.command, "source.zip"]
        if mode != "pass":
            args.append(output.name)
        proc = subprocess.run(
            [*args, "--source-profile", "phone.json", "--device-models", "models.json"],
            cwd=self.caller,
            capture_output=True,
            text=True,
            timeout=15,
            env=dict(
                os.environ,
                PATH=str(self.bin),
                PYTHONHOME=str(self.bin),
                PYTHONPATH=str(self.bin),
                MODE=mode,
                OUTPUT=str(output),
                TMPDIR=str(self.caller),
                TEST_WORKDIR=str(self.stale.parent),
            ),
        )
        self.assertNotIn("PRIVATE_RECORD", proc.stdout + proc.stderr)
        self.assertTrue(output.exists(), proc.stderr)
        config = Path((self.root / "observed").read_text())
        if mode in (
            "unsafe",
            "killed",
            "cleanup",
            "both",
            "invalid-marker",
            "unconfirmed",
        ):
            self.assertTrue(config.is_file())
            self.assertIn(str(config.parent), proc.stderr)
        else:
            self.assertFalse(config.parent.exists())
        self.assertTrue((self.stale / "results").is_file())
        return proc, output

    def test_where_receives_the_new_zip_and_expected_counts(self):
        proc, output = self.upgrade("pass")
        self.assertEqual(proc.returncode, 0, proc.stderr)
        self.assertIn("Verified by Where: " + str(output), proc.stdout)
        self.assertEqual((self.root / "copy.zip").read_bytes(), output.read_bytes())
        self.assertEqual(
            json.loads((self.root / "saved.json").read_text()),
            {
                "backupPath": str(
                    Path((self.root / "observed").read_text()).with_name("backup.zip")
                ),
                "samplesCount": 2,
                "manualDaysCount": 1,
                "evidenceCount": 1,
                "dismissedIssuesCount": 1,
                "trackedRegionsCount": 1,
                "primaryRegionsCount": 1,
                "deviceProfilesCount": 1,
                "deviceRemovalsCount": 0,
                "plannedStayRecordsCount": 1,
                "homeRegionRecordsCount": 1,
                "sampleAttributionRevisionsCount": 0,
                "assetsCount": 0,
            },
        )

    def test_only_a_fresh_pass_for_the_exact_case_and_file_can_verify(self):
        damaged = results()
        damaged["testNodes"][0]["children"][0]["children"][0]["nodeIdentifier"] = {}
        for mode, document in (
            ("bad-id", damaged),
            ("unsafe", None),
            ("killed", None),
            ("invalid-marker", None),
            ("unconfirmed", None),
            ("cleanup", None),
            ("both", None),
            ("nonzero", None),
            ("interrupt", None),
            ("absent", None),
            ("unreadable", []),
            (
                "different",
                results(
                    "OtherTests/BackupServiceTests/upgradedBackupDecodesAndLoadsAssets()"
                ),
            ),
            ("different-method", results("WhereCoreTests/BackupServiceTests/other()")),
            ("skipped", results(result="Skipped")),
            ("swap", None),
            ("changed", None),
            ("extra", {"testNodes": 2 * results()["testNodes"]}),
        ):
            with self.subTest(mode=mode):
                proc, output = self.upgrade(mode, document)
                self.assertNotEqual(proc.returncode, 0)
                expected = {
                    "nonzero": 65,
                    "both": 65,
                    "interrupt": 143,
                    "killed": 137,
                    "invalid-marker": 65,
                    "unsafe": 143,
                }
                if mode in expected:
                    self.assertEqual(proc.returncode, expected[mode])
                if mode == "interrupt":
                    with self.assertRaises(ProcessLookupError):
                        os.kill(int((self.root / "pid").read_text()), 0)
                self.assertIn("Unverified ZIP: " + str(output), proc.stderr)
                self.assertNotIn("Verified by Where", proc.stdout)
