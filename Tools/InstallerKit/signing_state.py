"""Own one CircleCI archive job’s temporary keychain and Xcode profiles."""

import json
import os
from pathlib import Path
import re
import secrets
import stat
import subprocess
import sys
import tempfile


MARKER = "owned-by-installer-signing"
PROFILE = re.compile(
    r"[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}\.mobileprovision"
)


class SigningError(Exception):
    """Only fixed diagnostics and exit statuses may reach the job log."""


def run_security(*args):
    # Both the command line and either output stream can contain the password.
    result = subprocess.run(["security", *args], capture_output=True)
    if result.returncode:
        raise SigningError(f"security failed (status {result.returncode})")
    return result.stdout


def present(path):
    # A dangling link counts as occupied. Permission errors must reach the caller.
    try:
        path.lstat()
    except FileNotFoundError:
        return False
    return True


def directory_id(path):
    info = path.lstat()
    if not stat.S_ISDIR(info.st_mode):
        raise SigningError("Expected an unlinked directory")
    return [info.st_dev, info.st_ino]


def regular_file(path):
    info = path.lstat()
    if not stat.S_ISREG(info.st_mode) or info.st_nlink != 1:
        raise SigningError("Refusing a linked or non-regular file")
    return info


def write_private(path, value):
    fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
    with os.fdopen(fd, "w", encoding="utf-8") as stream:
        stream.write(value)


def search_list(paths):
    if not isinstance(paths, list) or not all(
        isinstance(path, str) and re.fullmatch(r'/[^"\0\r\n\ud800-\udfff]+', path)
        for path in paths
    ):
        raise SigningError("Invalid keychain search list")
    return paths


def read_search_list(output):
    # security prints whitespace-separated paths. Adjacent or incomplete quotes
    # are malformed, not shell fragments to concatenate into another keychain.
    tokens = re.findall(r'"([^"]*)"(?=\s|$)|(\S+)', output.decode())
    return search_list([quoted or bare for quoted, bare in tokens])


def unique_fields(pairs):
    fields = dict(pairs)
    if len(fields) != len(pairs):
        raise SigningError("Duplicate signing record field")
    return fields


def remove_secret(path):
    if present(path):
        regular_file(path)
        path.unlink()


class SigningState:
    def __init__(self, runner, directory, profiles, security):
        if (
            not runner.is_absolute()
            or ".." in runner.parts
            or directory.parent != runner
            or not re.fullmatch("installer-signing-.+", directory.name)
            or not profiles.is_absolute()
        ):
            raise SigningError(
                "Expected a signing directory directly under RUNNER_TEMP"
            )
        if present(runner):
            directory_id(runner)
        self.directory = directory
        self.profiles = profiles
        self.keychain = directory / "signing.keychain-db"
        self.security = security

    def prepare(self, deploy_key):
        if not deploy_key:
            raise SigningError("MATCH_DEPLOY_KEY is required")
        if present(self.directory):
            raise SigningError("Signing directory already exists")
        if present(self.profiles):
            directory_id(self.profiles)
            if any(self.profiles.iterdir()):
                raise SigningError(
                    "CI requires an empty provisioning profile directory"
                )

        output = self.security("list-keychains", "-d", "user")
        original = read_search_list(output)
        self.profiles.mkdir(mode=0o700, parents=True, exist_ok=True)
        runner = self.directory.parent
        runner.mkdir(mode=0o700, parents=True, exist_ok=True)
        # Publish a complete record before claiming profiles or changing the search list.
        staging = Path(tempfile.mkdtemp(dir=runner))
        owner = secrets.token_hex(32)
        record = {
            "signing": directory_id(staging),
            "profiles": directory_id(self.profiles),
            "owner": owner,
            "original": original,
        }
        write_private(staging / MARKER, json.dumps(record))
        if present(self.directory):
            raise SigningError("Signing directory already exists")
        staging.rename(self.directory)
        write_private(self.profiles / f".installer-{owner}", "")

        password = secrets.token_hex(32)
        write_private(self.directory / "keychain-password", password)
        write_private(self.directory / "repository-key", deploy_key)
        self.security("create-keychain", "-p", password, self.keychain)
        self.security("set-keychain-settings", "-lut", "7200", self.keychain)
        self.security("unlock-keychain", "-p", password, self.keychain)
        self.security("list-keychains", "-d", "user", "-s", self.keychain, *original)

    def recovery_record(self):
        identity = directory_id(self.directory)
        marker = self.directory / MARKER
        regular_file(marker)
        record = json.loads(marker.read_bytes(), object_pairs_hook=unique_fields)
        if (
            not isinstance(record, dict)
            or set(record) != {"signing", "profiles", "owner", "original"}
            or record["signing"] != identity
            or not isinstance(record["profiles"], list)
            or len(record["profiles"]) != 2
            or not all(
                type(n) is int and n >= 0
                for n in (*record["signing"], *record["profiles"])
            )
            or not isinstance(record["owner"], str)
            or not re.fullmatch("[a-f0-9]{64}", record["owner"])
        ):
            raise SigningError("Invalid signing ownership record")
        search_list(record["original"])
        return record

    def remove_keychain(self):
        if present(self.keychain):
            regular_file(self.keychain)
            self.security("delete-keychain", self.keychain)
            if present(self.keychain):
                raise SigningError("Temporary keychain still exists")

    def release_profiles(self, record):
        if not present(self.profiles):
            return
        if directory_id(self.profiles) != record["profiles"]:
            raise SigningError("Provisioning profile directory changed")
        entries = set(self.profiles.iterdir())
        # Preparation can stop just before the claim, cleanup just after its removal.
        if not entries:
            return
        claim = self.profiles / (".installer-" + record["owner"])
        if claim not in entries or regular_file(claim).st_size:
            raise SigningError("Provisioning profile claim changed")
        entries.remove(claim)
        # Check the entire inventory before deleting even the first matching profile.
        for profile in entries:
            if not PROFILE.fullmatch(profile.name):
                raise SigningError("Unexpected entry in provisioning profiles")
            regular_file(profile)
        for profile in entries:
            profile.unlink()
        claim.unlink()

    def cleanup(self):
        if not present(self.directory):
            return
        record = self.recovery_record()
        failures = []

        def attempt(action, operation, *args):
            try:
                operation(*args)
            except SigningError as error:
                failures.append(f"{action} ({error})")
            except OSError:
                failures.append(action)

        # A retry needs only the record. A failed restore must not strand either secret.
        attempt(
            "remove repository key", remove_secret, self.directory / "repository-key"
        )
        attempt(
            "remove keychain password",
            remove_secret,
            self.directory / "keychain-password",
        )
        attempt(
            "restore search list",
            self.security,
            "list-keychains",
            "-d",
            "user",
            "-s",
            *record["original"],
        )
        attempt("delete keychain", self.remove_keychain)
        attempt("release profiles", self.release_profiles, record)
        if failures:
            raise SigningError("Cleanup failed to " + ", ".join(failures))
        if list(self.directory.iterdir()) != [self.directory / MARKER]:
            raise SigningError("Unexpected entries in the signing directory")

        # Retire ownership in one rename. Never leave an active directory without proof.
        retired = Path(tempfile.mkdtemp(dir=self.directory.parent))
        self.directory.rename(retired)
        (retired / MARKER).unlink()
        retired.rmdir()


def main(args):
    try:
        if os.environ.get("CIRCLECI") != "true" or args not in (
            ["prepare"],
            ["cleanup"],
        ):
            raise SigningError("Expected CircleCI signing prepare or cleanup")
        state = SigningState(
            Path(os.environ["RUNNER_TEMP"]),
            Path(os.environ["INSTALLER_SIGNING_DIR"]),
            Path(os.environ["HOME"])
            / "Library/Developer/Xcode/UserData/Provisioning Profiles",
            run_security,
        )
        if args == ["prepare"]:
            if not os.environ.get("MATCH_PASSWORD"):
                raise SigningError("MATCH_PASSWORD is required")
            state.prepare(os.environ.get("MATCH_DEPLOY_KEY"))
        else:
            state.cleanup()
        return 0
    except SigningError as error:
        message = str(error)
    except (KeyError, ValueError, OSError, RecursionError):
        message = "Invalid or inaccessible temporary signing state"
    print(
        f"error: {message}. Check $INSTALLER_SIGNING_DIR on this job’s runner.",
        file=sys.stderr,
    )
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
