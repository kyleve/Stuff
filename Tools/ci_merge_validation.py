"""Match a landed main tree to the two providers' completed PR validations."""

from datetime import datetime, timedelta
import json
import re
import subprocess
import sys
from time import sleep
from urllib.request import Request, build_opener

from Tools.ci_actions_evidence import validated_actions_run
from Tools.ci_native_evidence import validated_native_run
from Tools.circleci_pipeline import NoRedirects


class MissingMergeEvidence(Exception):
    """A provider has not shown the evidence required to reuse a PR run."""


def validated_merge(root, repository, revision, token, *, before, classify_push):
    if not re.fullmatch(r"[\w.-]+/[\w.-]+", repository, re.ASCII) or not re.fullmatch(
        r"[0-9a-f]{40}", revision
    ):
        return None
    commit, tree = subprocess.check_output(
        ["git", "log", "-1", "--format=%H %T", "HEAD"],
        cwd=root,
        text=True,
        timeout=10,
    ).split()
    if commit != revision:
        return None
    get = github_reader(repository, token)
    try:
        return validated_pr(
            root, repository, revision, tree, get, before, classify_push
        )
    except MissingMergeEvidence as error:
        # GitHub can cache the association and commit statuses for 60 seconds.
        print(f"{error}. Checking again in 65 seconds.", file=sys.stderr, flush=True)
        sleep(65)
    return validated_pr(root, repository, revision, tree, get, before, classify_push)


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


def matches_scope(actions, decision):
    return (
        actions.documentation_only == decision.skip_validation
        and actions.mr_review_only == decision.mr_review_only
        and actions.subway_mosaic_only == decision.subway_mosaic_only
        and actions.where_core_only == decision.where_core_only
        and actions.tla_only == decision.tla_only
        and actions.checked_tla == decision.tla_specs
    )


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


def validated_pr(root, repository, revision, tree, get, before, classify_push):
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
    jobs = json.loads((root / "Tools/ci-validation-jobs.json").read_text())
    actions = validated_actions_run(get, number, head, tree, jobs["github_actions"])
    if not actions:
        raise MissingMergeEvidence(
            f"GitHub Actions has no verified run for PR #{number}"
        )
    detail = ""
    skip_native = (
        actions.documentation_only or actions.subway_mosaic_only or actions.tla_only
    )
    scoped = skip_native or actions.mr_review_only or actions.where_core_only
    if not before:
        before = previous_main_tip(get, revision, pr["merged_at"])
        if not before:
            raise MissingMergeEvidence(
                f"GitHub has no matching main ref update for PR #{number}"
            )
    # A push can include earlier commits outside this PR. Even a full
    # workflow only runs TLC on the models selected for its own diff.
    landed = classify_push(before)
    if not (landed.can_reuse or landed.skip_validation):
        return None
    if actions.checked_tla != landed.tla_specs:
        return None
    if scoped:
        if not matches_scope(actions, landed):
            return None
        if actions.documentation_only:
            detail = " (documentation-only push)"
        elif actions.mr_review_only:
            detail = " (Mr Review push)"
        elif actions.where_core_only:
            detail = " (WhereCore test push)"
        elif actions.tla_only:
            detail = " (TLA+ push)"
        elif actions.subway_mosaic_only:
            detail = " (Subway Mosaic push)"
    native = validated_native_run(
        get,
        head,
        repository,
        number,
        jobs["circleci"],
        skip_native=skip_native,
        mr_review_only=actions.mr_review_only,
        where_core_only=actions.where_core_only,
    )
    if not native:
        raise MissingMergeEvidence(
            f"CircleCI has no matching verified run for PR #{number}"
        )
    return f"PR #{number} passed on the landed tree {tree}{detail}. GitHub Actions: {actions.url} · CircleCI: {native}"
