"""Best-effort diagnostics only. A decision file never authorizes a skip."""

import json
import os
from pathlib import Path, PurePosixPath
import sys


def write_record(
    path,
    *,
    provider,
    repository,
    pr,
    base,
    head,
    checkout,
    run,
    attempt,
    job,
    stage,
    scope,
    reason,
    examples=(),
):
    if not path:
        return
    sample = []
    for example in examples:
        name = PurePosixPath(example)
        if name.parts and not name.is_absolute() and ".." not in name.parts:
            sample.append(str(name)[:240])
        if len(sample) == 5:
            break
    record = {
        "version": 1,
        "provider": provider,
        "repository": repository,
        "pr": pr,
        "base": base,
        "head": head,
        "checkout": checkout,
        "run": run,
        "attempt": attempt,
        "job": job,
        "policy_revision": checkout,
        "stage": stage,
        "requested_scope": scope,
        "reason": reason,
        "examples": sample,
    }
    try:
        file = Path(path)
        file.parent.mkdir(parents=True, exist_ok=True)
        fd = os.open(file, os.O_WRONLY | os.O_CREAT | os.O_TRUNC | os.O_NOFOLLOW, 0o600)
        with os.fdopen(fd, "w") as stream:
            print(json.dumps(record, sort_keys=True), file=stream)
    except OSError:
        print("Could not save CI decision diagnostics.", file=sys.stderr)


def record_actions(path, env, *, stage, scope, reason, examples):
    write_record(
        path,
        provider="github",
        repository=env.get("GITHUB_REPOSITORY"),
        pr=env.get("CI_PR_NUMBER"),
        base=env.get("CI_BASE_SHA"),
        head=env.get("CI_HEAD_SHA"),
        checkout=env.get("GITHUB_SHA"),
        run=env.get("GITHUB_RUN_ID"),
        attempt=env.get("GITHUB_RUN_ATTEMPT"),
        job=env.get("GITHUB_JOB"),
        stage=stage,
        scope=scope,
        reason=reason,
        examples=examples,
    )


def record_classification(decision, env):
    if not env.get("CI_DECISION_PATH"):
        return
    reason = decision.reason_code if decision else ""
    if not decision:
        reason = "unavailable_evidence"
    elif decision.violation:
        reason = reason or "invalid_policy"
    elif decision.model_error:
        reason = "unavailable_models"
    elif decision.selection == "nightly" or env.get("CI_EVENT") == "workflow_dispatch":
        reason = "intentional_full"
    elif decision.selection == "full" and not reason:
        reason = "unavailable_evidence"
    record_actions(
        env["CI_DECISION_PATH"],
        env,
        stage="classification",
        scope=decision.selection if decision else "full",
        reason=reason or decision.selection,
        examples=decision.examples if decision else (),
    )
