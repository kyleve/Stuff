"""Switch one compatible, running installation. Rollback keeps the current private data."""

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
    return (
        {
            (
                item.get("worktree"),
                item["series"],
                item["id"],
                item.get("seriesIdentity"),
            )
            for item in plans
        },
        {item["id"] for item in devices},
        publish.digest(service.storage(job) / "registration/identity.pem"),
    )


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
    print(f"Verified {len(expected[0])} plans and {len(expected[1])} paired devices.")


def replace_server(stage, old, api):
    require(
        not (publish.HOME / "pending-switch").exists(),
        "Complete the previous release first.",
    )
    require(
        old == service.installed_job(), "The installed service changed while building."
    )
    service.check_library(old, api)
    expected = inventory(old)
    destination = service.SERVER_APP
    previous = destination if old["Label"] == service.SERVER_LABEL else service.JOB
    # Never use a temporary directory for rollback material. A power failure
    # between renames must leave an unambiguous path to the original job.
    folder = Path(tempfile.mkdtemp(prefix="server-backup-", dir=publish.HOME))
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
        attempted = True
        start(new)
        verify(new, api, expected)
    except BaseException:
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
        verify(old, api, expected)
        print("Restored the original server with current data.")
        raise
