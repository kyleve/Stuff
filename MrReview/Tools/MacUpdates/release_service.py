"""Use the operator's existing Mr Review login job. Never run the data checkout."""

import copy
import fcntl
import hashlib
import json
import os
from pathlib import Path
import plistlib
import re
import subprocess
import sys
import time

from publish import replace_file, require

LABEL = "com.stuff.mrreview.service"
JOB = Path.home() / "Library/LaunchAgents" / (LABEL + ".plist")
DOMAIN = f"gui/{os.getuid()}"
BINARY = "MrReview/Tools/.build/debug/mr-review"
LEGACY = {"mr-review-0011", "mr-review-0012"}


def job_at(path):
    info = path.lstat()
    require(
        path.is_file()
        and not path.is_symlink()
        and info.st_uid == os.getuid()
        and not info.st_mode & 0o022,
        "Use a trusted, owner-controlled login job.",
    )
    job = plistlib.loads(path.read_bytes())
    args = job["ProgramArguments"]
    root = Path(job["WorkingDirectory"])
    checkout = Path(args[1])
    require(
        job["Label"] == LABEL
        and "Program" not in job
        and args[2] == "serve"
        and root.is_absolute()
        and checkout.is_absolute()
        and Path(args[0]) == (root / BINARY).resolve(strict=True)
        and Path(args[0]).is_relative_to(root.resolve())
        and root.resolve() != checkout.resolve()
        and not root.resolve().is_relative_to(checkout.resolve())
        and not checkout.resolve().is_relative_to(root.resolve()),
        "Expected the standard Mr Review login job with a separate trusted installation.",
    )
    return job


def storage(job):
    parent = Path(
        job["EnvironmentVariables"].get(
            "MR_REVIEW_HOME", Path.home() / "Library/Application Support/Mr Review"
        )
    )
    require(parent.is_absolute(), "The job must use an absolute private home.")
    checkout = str(Path(job["ProgramArguments"][1]).resolve(strict=True))
    return parent / hashlib.sha256(checkout.encode()).hexdigest()


def installed_api(job):
    value = (storage(job) / "registration/build").read_text().strip()
    require(
        re.fullmatch(r"mr-review-[0-9]+", value),
        "Unknown installation. Inspect its registration.",
    )
    return value


def command(job, *args):
    env = dict(os.environ)
    env.pop("MR_REVIEW_HOME", None)
    env.update(job["EnvironmentVariables"])
    return job["ProgramArguments"][:2] + list(args), {
        "env": env,
        "cwd": job["WorkingDirectory"],
    }


def local(job, *args):
    argv, options = command(job, *args)
    return subprocess.check_output(argv, **options, text=True).strip()


def ready(job, api):
    require(
        installed_api(job) == api, "The installed API changed. Recheck the login job."
    )
    require(
        loaded() and owns_store(job),
        "Wait for the login service to start before checking readiness.",
    )
    status = local(job, "status")
    require(
        status.startswith((f"ready · API {api} ·", f"ready · build {api} ·")),
        "The service is not ready at the expected API. Check installed status and retry.",
    )


def check_library(job, api):
    ready(job, api)
    catalog = json.loads(local(job, "list"))
    require(
        isinstance(catalog, list), "The installed service returned an invalid library."
    )
    available = [entry for entry in catalog if not entry.get("maintenance")]
    if not available:
        return
    plan = next((entry for entry in available if not entry.get("issue")), None)
    require(plan, "The installed library has no readable plan. Check service status.")
    args = ["read", plan["series"]]
    if plan.get("worktree"):
        args.extend(["--worktree", plan["worktree"]])
    content = json.loads(local(job, *args))["content"]
    require(
        isinstance(content.get("pages"), list) and content.get("digest"),
        "The installed service returned an invalid review.",
    )


def devices(job, api, mac_build, phone_build):
    ready(job, api)
    print(f"Installed service {api} from {job['WorkingDirectory']}")
    for item in json.loads(local(job, "devices")):
        observed = item.get("api")
        build = item.get("appBuild") or "unknown"
        seen = item.get("lastSeen", "unknown")
        advice = "download comparison unknown"
        if observed and observed != api:
            advice = "API update required if unchanged"
        elif observed:
            mac = re.search(r"\(([0-9]+)\)", build)
            if item.get("platform") == "mac" and mac and mac_build:
                advice = (
                    "optional Mac update"
                    if int(mac[1]) < mac_build
                    else "no newer selected Mac build"
                )
            elif item.get("platform") == "ios" and phone_build:
                if build.endswith(" " + phone_build):
                    advice = "matches selected phone build"
                else:
                    advice = "compare optional phone build " + phone_build
        # Device names and build descriptions originate on clients.
        print(
            json.dumps(
                {
                    "device": item["deviceName"],
                    "platform": item.get("platform"),
                    "lastSeen": seen,
                    "lastAPI": observed,
                    "lastBuild": build,
                    "advice": advice,
                }
            )
        )


def prepare(root):
    require(
        (root / "node_modules").is_dir(),
        "Prepare the renderer in the trusted installation first.",
    )
    subprocess.run(
        [
            "swift",
            "build",
            "--package-path",
            "MrReview/Tools",
            "--disable-automatic-resolution",
            "--product",
            "mr-review",
        ],
        cwd=root,
        check=True,
    )
    return (root / BINARY).resolve(strict=True)


def replacement(job, root):
    checkout = Path(job["ProgramArguments"][1]).resolve(strict=True)
    require(
        not root.is_relative_to(checkout) and not checkout.is_relative_to(root),
        "Keep the trusted installation separate from the checkout.",
    )
    result = copy.deepcopy(job)
    result["WorkingDirectory"] = str(root)
    result["ProgramArguments"][0] = str((root / BINARY).resolve(strict=True))
    if "--acp" in result["ProgramArguments"]:
        wrapper = root / "MrReview/Tools/ACP/review-codex"
        require(os.access(wrapper, os.X_OK), "Missing trusted Codex wrapper.")
        result["EnvironmentVariables"]["MR_REVIEW_CODEX_WRAPPER"] = str(wrapper)
    return result


def loaded():
    result = subprocess.run(
        ["launchctl", "print", DOMAIN + "/" + LABEL],
        stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL,
        text=True,
    )
    if result.returncode:
        return False
    # A plist on disk can name the replacement while launchd still owns the
    # old program. Never stop or report success for a different service.
    lines = {line.strip() for line in result.stdout.splitlines()}
    job = job_at(JOB)
    require(
        f"path = {JOB}" in lines and f"program = {job['ProgramArguments'][0]}" in lines,
        "Loaded job differs from the installed plist. Check launchctl before continuing.",
    )
    return True


def owns_store(job):
    # Running the CLI while the owner is still starting can open the store
    # independently. Check the advisory lock before asking for live status.
    with (storage(job) / "owner.lock").open("rb") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            return True
        return False


def wait_for_owner(job, running):
    # launchctl can return before shutdown or startup completes.
    deadline = time.monotonic() + 45
    while owns_store(job) != running:
        require(
            time.monotonic() < deadline,
            "Check the login service and its private home, then retry this release.",
        )
        time.sleep(0.25)


def switch(root, directory, prior_api, api):
    """Resume from the old or new job. Nothing here resets or restores storage."""
    current = job_at(JOB)
    if prior_api in LEGACY:
        require(
            Path(current["WorkingDirectory"]) == root and installed_api(current) == api,
            "Staged. Follow MacUpdates/Release.md for the one-time, backed-up fresh installation. "
            "Use this trusted checkout for the new job, then resume the same release.",
        )
    else:
        backup = directory / "previous.plist"
        if not backup.exists():
            require(
                prior_api == installed_api(current),
                "Installation changed before switching.",
            )
            ready(current, prior_api)
            require(loaded(), "Expected the existing login job to be running.")
            replace_file(backup, JOB.read_bytes())
        old = job_at(backup)
        new = replacement(old, root)
        require(
            current in (old, new),
            "The login job changed independently. Inspect it before continuing.",
        )
        if current == old:
            if loaded():
                subprocess.run(
                    ["launchctl", "bootout", DOMAIN + "/" + LABEL], check=True
                )
            wait_for_owner(old, False)
            stamp = installed_api(old)
            if stamp != api:
                require(
                    stamp == prior_api,
                    "Unexpected API. Keep the service stopped and inspect the home.",
                )
                local(new, "upgrade-api", "--from", prior_api, "--confirm")
                require(installed_api(new) == api, "API upgrade did not finish.")
            require(
                job_at(JOB) == old,
                "Login job changed. Keep it stopped and inspect the backup.",
            )
            replace_file(JOB, plistlib.dumps(new))
        if not loaded():
            subprocess.run(["launchctl", "bootstrap", DOMAIN, JOB], check=True)
    wait_for_owner(job_at(JOB), True)
    ready(job_at(JOB), api)


def main(args):
    # A shell shortcut can follow the installed CLI without rebuilding or
    # editing a separately pinned launcher on every service update.
    argv, options = command(job_at(JOB), *args)
    os.chdir(options["cwd"])
    os.execve(argv[0], argv, options["env"])


if __name__ == "__main__":
    try:
        main(sys.argv[1:])
    except (
        OSError,
        ValueError,
        KeyError,
        IndexError,
        TypeError,
        plistlib.InvalidFileException,
    ) as error:
        sys.exit(f"Cannot use the installed login job: {error}")
