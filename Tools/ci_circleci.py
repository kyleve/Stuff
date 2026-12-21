"""Continue CircleCI with the shared validation decision before allocating Macs."""

from http.client import HTTPException
import json
import os
import re
import sys
from urllib.error import HTTPError
from urllib.request import Request

from Tools.ci_changes import classify_changes
from Tools.ci_native_evidence import UUID, public_circleci_get
from Tools.circleci_pipeline import request_json
from Tools.repository import repository_root


def push_forced(environ):
    # The API exposes GitHub's force flag, but it is not a config-template value.
    pipeline_id = environ.get("CIRCLE_PIPELINE_ID", "")
    if (
        environ.get("CI_EVENT") != "push"
        or environ.get("CI_BRANCH") != "main"
        or environ.get("CI_MANUAL_FULL_GATE") == "true"
        or not re.fullmatch(UUID, pipeline_id)
    ):
        return ""
    try:
        values = public_circleci_get(f"pipeline/{pipeline_id}/values")
    except HTTPError as error:
        error.close()
        return ""
    except (OSError, HTTPException, ValueError):
        return ""
    expected = {
        "pipeline.id": pipeline_id,
        "pipeline.event.name": "push",
        "pipeline.git.branch": "main",
        "pipeline.git.repo_url": f"https://github.com/{environ.get('CI_REPOSITORY', '')}",
        "pipeline.git.revision": environ.get("CI_CHECKOUT_SHA", ""),
    }
    if isinstance(values, dict) and all(
        values.get(k) == v for k, v in expected.items()
    ):
        return values.get("pipeline.trigger_parameters.github_app.forced", "")
    return ""


def continue_pipeline(root, environ, transport):
    event = environ.get("CI_EVENT", "")
    decision = classify_changes(
        root,
        event=event,
        pr_number=environ.get("CI_PR_NUMBER", ""),
        push_forced=push_forced(environ),
        # CircleCI exposes the PR base but omits GitHub's push before SHA.
        # The merged-PR verifier can read that range from main's branch activity.
        base="" if event == "push" else environ.get("CI_BASE_SHA", ""),
        head=environ.get("CI_CHECKOUT_SHA" if event == "push" else "CI_HEAD_SHA", ""),
        branch=environ.get("CI_BRANCH", ""),
        repository=environ.get("CI_REPOSITORY", ""),
        force=environ.get("CI_MANUAL_FULL_GATE") == "true",
    )
    print(decision.reason, file=sys.stderr)
    key = environ.get("CIRCLE_CONTINUATION_KEY")
    if not key:
        raise ValueError("Missing continuation key")
    configuration = (root / ".circleci/continue.yml").read_text()
    # GitHub runs Subway Mosaic and TLA+ checks. Even two shortcuts that
    # skip native tests indicate a conflicting decision and require full CI.
    shortcuts = (
        (decision.skip_validation, "skip"),
        (decision.mr_review_only, "mr_review"),
        (decision.subway_mosaic_only, "skip"),
        (decision.tla_only, "skip"),
        (decision.where_core_only, "where_core"),
    )
    selected = [scope for enabled, scope in shortcuts if enabled]
    scope = selected[0] if len(selected) == 1 else "full"
    transport(
        Request(
            "https://circleci.com/api/v2/pipeline/continue",
            method="POST",
            headers={"Content-Type": "application/json"},
            data=json.dumps(
                {
                    "continuation-key": key,
                    "configuration": configuration,
                    # Leave publication and manual parameters inherited from setup.
                    "parameters": {"validation_scope": scope},
                }
            ).encode(),
        )
    )


def main():
    try:
        continue_pipeline(repository_root(__file__), os.environ, request_json)
    except HTTPError as error:
        error.close()
        print(f"CircleCI continuation failed (HTTP {error.code}).", file=sys.stderr)
        return 1
    except Exception as error:
        # Transport errors can contain the credential-bearing request body.
        print(
            f"CircleCI continuation failed ({type(error).__name__}).", file=sys.stderr
        )
        return 1
    print("CircleCI pipeline continued.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
