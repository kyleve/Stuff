"""Bootstrap from a pinned Git blob, including when the target has no planner."""

from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
from urllib.request import HTTPRedirectHandler, Request, build_opener
from uuid import UUID


# Set to True in a recovery PR to force full iOS before calling any planner.
FULL_OVERRIDE = False
REPO = Path("repo").resolve()
REQUEST = Path("ios/request.json").resolve()
EXPLANATION = REQUEST.with_name("explanation.txt")
SCHEDULE = Path("schedule.json").resolve()


def canonical(data):
    return json.dumps(
        data, sort_keys=True, separators=(",", ":"), allow_nan=False
    ).encode()


def child_environment():
    keep = ("HOME", "PATH", "TMPDIR", "LANG", "USER", "DEVELOPER_DIR")
    return {
        **{name: os.environ[name] for name in keep if name in os.environ},
        "GIT_LFS_SKIP_SMUDGE": "1",
        "GIT_TERMINAL_PROMPT": "0",
        "MISE_NO_HOOKS": "1",
        "HOMEBREW_NO_AUTO_UPDATE": "1",
    }


def git(*args, timeout=None):
    return subprocess.check_output(
        [
            "git",
            "--no-pager",
            "--no-replace-objects",
            "-c",
            "core.hooksPath=/dev/null",
            *args,
        ],
        cwd=REPO,
        env=child_environment(),
        text=True,
        timeout=timeout,
    )


def revision(value):
    if not re.fullmatch("[a-f0-9]{40}", value):
        raise ValueError("Expected a full Git revision")
    return value


def validates(env):
    event = env["CI_EVENT"]
    return (
        (event == "pull_request" and env["CI_BASE_REF"] == "main")
        or (event in ("push", "schedule") and env["CI_BRANCH"] == "main")
        or (
            event == "api"
            and env["CI_MANUAL"] == "true"
            and env["CI_ARCHIVE"] == env["CI_EXPORT"] == "false"
        )
    )


def pins(env):
    if not validates(env):
        return None
    event = env["CI_EVENT"]
    config = revision(env["CI_CONFIG_SHA"])
    head = revision(env["CI_CHECKOUT_SHA"])
    if config != head:
        raise ValueError("Validation requires the same config and checkout revision")
    pr, base, merge = 0, None, head
    if event == "pull_request":
        pr = int(env["CI_PR_NUMBER"])
        if pr < 1 or env["CI_HEAD_SHA"] != head:
            raise ValueError("Invalid PR number or checkout revision")
        # GitHub can report the base from when the PR opened. Only the
        # freshly cloned main can authorize the proposed merge's first parent.
        base = revision(git("rev-parse", "refs/remotes/origin/main").strip())
        git(
            "fetch",
            "--no-tags",
            "--filter=blob:none",
            "origin",
            f"refs/pull/{pr}/merge",
        )
        merge, left, right = git("rev-list", "--parents", "-1", "FETCH_HEAD").split()
        if (left, right) != (base, head):
            raise ValueError(
                f"PR merge moved. Expected parents {base} {head}, found {left} {right}. "
                "Start a fresh pipeline"
            )
        if git(
            "diff",
            "--name-only",
            config,
            merge,
            "--",
            ".circleci/config.yml",
            ".circleci/continue.yml",
            ".circleci/setup.py",
        ):
            raise ValueError("Merge would run different CircleCI configuration")
    return {
        "version": 1,
        "event": event,
        "pr": pr,
        "config": config,
        "base": base,
        "head": head,
        "merge": merge,
        "pipeline": str(UUID(env["CI_PIPELINE"])),
        "setupWorkflow": str(UUID(env["CIRCLE_WORKFLOW_ID"])),
        "setupJob": str(UUID(env["CIRCLE_WORKFLOW_JOB_ID"])),
    }


def main_evidence(request):
    # Only a pinned main checkout can supply this helper. The process has no
    # continuation key and a single deadline across all provider requests.
    try:
        # In a filtered clone, path checkout can fetch each file separately.
        # Add this subtree to the empty index in one batch before reading it.
        git(
            "read-tree", "--prefix=Tools/", "-u", request["head"] + ":Tools", timeout=30
        )
        evidence = subprocess.check_output(
            [
                sys.executable,
                "-B",
                "-m",
                "Tools.CI.main_validation",
                request["event"],
                request["pipeline"],
                request["head"],
            ],
            cwd=REPO,
            env=child_environment(),
            text=True,
            timeout=20,
        ).strip()
        if not evidence:
            return None
        if request["event"] == "schedule":
            return str(UUID(evidence))
        base = revision(evidence)
        if (
            base != request["head"]
            and git("merge-base", base, request["head"]).strip() == base
        ):
            return base
    except (subprocess.CalledProcessError, subprocess.TimeoutExpired, ValueError):
        print("Could not establish main evidence. Running in full.")
    return None


def full_reason(request):
    if FULL_OVERRIDE:
        return "The full iOS override is on"
    if request["event"] == "schedule":
        return (
            "Daily validation unless submission confirms full coverage at this commit"
        )
    if request["event"] == "api":
        return "Manual validation always runs in full"
    base = request["base"]
    if not base:
        return "Could not verify the previous main tip for this push"
    planner = "Tools/CI/ios_plan.py"
    if not git("ls-tree", base, "--", planner):
        return "No planner on the target yet"
    if git(
        "diff", "--name-only", base, request["merge"], "--", ".circleci", "Tools/CI"
    ):
        return "The change affects validation or selection"
    return None


def planner(action, output, timeout):
    subprocess.run(
        [sys.executable, "-B", "-m", "Tools.CI.ios_plan", action, REQUEST, output],
        cwd=REPO,
        env=child_environment(),
        timeout=timeout,
        check=True,
    )


def plan():
    if not (request := pins(os.environ)):
        return
    request["createdAt"] = datetime.now(timezone.utc).isoformat()
    REQUEST.parent.mkdir()
    if request["event"] == "push" and not FULL_OVERRIDE:
        request["base"] = main_evidence(request)
    if reason := full_reason(request):
        paths = (
            git(
                "diff",
                "--name-only",
                "--no-renames",
                "-z",
                request["base"],
                request["merge"],
            ).split("\0")[:-1]
            if request["base"]
            else []
        )
        request["work"] = {"mode": "full", "reason": reason, "paths": paths}
        REQUEST.write_bytes(canonical(request))
        EXPLANATION.write_text(
            "\n".join(
                [
                    f"Full iOS. {reason}.",
                    "Build every product and run all tests and checks.",
                    *paths,
                ]
            )
            + "\n"
        )
    else:
        # This disposable clone can have just the pushed Tools staged on top
        # of a newer main. Replace the partial index before running base code.
        git("checkout", "-q", "--detach", "--force", request["base"])
        REQUEST.write_bytes(canonical(request))
        planner("plan", EXPLANATION, 720)
    if request["base"]:
        print(f"Compare {request['base']} to {request['merge']}")
    print(f"Test {request['merge']} with configuration {request['config']}")
    print(EXPLANATION.read_text(), end="")


def place():
    if not REQUEST.exists():
        return
    work = json.loads(REQUEST.read_bytes())["work"]
    layout = {"full": "sharded", "empty": "none", "focused": "serial"}[work["mode"]]
    result = {"layout": layout, "reason": "Fixed placement"}
    if work["mode"] == "focused" and work["images"]:
        try:
            planner("place", SCHEDULE, 30)
        except subprocess.TimeoutExpired:
            result = {"layout": "sharded", "reason": "Timing lookup timed out"}
        else:
            result = json.loads(SCHEDULE.read_bytes())
    SCHEDULE.write_bytes(canonical(result))
    print("iOS schedule", result)


def parameters():
    if not REQUEST.exists():
        if validates(os.environ):
            raise ValueError("Missing validation decision")
        return {}
    original = REQUEST.read_bytes()
    request = json.loads(original)
    mode = request["work"]["mode"]
    layout = json.loads(SCHEDULE.read_bytes())["layout"]
    if os.environ["CI_EVENT"] == "schedule":
        # A skip has no downstream verifier. Never accept one from the files.
        # Only a fresh lookup for this pipeline's pinned tip can avoid the run.
        if not (
            mode == "full"
            and layout == "sharded"
            and (expected := pins(os.environ))
            and all(request[k] == value for k, value in expected.items())
        ):
            raise ValueError("Invalid daily coverage evidence")
        if workflow := main_evidence(expected):
            print(
                f"Full main validation already passed at {expected['head']} in {workflow}."
            )
            return {"ios_mode": "covered"}
    if layout not in ("none", "serial", "sharded"):
        raise ValueError("Unknown iOS placement")
    return {
        "ios_mode": mode,
        "ios_layout": layout,
        "ios_executor": "m4-pro-medium" if layout == "serial" else "m4-pro-large",
        "ios_setup": str(UUID(os.environ["CIRCLE_WORKFLOW_ID"])),
        "ios_digest": hashlib.sha256(original).hexdigest(),
        "ios_merge": revision(request["merge"]),
    }


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


def submit(key):
    config = revision(os.environ["CI_CONFIG_SHA"])
    data = {
        "continuation-key": key,
        "configuration": git("show", config + ":.circleci/continue.yml"),
        "parameters": parameters(),
    }
    # CircleCI accepts only one continuation. A lost response is a failed
    # attempt, never permission to submit a second or different workflow.
    request = Request(
        "https://circleci.com/api/v2/pipeline/continue",
        data=canonical(data),
        headers={"Content-Type": "application/json"},
    )
    with build_opener(NoRedirect).open(request, timeout=45) as response:
        if response.status != 200:
            raise ValueError("Failed to continue this pipeline")


if __name__ == "__main__":
    key = os.environ.pop("CIRCLE_CONTINUATION_KEY", None)
    if sys.argv[1:] == ["submit"] and key:
        submit(key)
    elif sys.argv[1:] == ["plan"] and not key:
        plan()
    elif sys.argv[1:] == ["place"] and not key:
        place()
    else:
        sys.exit("Invalid setup step or continuation key exposure")
