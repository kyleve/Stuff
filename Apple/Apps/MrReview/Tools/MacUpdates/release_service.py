"""Use the installed Mr Review server. Never run the data checkout."""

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
from uuid import UUID

from publish import replace_file, require

LABEL = "com.stuff.mrreview.service"
JOB = Path.home() / "Library/LaunchAgents" / (LABEL + ".plist")
SERVER_APP = Path.home() / "Applications/Mr Review Server.app"
SERVER_ID = "com.stuff.mrreview.server"
SERVER_LABEL = SERVER_ID + ".agent"
HELPER = "Contents/Helpers/mr-review"
AGENT = "Contents/Library/LaunchAgents/" + SERVER_LABEL + ".plist"
DOMAIN = f"gui/{os.getuid()}"
BINARY = "Apple/Apps/MrReview/Tools/.build/debug/mr-review"
LEGACY = {"mr-review-0011", "mr-review-0012"}
VOLUME = "MR_REVIEW_LEGACY_VOLUME"


def valid_volume(value):
    volume, _, device = value.partition(":")
    try:
        identifier = UUID(volume)
    except ValueError:
        return False
    return (
        identifier.int != 0
        and str(identifier).upper() == volume
        and re.fullmatch("[1-9][0-9]{0,9}", device) is not None
        and int(device) <= 2**31 - 1
    )


def trusted_plist(path):
    info = path.lstat()
    require(
        path.is_file()
        and not path.is_symlink()
        and info.st_uid == os.getuid()
        and not info.st_mode & 0o022,
        "Use a trusted, owner-controlled login job.",
    )
    return plistlib.loads(path.read_bytes())


def standard_binary(root, executable):
    # An existing login job may still run from a checkout created before
    # the move into Apple/Apps. New jobs always use BINARY.
    for location in (BINARY, "MrReview/Tools/.build/debug/mr-review"):
        try:
            expected = (root / location).resolve(strict=True)
        except FileNotFoundError:
            continue
        if executable == expected and expected.is_relative_to(root.resolve()):
            return True
    return False


def job_at(path):
    job = trusted_plist(path)
    args = job["ProgramArguments"]
    root = Path(job["WorkingDirectory"])
    checkout = Path(args[1])
    require(
        job["Label"] == LABEL
        and "Program" not in job
        and args[2] == "serve"
        and root.is_absolute()
        and checkout.is_absolute()
        and standard_binary(root, Path(args[0]))
        and root.resolve() != checkout.resolve()
        and not root.resolve().is_relative_to(checkout.resolve())
        and not checkout.resolve().is_relative_to(root.resolve()),
        "Expected the standard Mr Review login job with a separate trusted installation.",
    )
    return job


def present(path):
    # A symlink or a permissions error is not evidence that the other
    # installation is absent. Only a missing file permits a fallback.
    try:
        path.lstat()
    except FileNotFoundError:
        return False
    return True


def job_digest(job):
    return hashlib.sha256(plistlib.dumps(job)).hexdigest()


def installed_job():
    # Never fall back to a stale job when the signed bundle is broken.
    if not present(SERVER_APP):
        return job_at(JOB)
    require(
        not present(JOB),
        "Found both Mr Review Server and a legacy login job. Finish the cutover first.",
    )
    bundle = SERVER_APP.lstat()
    require(
        SERVER_APP.is_dir()
        and SERVER_APP.resolve(strict=True) == SERVER_APP
        and bundle.st_uid == os.getuid()
        and not bundle.st_mode & 0o022,
        "Use an owner-controlled Mr Review Server app.",
    )
    signature = subprocess.run(
        [
            "/usr/bin/codesign",
            "--verify",
            "--deep",
            "--strict",
            "-R",
            f'=anchor apple generic and identifier "{SERVER_ID}"',
            SERVER_APP,
        ],
        capture_output=True,
    )
    require(signature.returncode == 0, "Check the Mr Review Server app signature.")
    info = trusted_plist(SERVER_APP / "Contents/Info.plist")
    job = trusted_plist(SERVER_APP / AGENT)
    args = job["ProgramArguments"]
    helper = SERVER_APP / HELPER
    checkout = Path(args[1]).resolve(strict=True)
    require(
        info["CFBundleIdentifier"] == SERVER_ID
        and info["CFBundleExecutable"] == "MrReviewServer"
        and re.fullmatch("[a-f0-9]{40}", info["MRReviewCommit"])
        and job["EnvironmentVariables"].get("MR_REVIEW_COMMIT")
        == info["MRReviewCommit"]
        and job["Label"] == SERVER_LABEL
        and "Program" not in job
        and job["BundleProgram"] == HELPER
        and job["WorkingDirectory"] == str(SERVER_APP / "Contents/Resources")
        and args[0] == str(helper)
        and helper.resolve(strict=True) == helper
        and helper.is_file()
        and os.access(helper, os.X_OK)
        and args[2] == "serve"
        and Path(args[1]).is_absolute()
        and not SERVER_APP.is_relative_to(checkout)
        and not checkout.is_relative_to(SERVER_APP),
        "Expected the signed Mr Review Server helper and a separate checkout.",
    )
    # Keep the signed commit in the release receipt's installation identity.
    return {**job, "MRReviewCommit": info["MRReviewCommit"]}


def legacy_job():
    require(
        not present(SERVER_APP),
        "Update the signed Mr Review Server app separately.",
    )
    return job_at(JOB)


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
    env.pop(VOLUME, None)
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
    waiting = "Wait for the login service to start before checking readiness."
    require(owns_store(job), waiting)
    if job["Label"] == SERVER_LABEL:
        # The old server can still own the socket after a bundle replacement.
        # Bind the live owner's response to the signed job launchd is running.
        status = json.loads(local(job, "admin", "status"))
        pid = status["processID"]
        require(
            type(pid) is int
            and pid > 0
            and status["api"] == api
            and status["ready"] is True,
            "Mr Review Server is not ready at the expected API.",
        )
        require(loaded(job, process_id=pid), waiting)
        return
    require(loaded(job), waiting)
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
            "Apple/Apps/MrReview/Tools",
            "--disable-automatic-resolution",
            "--product",
            "mr-review",
        ],
        cwd=root,
        check=True,
    )
    return (root / BINARY).resolve(strict=True)


def replacement(job, root, recover_volume=None):
    checkout = Path(job["ProgramArguments"][1]).resolve(strict=True)
    require(
        not root.is_relative_to(checkout) and not checkout.is_relative_to(root),
        "Keep the trusted installation separate from the checkout.",
    )
    result = copy.deepcopy(job)
    result["WorkingDirectory"] = str(root)
    result["ProgramArguments"][0] = str((root / BINARY).resolve(strict=True))
    if recover_volume:
        require(
            VOLUME not in result["EnvironmentVariables"],
            "This service already has a volume mapping. Inspect the login job.",
        )
        result["EnvironmentVariables"][VOLUME] = recover_volume
    if "--acp" in result["ProgramArguments"]:
        wrapper = root / "Apple/Apps/MrReview/Tools/ACP/review-codex"
        require(os.access(wrapper, os.X_OK), "Missing trusted Codex wrapper.")
        result["EnvironmentVariables"]["MR_REVIEW_CODEX_WRAPPER"] = str(wrapper)
    return result


def loaded(expected=None, *, process_id=None):
    job = installed_job()
    require(expected is None or job == expected, "The installed service changed.")
    result = subprocess.run(
        ["launchctl", "print", DOMAIN + "/" + job["Label"]],
        stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL,
        text=True,
    )
    if result.returncode:
        return False
    # A plist on disk can name the replacement while launchd still owns the
    # old program. Never stop or report success for a different service.
    lines = [line.strip() for line in result.stdout.splitlines()]
    if job["Label"] == SERVER_LABEL:
        # Service Management submits the job to launchd. Its printed path names
        # the submitter, so check the parent bundle and the actual arguments.
        require(
            "managed_by = com.apple.xpc.ServiceManagement" in lines
            and f"parent bundle identifier = {SERVER_ID}" in lines
            and f"program identifier = {HELPER} (mode: 2)" in lines
            and f"working directory = {job['WorkingDirectory']}" in lines
            and "arguments = {" in lines,
            "Loaded job differs from the installed Mr Review Server app.",
        )
        start = lines.index("arguments = {") + 1
        require(
            lines[start : lines.index("}", start)] == job["ProgramArguments"],
            "Loaded Mr Review Server arguments differ from the installed agent.",
        )
        commit = job["EnvironmentVariables"]["MR_REVIEW_COMMIT"]
        require(
            [line for line in lines if line.startswith("MR_REVIEW_COMMIT => ")]
            == [f"MR_REVIEW_COMMIT => {commit}"],
            "Loaded Mr Review Server commit differs from the installed app.",
        )
        if process_id is not None:
            require(
                [line for line in lines if line.startswith("pid = ")]
                == [f"pid = {process_id}"],
                "The registered Mr Review Server process does not own the library.",
            )
        return "state = running" in lines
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


def require_stopped(job, api):
    require(
        not loaded() and not owns_store(job) and installed_api(job) == api,
        "Volume recovery requires an unloaded job and a stopped service at the same API.",
    )


def verify_recovery(job, root, directory, api, volume):
    # Validate the mapping before reserving a pending switch. A typo must
    # leave the job untouched and allow a corrected selection.
    backup = directory / "previous.plist"
    old = job_at(backup) if backup.exists() else job
    new = replacement(old, root, volume)
    require(
        legacy_job() == job and job in (old, new),
        "The login job changed independently. Inspect it before continuing.",
    )
    if job == new:
        return  # Interrupted after installing the verified job.
    require_stopped(old, api)
    require(
        local(new, "status").startswith(f"stopped · API {api} ·"),
        "The replacement could not verify the stopped registration. Keep the job unloaded.",
    )
    if not backup.exists():
        replace_file(backup, plistlib.dumps(old))


def switch(root, directory, prior_api, api, recover_volume=None):
    """Resume from the old or new job. Nothing here resets or restores storage."""
    current = legacy_job()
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
            require(loaded(current), "Expected the existing login job to be running.")
            replace_file(backup, JOB.read_bytes())
        old = job_at(backup)
        new = replacement(old, root, recover_volume)
        require(
            current in (old, new),
            "The login job changed independently. Inspect it before continuing.",
        )
        if current == old:
            if recover_volume:
                require_stopped(old, api)
            elif loaded(old):
                subprocess.run(
                    ["launchctl", "bootout", DOMAIN + "/" + LABEL], check=True
                )
            wait_for_owner(old, False)
            stamp = installed_api(old)
            if stamp != api:
                require(
                    not recover_volume and stamp == prior_api,
                    "Unexpected API. Keep the service stopped and inspect the home.",
                )
                local(new, "upgrade-api", "--from", prior_api, "--confirm")
                require(installed_api(new) == api, "API upgrade did not finish.")
            require(
                legacy_job() == old,
                "Login job changed. Keep it stopped and inspect the backup.",
            )
            replace_file(JOB, plistlib.dumps(new))
        if not loaded(new):
            subprocess.run(["launchctl", "bootstrap", DOMAIN, JOB], check=True)
    wait_for_owner(legacy_job(), True)
    ready(legacy_job(), api)


def main(args):
    # A shell shortcut can follow the installed CLI without rebuilding or
    # editing a separately pinned launcher on every service update.
    argv, options = command(installed_job(), *args)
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
