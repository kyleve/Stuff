"""Read public evidence for one pinned main revision during CircleCI setup."""

import re
import sys

from Tools.CI import ios_provider, validation


def previous_tip(pipeline, revision, fetch=validation.read):
    """GitHub App pipelines expose the new SHA but leave git.base_revision unset."""
    values = ios_provider.main_values(pipeline, fetch)
    if (
        values["pipeline.event.name"] != "push"
        or values["pipeline.git.revision"] != revision
        or values["pipeline.event.github.after"] != revision
        or values["pipeline.event.github.ref"] != "refs/heads/main"
        or values["pipeline.trigger_parameters.github_app.forced"] != "false"
    ):
        raise ValueError("Expected an ordinary main push")

    # A later push can already be visible. HEAD^ could miss the first commit
    # of a multi-commit push, so use the matching update's complete range.
    rows = fetch(
        "https://api.github.com/repos/kyleve/Stuff/activity?ref=refs%2Fheads%2Fmain&per_page=100"
    )
    [index] = [i for i, row in enumerate(rows) if row["after"] == revision]
    update = rows[index]
    before = update["before"]
    # An ordinary push after a rewind can revisit an old commit while only
    # the old activity is visible. Require a recent, uninterrupted history.
    received = ios_provider.timestamp(values["pipeline.trigger.received_at"])
    lag = received - ios_provider.timestamp(update["timestamp"])
    recent = rows[: index + 1]
    if (
        not 0 <= lag.total_seconds() <= 60
        or any(
            row["ref"] != "refs/heads/main"
            or row["activity_type"] not in ("push", "pr_merge")
            for row in recent
        )
        or any(new["before"] != old["after"] for new, old in zip(recent, recent[1:]))
        or not re.fullmatch("[a-f0-9]{40}", before)
        or before in (revision, "0" * 40)
    ):
        raise ValueError("Missing or ambiguous previous main tip")
    return before


def covered_by(revision, fetch=validation.read):
    workflow = ios_provider.main_check(revision, fetch)
    if ios_provider.full_run(workflow, fetch)["revision"] != revision:
        raise ValueError("Full validation belongs to a different revision")
    return workflow


if __name__ == "__main__":
    event, pipeline, revision = sys.argv[1:]
    try:
        if event == "push":
            print(previous_tip(pipeline, revision))
        elif event == "schedule":
            print(covered_by(revision))
        else:
            raise ValueError("Unexpected main event")
    except ios_provider.UNAVAILABLE as error:
        print(f"Main evidence unavailable ({type(error).__name__})", file=sys.stderr)
