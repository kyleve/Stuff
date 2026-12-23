"""Switch the running installation without restoring old private data."""

import hashlib
import json
import os
from pathlib import Path
import shutil
import stat
import subprocess
import sys
import tempfile
import time

import publish
from publish import require
import release_service as service


def contents(directory):
    result = {}
    for item in directory.rglob("*"):
        name = item.relative_to(directory)
        if item.is_symlink():
            result[name] = os.readlink(item)
        elif item.is_file():
            result[name] = publish.digest(item)
        else:
            require(
                item.is_dir(), "Check unexpected files in the stopped registration."
            )
    return result


def backup(job, folder):
    home = service.storage(job)
    destination = folder / "registration"
    shutil.copytree(home, destination, symlinks=True)
    require(
        contents(destination) == contents(home), "Registration backup did not verify."
    )


BACKUP_RECEIPT = ".verified-server-backup-v1"
KEEP_BACKUPS = 3


def registration_certificate(home):
    registration = home / "registration"
    certificate = registration / "identity.pem"
    if home.is_symlink() or registration.is_symlink() or certificate.is_symlink():
        return None
    if not certificate.is_file() or not certificate.stat().st_size:
        return None
    return publish.digest(certificate)


def backup_stamp(folder, home, verified):
    """Bind a receipt to this installation and the exact tree verified at switch."""
    relative = folder.relative_to(publish.HOME)
    require(
        not publish.HOME.is_symlink()
        and folder.resolve(strict=True) == publish.HOME.resolve(strict=True) / relative,
        "Check the recovery folder location.",
    )
    root = folder.lstat()
    require(
        stat.S_ISDIR(root.st_mode)
        and root.st_uid == os.getuid()
        and not root.st_mode & 0o077,
        "Expected a private recovery folder.",
    )
    # Trust recovery can create a new registration at the same path. Keep
    # older identities outside this installation's retention window.
    certificate = registration_certificate(folder / "registration")
    if certificate is None or certificate != registration_certificate(home):
        return None
    digest = hashlib.sha256()

    def include(*fields):
        digest.update(json.dumps(fields).encode())

    include(
        str(home.resolve(strict=True)),
        certificate,
        str(relative),
        root.st_ino,
        verified,
    )

    def scan(directory):
        # Registration bytes were checked when copying. Metadata detects edits
        # without re-reading gigabytes of Git objects on each installation.
        for item in sorted(directory.iterdir()):
            if item == folder / BACKUP_RECEIPT:
                continue
            info = item.lstat()
            require(info.st_dev == root.st_dev, "Unexpected mounted backup directory.")
            include(
                str(item.relative_to(folder)),
                info.st_ino,
                info.st_mode,
                info.st_size,
                info.st_ctime_ns,
            )
            if stat.S_ISDIR(info.st_mode):
                scan(item)

    scan(folder)
    return digest.hexdigest()


def verified_at(folder, home):
    receipt = folder / BACKUP_RECEIPT
    if folder.is_symlink() or not receipt.is_file() or receipt.is_symlink():
        return None
    try:
        verified, stamp = receipt.read_text().split()
        instant = int(verified)
    except ValueError:
        return None
    if not 0 < instant <= time.time_ns() or stamp != backup_stamp(
        folder, home, instant
    ):
        return None
    return instant


def completed_backups():
    yield from publish.HOME.glob("server-backup-*")
    releases = publish.HOME / "releases"
    if releases.is_dir() and not releases.is_symlink():
        for release in releases.iterdir():
            if release.is_symlink() or not release.is_dir():
                continue
            receipt = release / "release.json"
            if not receipt.is_symlink() and receipt.is_file():
                record = json.loads(receipt.read_text())
                if isinstance(record, dict) and record.get("complete") is True:
                    yield from release.glob("server-backup-*")


def rotate_backups(home, *, completed=None):
    """Run under the publisher lock after verification, outside rollback."""
    try:
        if completed is not None:
            verified = time.time_ns()
            stamp = backup_stamp(completed, home, verified)
            require(stamp is not None, "The backup certificate could not be verified.")
            publish.replace_file(
                completed / BACKUP_RECEIPT, f"{verified} {stamp}\n".encode()
            )
        # An API upgrade still needs its rollback path until the final release
        # checks pass. Never collect anything while a switch is pending.
        try:
            (publish.HOME / "pending-switch").lstat()
        except FileNotFoundError:
            pass
        else:
            return
        backups = sorted(
            (verified, folder)
            for folder in completed_backups()
            if (verified := verified_at(folder, home)) is not None
        )
        for verified, folder in backups[:-KEEP_BACKUPS]:
            if folder != completed and verified_at(folder, home) == verified:
                shutil.rmtree(folder)
    except (OSError, ValueError):
        print(
            "Server verified. Backup rotation stopped. Inspect the private recovery folders.",
            file=sys.stderr,
        )


def manager(flag):
    return subprocess.check_output(
        [service.SERVER_APP / "Contents/MacOS/MrReviewServer", flag], text=True
    ).strip()


def stop(job):
    if job["Label"] == service.SERVER_LABEL:
        manager("--unregister")
    else:
        subprocess.run(
            ["launchctl", "bootout", service.DOMAIN + "/" + service.LABEL], check=True
        )


def start(job):
    if job["Label"] == service.SERVER_LABEL:
        require(
            manager("--register") == "enabled",
            "Check background approval in System Settings.",
        )
    else:
        subprocess.run(
            ["launchctl", "bootstrap", service.DOMAIN, service.JOB], check=True
        )
    service.wait_for_owner(job, True)


def inventory(job):
    plans = json.loads(service.local(job, "list"))
    devices = json.loads(service.local(job, "devices"))
    # A release interrupted after advancing its API must be able to repeat
    # this comparison. Persist stable IDs only, independent of listing order.
    return {
        "plans": sorted(
            [
                [
                    item.get("worktree"),
                    item["series"],
                    item["id"],
                    item.get("seriesIdentity"),
                ]
                for item in plans
            ],
            key=json.dumps,
        ),
        "devices": sorted(item["id"] for item in devices),
        "certificate": publish.digest(
            service.storage(job) / "registration/identity.pem"
        ),
    }


def verify(job, api, expected):
    deadline = time.monotonic() + 45
    while True:
        try:
            service.check_library(job, api)
            break
        except (ValueError, subprocess.CalledProcessError):
            if time.monotonic() >= deadline:
                raise
            time.sleep(0.5)
    require(
        inventory(job) == expected,
        "Check plan IDs, device grants and the service certificate.",
    )
    print(
        f"Verified {len(expected['plans'])} plans and {len(expected['devices'])} paired devices."
    )


def restore_before_upgrade(job, folder):
    backups = list(folder.glob("server-backup-*/previous.bundle"))
    require(
        len(backups) == 1 and not service.owns_store(job) and not service.loaded(job),
        "Inspect the stopped service and the original signed backup.",
    )
    original = backups[0]
    service.SERVER_APP.rename(original.parent / "interrupted.bundle")
    original.rename(service.SERVER_APP)
    return service.installed_job()


def resume_upgrade(job, previous, api, expected):
    # Only the signed replacement understands the new store. The helper checks
    # compatibility while holding the owner lock and writes the stamp last.
    if service.installed_api(job) == previous:
        require(
            not service.owns_store(job) and not service.loaded(job),
            "Stop the previous service before advancing its API.",
        )
        service.local(job, "upgrade-api", "--from", previous, "--confirm")
    require(service.installed_api(job) == api, "API upgrade did not finish.")
    if not service.loaded(job):
        start(job)
    verify(job, api, expected)


def replace_server(stage, old, api, *, upgrade=None):
    pending = publish.HOME / "pending-switch"
    if upgrade is None:
        require(not pending.exists(), "Complete the previous release first.")
        previous_api = api
    else:
        require(pending.read_text() == upgrade["key"], "The pending release changed.")
        previous_api = upgrade["previous"]
    require(
        old == service.installed_job(), "The installed service changed while building."
    )
    service.check_library(old, previous_api)
    expected = inventory(old)
    if upgrade is not None:
        require(
            expected == upgrade["inventory"], "The library changed before shutdown."
        )
    destination = service.SERVER_APP
    home = service.storage(old)
    previous = destination if old["Label"] == service.SERVER_LABEL else service.JOB
    # Never use a temporary directory for rollback material. A power failure
    # between renames must leave an unambiguous path to the original job.
    parent = (
        publish.HOME if upgrade is None else publish.HOME / "releases" / upgrade["key"]
    )
    folder = Path(tempfile.mkdtemp(prefix="server-backup-", dir=parent))
    print(f"Keep the recovery folder at {folder}", flush=True)
    original = folder / (
        "previous.bundle" if previous == destination else "previous.plist"
    )
    moved = False
    attempted = False
    stop(old)
    try:
        service.wait_for_owner(old, False)
        backup(old, folder)
        require(
            service.installed_job() == old and not service.owns_store(old),
            "Service changed while stopped.",
        )
        previous.rename(original)
        stage.rename(destination)
        moved = True
        new = service.installed_job()
        require(service.storage(old) == service.storage(new), "Registration changed.")
        if upgrade is not None:
            require(
                service.job_digest(new) == upgrade["job"]
                and publish.digest(destination / service.HELPER) == upgrade["helper"],
                "The signed replacement changed.",
            )
            resume_upgrade(new, previous_api, api, expected)
        else:
            attempted = True
            start(new)
            verify(new, api, expected)
    except BaseException:
        # After the stamp advances the old helper can no longer open this
        # registration. Keep the new bundle for a forward retry even if the
        # upgrade command lost its reply or the first library read failed.
        if upgrade is not None and service.installed_api(old) != previous_api:
            print("Keep the new server and private home. Resume the same release.")
            raise
        # A restarted server can accept writes immediately. Restore only the
        # previous job, preserving all progress and revocations made since.
        if original.exists():
            # An invalid replacement must never run, even to undo a switch.
            if attempted:
                require(
                    service.installed_job() == new,
                    "Replacement changed during startup.",
                )
                manager("--unregister")
                service.wait_for_owner(old, False)
            if moved:
                destination.rename(folder / "failed.bundle")
            original.rename(previous)
        require(
            service.installed_job() == old and not service.owns_store(old),
            "Check the original job before restarting.",
        )
        start(old)
        verify(old, previous_api, expected)
        print("Restored the original server with current data.")
        raise
    rotate_backups(home, completed=folder)
