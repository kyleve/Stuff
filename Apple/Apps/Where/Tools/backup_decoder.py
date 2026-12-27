"""Prove the production decoder ran for this particular upgraded archive."""

from contextlib import contextmanager
import json
import os
import shutil
from pathlib import Path
import subprocess
import sys
import tempfile

from Tools import process_group
from Tools.Apple import xcode
from Tools.Testing.xcode_results import test_cases

from .backup import BackupError


DECODER = "WhereCoreTests/BackupServiceTests/upgradedBackupDecodesAndLoadsAssets()"


def _configuration(archive, counts):
    keys = {
        "recordingDeviceProfiles": "deviceProfiles",
        "recordingDeviceRemovals": "deviceRemovals",
    }
    return {
        "backupPath": str(archive),
        **{keys.get(table, table) + "Count": count for table, count in counts.items()},
    }


@contextmanager
def _decoder_workspace():
    work = Path(tempfile.mkdtemp(prefix="where-decoder-"))
    stopped = True
    try:
        yield work
    except process_group.UnconfirmedStop:
        stopped = False
        raise
    finally:
        # ./test supervises Xcode in another session. Its exit status alone
        # cannot tell us whether Xcode stopped before the runner exited.
        if not stopped or (work / xcode.UNCONFIRMED_WRITERS).exists():
            print(
                f"Could not confirm the decoder stopped. Inspect {work} before cleanup.",
                file=sys.stderr,
            )
        else:
            shutil.rmtree(work)


def verify_with_where(root, backup):
    # A stale result or an unrelated passing test cannot establish that Where
    # read the new archive. Give the one requested case a fresh private run.
    with backup.unchanged_file(), _decoder_workspace() as work:
        configuration = work / "configuration.json"
        archive = backup.verification_copy(work)
        configuration.write_text(json.dumps(_configuration(archive, backup.counts)))
        env = os.environ.copy()
        for key in ("PYTHONHOME", "PYTHONPATH"):
            env.pop(key, None)
        env.update(
            TEST_WORKDIR=str(work),
            TEST_RUNNER_WHERE_BACKUP_VERIFICATION_CONFIG=str(configuration),
        )
        process_group.run(
            ["./test", "--only", DECODER],
            cwd=root,
            supervisor=True,
            env=env,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            check=True,
        )
        if (work / xcode.UNCONFIRMED_WRITERS).exists():
            raise BackupError("The decoder did not finish cleanup.")
        results = list(work.glob("*.xcresult"))
        if len(results) != 1 or not results[0].is_dir() or results[0].is_symlink():
            raise BackupError("Expected exactly one new Xcode result bundle.")
        cases = list(
            test_cases(xcode.read_result(results[0], stderr=subprocess.DEVNULL))
        )
        if (
            len(cases) != 1
            or not cases[0].node_identifier
            or cases[0].bundle != DECODER.split("/", 1)[0]
            or cases[0].parameterized
            or cases[0].only_testing_identifier != DECODER
            or cases[0].result != "passed"
            or any(result != "passed" for result in cases[0].repetitions)
        ):
            raise BackupError(
                "Xcode did not confirm the single requested decoder test."
            )
