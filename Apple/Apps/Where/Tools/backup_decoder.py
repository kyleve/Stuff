"""Prove the production decoder ran for this particular upgraded archive."""

import json
import os
import shutil
import stat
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


def _environment(work, backup):
    configuration = work / "configuration.json"
    archive = backup.verification_copy(work)
    configuration.write_text(json.dumps(_configuration(archive, backup.counts)))
    env = os.environ.copy()
    for key in ("PYTHONHOME", "PYTHONPATH"):
        env.pop(key, None)
    env.update(
        TEST_WORKDIR=str(work),
        TEST_CONFIRM_SHUTDOWN="1",
        TEST_RUNNER_WHERE_BACKUP_VERIFICATION_CONFIG=str(configuration),
    )
    return env


def _writers_stopped(work):
    # ./test owns Xcode in another session. Its own exit status cannot
    # prove shutdown, especially if the runner was killed or the disk filled.
    try:
        return stat.S_ISREG((work / xcode.WRITERS_STOPPED).lstat().st_mode)
    except OSError:
        return False


def _require_pass(work):
    results = list(work.glob("*.xcresult"))
    if len(results) != 1 or not results[0].is_dir() or results[0].is_symlink():
        raise BackupError("Expected exactly one new Xcode result bundle.")
    cases = list(test_cases(xcode.read_result(results[0], stderr=subprocess.DEVNULL)))
    if (
        len(cases) != 1
        or not cases[0].node_identifier
        or cases[0].bundle != DECODER.split("/", 1)[0]
        or cases[0].parameterized
        or cases[0].only_testing_identifier != DECODER
        or cases[0].result != "passed"
        or any(result != "passed" for result in cases[0].repetitions)
    ):
        raise BackupError("Xcode did not confirm the single requested decoder test.")


def _discard(work):
    try:
        shutil.rmtree(work)
    except (KeyboardInterrupt, process_group.Interrupted):
        print(f"Private cleanup interrupted. Inspect {work}.", file=sys.stderr)
        raise
    except (OSError, RecursionError):
        # An underlying error could name private attachments.
        raise BackupError(
            f"Remove the remaining private decoder files at {work}."
        ) from None


def verify_with_where(root, backup):
    # A stale result or an unrelated passing test cannot establish that Where
    # read the new archive. Give the one requested case a fresh private run.
    with backup.unchanged_file():
        work = Path(tempfile.mkdtemp(prefix="where-decoder-"))
        stopped = True
        try:
            env = _environment(work, backup)
            stopped = False
            try:
                process_group.run(
                    ["./test", "--only", DECODER],
                    cwd=root,
                    supervisor=True,
                    env=env,
                    stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL,
                    check=True,
                )
            finally:
                stopped = _writers_stopped(work)
            if not stopped:
                raise BackupError("Missing confirmation of decoder shutdown.")
            _require_pass(work)
        except BaseException as error:
            if not stopped or isinstance(error, process_group.UnconfirmedStop):
                print(
                    f"Could not confirm the decoder stopped. Inspect {work} before cleanup.",
                    file=sys.stderr,
                )
            else:
                # A failed cleanup cannot replace the original decoder status.
                try:
                    _discard(work)
                except BackupError as cleanup:
                    print(cleanup, file=sys.stderr)
                except (KeyboardInterrupt, process_group.Interrupted):
                    pass
            raise
        _discard(work)
