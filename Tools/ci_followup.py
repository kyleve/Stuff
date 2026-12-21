"""Verify both providers before skipping a documentation update on a mixed PR."""

import json
import subprocess
from urllib.parse import quote

from Tools.ci_actions_evidence import validated_actions_run
from Tools.ci_merge_validation import github_reader
from Tools.ci_native_evidence import validated_native_run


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


def successful_heads(get, branch, candidates):
    # The original code run may have been cancelled by a docs push. A later
    # green run may itself have skipped the workers. Bound provider requests
    # by checking the newest and oldest green candidates in this series.
    if len(candidates) == 1:
        return candidates
    runs = get(
        "actions/workflows/ci.yml/runs?event=pull_request"
        f"&branch={quote(branch, safe='')}&status=success&per_page=100"
    )["workflow_runs"]
    successful = {run["head_sha"] for run in runs}
    eligible = [sha for sha in candidates if sha in successful]
    if len(eligible) <= 2:
        return eligible
    return [eligible[0], eligible[-1]]


def validated_followup(
    root, repository, number, base, head, token, decision, docs_only
):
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

    jobs = json.loads((root / "Tools/ci-validation-jobs.json").read_text())
    # Actions tests a synthetic merge. A rename on main can turn a Markdown
    # edit on the branch into a change to a build input in that merge.
    current_tree = git(root, "merge-tree", "--write-tree", base, head)
    for prior in successful_heads(get, pr["head"]["ref"], candidates):
        tested_tree = git(root, "merge-tree", "--write-tree", base, prior)
        if not docs_only(tested_tree, current_tree):
            continue
        actions = validated_actions_run(
            get,
            number,
            prior,
            tested_tree,
            jobs["github_actions"],
            base_sha=base,
            decision=decision,
        )
        if not actions:
            continue
        native = validated_native_run(
            get,
            prior,
            repository,
            number,
            jobs["circleci"],
            skip_native=not decision.run_native,
            mr_review_only=decision.selection == "review",
            base_sha=base,
        )
        if native:
            return (
                f"Only documentation changed since PR #{number} passed at {prior}. "
                f"GitHub Actions: {actions} · CircleCI: {native}"
            )
    return None
