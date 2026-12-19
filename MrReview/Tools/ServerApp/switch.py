"""Switch the running installation without restoring old private data."""

import json
import os
from pathlib import Path
import shutil
import subprocess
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
            return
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
