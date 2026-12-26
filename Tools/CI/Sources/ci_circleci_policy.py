"""Bind setup's ownership result to the exact CircleCI continuation."""

import hashlib
import json
from uuid import UUID

from Tools.CI.Sources.ci_decision import write_record


def pull_request_fields(env):
    # CircleCI setup can render absent PR values as "<nil>", while the
    # continuation supplies empty strings. Only those missing values are
    # equivalent. Keep actual PRs and every nonempty identity bound exactly.
    fields = {}
    for key in ("CI_PR_NUMBER", "CI_BASE_SHA", "CI_HEAD_SHA"):
        value = env.get(key, "")
        if value == "<nil>" and env.get("CI_EVENT") in ("push", "api", "schedule"):
            value = ""
        fields[key] = value
    return fields


def record(path, env, stage, scope, reason, examples=()):
    pr = pull_request_fields(env)
    write_record(
        path,
        provider="circleci",
        repository=env.get("CI_REPOSITORY", ""),
        pr=pr["CI_PR_NUMBER"],
        base=pr["CI_BASE_SHA"],
        head=pr["CI_HEAD_SHA"] or env.get("CI_CHECKOUT_SHA", ""),
        checkout=env.get("CI_CHECKOUT_SHA", ""),
        run=env.get("CI_PIPELINE_ID", ""),
        attempt=env.get("CIRCLE_WORKFLOW_ID", ""),
        job=env.get("CIRCLE_WORKFLOW_JOB_ID", ""),
        stage=stage,
        scope=scope,
        reason=reason,
        examples=examples,
    )


def handoff(env, scope, result, setup_job):
    # Setup and continuation have distinct workflows within one pipeline.
    # Bind the job reference and outcome together so a partial or stale
    # continuation cannot turn a blocking result into an ordinary full run.
    identity = {
        key: env.get(key, "")
        for key in (
            "CI_PIPELINE_ID",
            "CI_EVENT",
            "CI_REPOSITORY",
            "CI_CHECKOUT_SHA",
            "CI_MANUAL_FULL_GATE",
        )
    }
    identity.update(pull_request_fields(env))
    fields = ["v1", setup_job, result, scope, identity]
    digest = hashlib.sha256(json.dumps(fields, sort_keys=True).encode()).hexdigest()
    return f"v1.{setup_job}.{result}.{digest}"


def setup_result(env):
    token = env.get("CI_OWNERSHIP_RESULT", "")
    scope = env.get("CI_VALIDATION_SCOPE")
    parts = token.split(".")
    if len(parts) != 4 or not parts[1]:
        raise ValueError("Missing CircleCI ownership handoff")
    _, job, result, _ = parts
    if (
        str(UUID(job)) != job
        or result not in {"checked", "control", "violation", "unavailable"}
        or scope not in {"full", "candidate", "skip", "mr_review"}
        or (scope != "full" and result != "checked")
        or token != handoff(env, scope, result, job)
    ):
        raise ValueError("Stale or invalid CircleCI ownership handoff")
    return {"job": job, "result": result}


def verify_shortcut(env, expected):
    """Reduced routes have no shared build or verifier to reject a bad handoff."""
    if (
        env.get("CIRCLECI") != "true"
        or env.get("GITHUB_ACTIONS") == "true"
        or expected not in {"skip", "mr_review"}
        or env.get("CI_VALIDATION_SCOPE") != expected
        or setup_result(env)["result"] != "checked"
    ):
        raise ValueError("Unexpected CircleCI shortcut")


if __name__ == "__main__":
    import os
    import sys

    verify_shortcut(os.environ, sys.argv[1])
