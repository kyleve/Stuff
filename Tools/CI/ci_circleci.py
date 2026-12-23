"""Continue CircleCI with the shared validation decision before allocating Macs."""

import base64
from http.client import HTTPException
import json
import os
import re
import subprocess
import sys
import time
from urllib.error import HTTPError
from urllib.request import Request

from Tools.CI import web_evidence
from Tools.CI.ci_changes import classify_changes, consistent_outputs
from Tools.CI.ci_circleci_policy import handoff, record
from Tools.CI.ci_native_evidence import UUID, public_circleci_get
from Tools.circleci_pipeline import request_json
from Tools.repository import repository_root


def push_forced(environ):
    # The API exposes GitHub's force flag, but it is not a config-template value.
    pipeline_id = environ.get("CIRCLE_PIPELINE_ID", "")
    if (
        environ.get("CI_EVENT") != "push"
        or environ.get("CI_BRANCH") != "main"
        or environ.get("CI_MANUAL_FULL_GATE") == "true"
        or pipeline_id != environ.get("CI_PIPELINE_ID", pipeline_id)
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


def validation_scope(root, environ, merge=None):
    event = environ.get("CI_EVENT", "")
    forced = push_forced(environ)
    manual = environ.get("CI_MANUAL_FULL_GATE") == "true"
    valid_pr = (
        event == "pull_request"
        and re.fullmatch(r"[1-9][0-9]*", environ.get("CI_PR_NUMBER", ""))
        and re.fullmatch(r"[0-9a-f]{40}", environ.get("CI_BASE_SHA", ""))
        and environ.get("CI_HEAD_SHA") == environ.get("CI_CHECKOUT_SHA")
    )
    valid_main = (
        event == "push" and environ.get("CI_BRANCH") == "main" and forced == "false"
    )
    if (
        manual
        or not (valid_main or valid_pr)
        or not re.fullmatch(r"[0-9a-f]{40}", environ.get("CI_CHECKOUT_SHA", ""))
        or not re.fullmatch(
            r"[\w.-]+/[\w.-]+", environ.get("CI_REPOSITORY", ""), re.ASCII
        )
    ):
        print("Manual or unverified event. Running full CI.", file=sys.stderr)
        if manual:
            return "full", "control", "intentional_full", ()
        return "full", "unavailable", "unavailable_evidence", ()
    checkout = subprocess.check_output(
        ["git", "rev-parse", "HEAD"],
        cwd=root,
        text=True,
        stderr=subprocess.PIPE,
        timeout=10,
    ).strip()
    if checkout != environ["CI_CHECKOUT_SHA"]:
        print("Wrong setup checkout. Running full CI.", file=sys.stderr)
        return "full", "unavailable", "checkout_mismatch", ()
    decision = classify_changes(
        root,
        event=event,
        pr_number=environ.get("CI_PR_NUMBER", ""),
        push_forced=forced,
        # CircleCI exposes the PR base but omits GitHub's push before SHA.
        # The merged-PR verifier can read that range from main's branch activity.
        base="" if event == "push" else environ.get("CI_BASE_SHA", ""),
        head=environ.get("CI_CHECKOUT_SHA" if event == "push" else "CI_HEAD_SHA", ""),
        branch=environ.get("CI_BRANCH", ""),
        repository=environ.get("CI_REPOSITORY", ""),
        force=manual,
        prospective_merge=merge.checkout if merge else None,
    )
    print(decision.reason, file=sys.stderr)
    if decision.violation:
        return (
            "full",
            "violation",
            decision.reason_code or "invalid_policy",
            decision.examples,
        )
    if decision.model_error or not consistent_outputs(decision.outputs()):
        return "full", "unavailable", "unavailable_evidence", decision.examples
    scope = "full"
    if decision.selection == "reused":
        scope = "skip"
    elif valid_pr:
        if not decision.run_native:
            scope = "skip"
        elif decision.selection == "review":
            scope = "mr_review"
        elif decision.selection == "native":
            scope = "candidate"
    reason = decision.reason_code or decision.selection
    if reason in {"full", "unavailable_evidence"}:
        return "full", "unavailable", "unavailable_evidence", decision.examples
    return scope, "checked", reason, decision.examples


def _merge_checkout(root, environ):
    number = environ["CI_PR_NUMBER"]
    base = environ["CI_BASE_SHA"]
    revision = environ["CI_HEAD_SHA"]
    # The merge ref can briefly lag a synchronize event. Never select on a
    # previous merge, even when it has exactly the same tree.
    if not re.fullmatch(r"[1-9][0-9]*", number) or not re.fullmatch(
        web_evidence.SHA, base
    ):
        raise ValueError("Invalid PR checkout")
    for delay in (0, 2, 5):
        if delay:
            time.sleep(delay)
        try:
            subprocess.run(
                [
                    "git",
                    "fetch",
                    "--no-tags",
                    "--filter=blob:none",
                    "origin",
                    f"refs/pull/{number}/merge",
                ],
                cwd=root,
                check=True,
                capture_output=True,
                timeout=45,
            )
            checkout = subprocess.check_output(
                ["git", "rev-parse", "--verify", "FETCH_HEAD^{commit}"],
                cwd=root,
                text=True,
                stderr=subprocess.PIPE,
                timeout=10,
            ).strip()
            return web_evidence.pull_merge(
                root,
                checkout,
                pr=number,
                base_ref=environ["CI_BASE_REF"],
                base=base,
                revision=revision,
            )
        except (ValueError, subprocess.SubprocessError):
            if delay == 5:
                raise


def web_assignment(root, environ, selection, merge=None):
    from Tools.CI.ci_routing import web_plan

    event = environ["CI_EVENT"]
    revision = environ["CI_CHECKOUT_SHA"]
    pr = base = ""
    if event == "pull_request":
        if revision != environ["CI_HEAD_SHA"]:
            raise ValueError("Web assignment head differs from the pipeline")
        pr = environ["CI_PR_NUMBER"]
        base = environ["CI_BASE_SHA"]
        if environ["CI_BASE_REF"] == "main":
            # An ordinary PR has no lower merge. Its native selection can
            # finish independently even if the web merge ref is unavailable.
            merge = _merge_checkout(root, environ)
        if merge is None:
            raise ValueError("Missing verified stack merge")
        checkout, tree = merge.checkout, merge.tree
    else:
        checkout = revision
        tree = web_evidence.checkout_tree(root, checkout, revision)
    identity = dict(
        repository=environ["CI_REPOSITORY"],
        event=event,
        pr=pr,
        base=base,
        revision=revision,
        tree=tree,
        config=revision,
        policy="ownership-v1",
        pipeline_id=environ["CI_PIPELINE_ID"],
        setup_job_id=environ["CIRCLE_WORKFLOW_JOB_ID"],
    )

    def assign(selection):
        preview = web_plan(
            root, base=base, revision=revision, checkout=checkout, selection=selection
        )
        return web_evidence.assignment(preview, merge=merge, **identity)

    try:
        return assign(selection), checkout
    except (KeyError, TypeError, ValueError, OSError, subprocess.SubprocessError):
        if selection == "full":
            raise
        print("Cannot narrow the web assignment. Selecting all sites.", file=sys.stderr)
        return assign("full"), checkout


def web_configuration(root, environ, configuration, scope, reason, merge=None):
    if environ.get("CI_MANUAL_FULL_GATE") == "true":
        selection = "full"
    elif environ.get("CI_EVENT") not in ("push", "pull_request"):
        # Archive, daily builds and Flyover publication have no validation gate.
        return configuration, "skip"
    else:
        # A skipped iOS build can still require web work. On that route the
        # setup reason is the verified independent selection (e.g. mosaic).
        selection = {"full": "full", "candidate": "native", "mr_review": "review"}.get(
            scope, reason
        )
    plan, checkout = web_assignment(root, environ, selection, merge)
    marker = '"__WEB_ASSIGNMENT__"'
    if configuration.count(marker) != 1 or configuration.count("__WEB_CHECKOUT__") != 1:
        raise ValueError("Missing or ambiguous web assignment handoff")
    configuration = configuration.replace("__WEB_CHECKOUT__", checkout)
    # The full suite inventory can exceed a CircleCI pipeline parameter. Pass
    # one encoded scalar so user-controlled names cannot become config syntax.
    payload = json.dumps(plan, separators=(",", ":"))
    with (root / "ci-web-assignment.json").open("x") as output:
        print(payload, file=output)
    encoded = base64.b64encode(payload.encode()).decode("ascii")
    return configuration.replace(marker, json.dumps(encoded)), (
        "run" if plan["expected"] else "skip"
    )


def continue_pipeline(root, environ, transport):
    path = root / "ci-setup-decision.json"
    record(path, environ, "setup", "full", "unavailable_evidence")
    key = environ.get("CIRCLE_CONTINUATION_KEY")
    if not key:
        raise ValueError("Missing continuation key")
    configuration = (root / ".circleci/continue.yml").read_text()
    merge = None
    try:
        # For an upper PR, merging just the event base and head locally
        # omits changes from main. Select against the same merge as Actions.
        if environ["CI_EVENT"] == "pull_request" and environ["CI_BASE_REF"] != "main":
            merge = _merge_checkout(root, environ)
        scope, result, reason, examples = validation_scope(root, environ, merge)
    except Exception as error:
        # A failed preflight can widen validation, never cancel continuation.
        print(
            f"Cannot select validation ({type(error).__name__}). Running full CI.",
            file=sys.stderr,
        )
        scope, result, reason, examples = (
            "full",
            "unavailable",
            "unavailable_evidence",
            (),
        )
    try:
        configuration, web_scope = web_configuration(
            root, environ, configuration, scope, reason, merge
        )
    except Exception as error:
        # Still continue native validation. A worker without a verified checkout
        # and assignment must fail, and the verifier cannot accept absent proof.
        print(f"Cannot verify web setup ({type(error).__name__}).", file=sys.stderr)
        web_scope = "run"
    record(path, environ, "setup", scope, reason, examples)
    ownership = handoff(environ, scope, result, environ["CIRCLE_WORKFLOW_JOB_ID"])
    request = Request(
        "https://circleci.com/api/v2/pipeline/continue",
        method="POST",
        headers={"Content-Type": "application/json"},
        data=json.dumps(
            {
                "continuation-key": key,
                "configuration": configuration,
                # Leave publication and manual parameters inherited from setup.
                "parameters": {
                    "validation_scope": scope,
                    "web_scope": web_scope,
                    "ownership_result": ownership,
                },
            }
        ).encode(),
    )
    try:
        transport(request)
    except Exception:
        record(path, environ, "continuation", scope, reason, examples)
        raise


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
