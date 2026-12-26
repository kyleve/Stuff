"""Match a landed main tree to the two providers' completed PR validations."""

from datetime import datetime, timedelta
import json
import re
import subprocess
import sys
from time import sleep
from urllib.request import Request, build_opener

from Tools.CI.Sources.ci_actions_evidence import (
    validated_actions_run,
    verified_pipeline,
)
from Tools.CI.Sources.ci_inventory import Inventory
from Tools.CI.Sources.ci_native_evidence import WebAttempt, validated_native_run
from Tools.Shared.CircleCI.Sources.circleci_pipeline import NoRedirects


class MissingMergeEvidence(Exception):
    """A provider has not shown the evidence required to reuse a PR run."""


def validated_merge(inventory, repository, revision, token, *, before, classify_push):
    if not re.fullmatch(r"[\w.-]+/[\w.-]+", repository, re.ASCII) or not re.fullmatch(
        r"[0-9a-f]{40}", revision
    ):
        return None
    get = github_reader(repository, token)
    try:
        return validated_pr(inventory, repository, revision, get, before, classify_push)
    except MissingMergeEvidence as error:
        # GitHub can cache the association and commit statuses for 60 seconds.
        print(f"{error}. Checking again in 65 seconds.", file=sys.stderr, flush=True)
        sleep(65)
    return validated_pr(
        Inventory(inventory.root), repository, revision, get, before, classify_push
    )


def github_reader(repository, token):
    if not re.fullmatch(r"[\w.-]+/[\w.-]+", repository, re.ASCII):
        raise ValueError("Invalid repository")
    headers = {"Accept": "application/vnd.github+json"}
    if token:
        headers["Authorization"] = f"Bearer {token}"
    opener = build_opener(NoRedirects)

    def get(path):
        request = Request(
            f"https://api.github.com/repos/{repository}/{path}", headers=headers
        )
        with opener.open(request, timeout=10) as response:
            return json.load(response)

    return get


def matches_merge_time(timestamp, merged_at):
    for value in (timestamp, merged_at):
        if not isinstance(value, str) or not re.fullmatch(
            r"\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z", value, re.ASCII
        ):
            return False
    try:
        update = datetime.fromisoformat(timestamp[:-1])
        merge = datetime.fromisoformat(merged_at[:-1])
    except ValueError:
        return False
    # GitHub can record the main ref update one second before the PR merge.
    return timedelta(0) <= merge - update <= timedelta(seconds=1)


def previous_main_tip(get, revision, merged_at):
    # CircleCI's GitHub App push payload omits the previous revision. Use
    # GitHub's actual main ref update so a multi-commit push includes every commit.
    updates = get("activity?ref=refs/heads/main&per_page=1")
    if len(updates) != 1:
        return None
    update = updates[0]
    if (
        update["activity_type"] == "pr_merge"
        and update["ref"] == "refs/heads/main"
        and update["after"] == revision
        and matches_merge_time(update["timestamp"], merged_at)
        and re.fullmatch(r"[0-9a-f]{40}", update["before"])
    ):
        return update["before"]
    return None


def contains_main(root, get, before, head):
    # When a squash or rebase leaves the PR head out of the checkout, ask
    # GitHub for the merge base of these exact commits.
    result = subprocess.run(
        ["git", "merge-base", "--is-ancestor", before, head],
        cwd=root,
        capture_output=True,
        timeout=10,
    )
    if result.returncode != 128:
        return result.returncode == 0
    comparison = get(f"compare/{before}...{head}?per_page=1")
    return (
        comparison["status"] == "ahead"
        and comparison["base_commit"]["sha"] == before
        and comparison["merge_base_commit"]["sha"] == before
    )


def validated_pr(inventory, repository, revision, get, before, classify_push):
    root = inventory.root
    commit, tree = subprocess.check_output(
        ["git", "log", "-1", "--format=%H %T", "HEAD"],
        cwd=root,
        text=True,
        timeout=10,
    ).split()
    if commit != revision:
        return None
    # An associated PR alone can also describe an older ancestor or a commit
    # pushed directly to main. Require this exact commit to be the PR's merge.
    pulls = get(f"commits/{revision}/pulls?per_page=2")
    if pulls == []:
        raise MissingMergeEvidence("GitHub has no associated PR for the landed commit")
    if len(pulls) != 1:
        return None
    pr = pulls[0]
    if (
        pr["base"]["ref"] != "main"
        or pr["base"]["repo"]["full_name"] != repository
        or pr["head"]["repo"]["full_name"] != repository
        or "NO-CI" in pr["title"]
    ):
        return None
    if pr["state"] != "closed" or not pr["merged_at"]:
        raise MissingMergeEvidence(
            "GitHub has not recorded the associated PR as merged"
        )
    if pr["merge_commit_sha"] != revision:
        return None

    number = pr["number"]
    head = pr["head"]["sha"]
    if (
        type(number) is not int
        or number <= 0
        or not re.fullmatch(r"[0-9a-f]{40}", head)
    ):
        return None
    # Squash and rebase merges can leave the PR head out of local Git history.
    tested_commit = get(f"git/commits/{head}")
    if tested_commit["sha"] != head or tested_commit["tree"]["sha"] != tree:
        return None
    jobs = json.loads((root / "Tools/CI/ci-validation-jobs.json").read_text())
    if not before:
        before = previous_main_tip(get, revision, pr["merged_at"])
        if not before:
            raise MissingMergeEvidence(
                f"GitHub has no matching main ref update for PR #{number}"
            )
    # A push can include earlier commits outside this PR. Even a full
    # workflow only runs TLC on the models selected for its own diff.
    landed = classify_push(before, inventory=inventory)
    if not (landed.can_reuse or landed.skip_validation):
        return None
    # The selected three-dot PR diff must start at the actual previous main
    # tip. Together with the tree check this fixes every input, including modes.
    if not contains_main(root, get, before, head):
        return None
    actions = validated_actions_run(
        get,
        number,
        head,
        tree,
        jobs["github_actions"],
        base_sha=before,
        decision=landed,
    )
    if not actions:
        raise MissingMergeEvidence(
            f"GitHub Actions has no verified run for PR #{number}"
        )
    actions, by_name = actions
    detail = {
        "documentation": " (documentation-only push)",
        "review": " (Mr Review push)",
        "sites": " (web push)",
        "independent": " (TLA+ push)",
        "tools": " (tooling push)",
        "architecture": " (architecture push)",
    }.get(landed.selection, "")
    web_job = by_name[jobs["github_actions"]["job_names"]["test-web"]]
    native = validated_native_run(
        get,
        head,
        repository,
        number,
        jobs["circleci"],
        web=WebAttempt(
            root,
            revision,
            revision,
            tree,
            landed.selection,
            web_job,
        ),
        inventory=inventory,
        skip_native=not landed.run_native,
        mr_review_only=landed.selection == "review",
        base_sha=before,
    )
    if not native:
        raise MissingMergeEvidence(
            f"CircleCI has no matching verified run for PR #{number}"
        )
    return (
        f"PR #{number} passed on the landed tree {tree}{detail} at {head}. "
        f"GitHub Actions: {actions} · CircleCI: {native} · "
        f"Web and iOS pipeline: {verified_pipeline(web_job)}"
    )
