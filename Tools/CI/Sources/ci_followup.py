"""Verify both providers before skipping a documentation update on a mixed PR."""

import json
import subprocess
from urllib.parse import quote

from Tools.CI.Sources.ci_actions_evidence import (
    matches_validation,
    succeeded,
    verified_pr_attempt,
    verified_pipeline,
)
from Tools.CI.Sources.ci_merge_validation import github_reader
from Tools.CI.Sources.ci_native_evidence import WebAttempt, validated_native_run


def git(root, *args):
    return subprocess.check_output(
        ["git", *args], cwd=root, text=True, stderr=subprocess.PIPE, timeout=15
    ).strip()


def previous_heads(root, base, head, docs_only):
    history = git(
        root, "rev-list", "--first-parent", "--max-count=33", f"{base}..{head}"
    )
    for revision in history.splitlines()[1:]:
        if not docs_only(revision, head):
            break
        yield revision


def prior_runs(get, branch, candidates):
    # One push can contain several commits. Look up the heads GitHub actually
    # tested, including failures that would be invisible in a green-only list.
    if len(candidates) == 1:
        return candidates
    runs = get(
        "actions/workflows/ci.yml/runs?event=pull_request"
        f"&branch={quote(branch, safe='')}&per_page=100"
    )["workflow_runs"]
    latest = {}
    for run in runs:
        latest.setdefault(run["head_sha"], run)
    # Bound calls to both providers. Never jump over a failed or pending
    # attempt to reach an older success for the same inputs.
    eligible = []
    for sha in candidates:
        if sha in latest:
            if not succeeded(latest[sha]):
                break
            eligible.append(sha)
            if len(eligible) == 3:
                break
    return eligible


def validated_followup(
    inventory,
    repository,
    number,
    base,
    head,
    token,
    decision,
    docs_only,
    *,
    checkout,
    skipped,
):
    root = inventory.root
    candidates = list(previous_heads(root, base, head, docs_only))
    if not candidates:
        return None
    get = github_reader(repository, token)
    pr = get(f"pulls/{number}")
    if (
        pr["number"] != number
        or pr["state"] != "open"
        or pr["base"]["ref"] != "main"
        or pr["base"]["sha"] != base
        or pr["base"]["repo"]["full_name"] != repository
        or pr["head"]["repo"]["full_name"] != repository
        or pr["head"]["sha"] != head
    ):
        return None

    jobs = json.loads((root / "Tools/CI/ci-validation-jobs.json").read_text())
    # Actions tests a synthetic merge. A rename on main can turn a Markdown
    # edit on the branch into a change to a build input in that merge.
    current_tree = git(root, "merge-tree", "--write-tree", base, head)
    if checkout and git(root, "rev-parse", f"{checkout}^{{tree}}") != current_tree:
        return None
    # The selector uses the three-dot PR diff. Merging main into the branch
    # can change its starting point even when only documentation changed.
    start = git(root, "merge-base", "--all", base, head)
    if len(start.splitlines()) != 1:
        return None
    for prior in prior_runs(get, pr["head"]["ref"], candidates):
        if git(root, "merge-base", "--all", base, prior) != start:
            return None
        tested_tree = git(root, "merge-tree", "--write-tree", base, prior)
        if not docs_only(tested_tree, current_tree):
            return None
        config = jobs["github_actions"]
        attempt = verified_pr_attempt(
            get, number, prior, tested_tree, config, base_sha=base
        )
        if not attempt:
            return None
        actions, by_name = attempt
        # A green skip explains why this head has no worker results. Only
        # cross it when both providers confirm that exact decision.
        reused = matches_validation(by_name, config, skipped)
        if not reused and not matches_validation(by_name, config, decision):
            return None
        web_job = by_name[jobs["github_actions"]["job_names"]["test-web"]]
        native = validated_native_run(
            get,
            prior,
            repository,
            number,
            jobs["circleci"],
            web=WebAttempt(
                root,
                prior,
                tested_tree,
                tested_tree,
                "reused" if reused else decision.selection,
                web_job,
            ),
            inventory=inventory,
            skip_native=reused or not decision.run_native,
            mr_review_only=not reused and decision.selection == "review",
            base_sha=base,
        )
        if not native:
            return None
        if not reused:
            return (
                f"Only documentation changed since PR #{number} passed at {prior} on tree {tested_tree}. "
                f"GitHub Actions: {actions} · CircleCI: {native} · "
                f"Web and iOS pipeline: {verified_pipeline(web_job)}"
            )
    return None
