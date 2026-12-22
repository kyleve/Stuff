"""Read complete CircleCI Insights workflow runs for the weekly cost audit."""

from datetime import datetime, timezone
import json
import re
import subprocess
from urllib.parse import quote, urlencode

from Tools.circleci_pipeline import uuid


PR_WORKFLOWS = {"Select workflows", "iOS CI"}


def _api(path, *options):
    return json.loads(
        subprocess.check_output(["circleci", "api", path, *options], timeout=60)
    )


def _items(path, query):
    params = {"all-branches": "true", **query}
    seen = set()
    for _ in range(100):
        endpoint = f"{path}?{urlencode(params)}"
        page = _api(endpoint)
        if not isinstance(page["items"], list) or "next_page_token" not in page:
            raise ValueError("Incomplete CircleCI Insights page")
        yield from page["items"]
        token = page["next_page_token"]
        if token is None:
            return
        if not isinstance(token, str) or not token or token in seen:
            raise ValueError("Invalid or repeated CircleCI Insights page token")
        seen.add(token)
        params["page-token"] = token
    raise ValueError("Too many CircleCI Insights pages")


def _time(value):
    # A missing offset could silently place the run in the host's local week.
    if not re.search(r"(Z|[+-]\d{2}:?\d{2})\Z", value):
        raise ValueError("Expected a CircleCI timestamp with a UTC offset")
    fmt = "%Y-%m-%dT%H:%M:%S.%f%z" if "." in value else "%Y-%m-%dT%H:%M:%S%z"
    return datetime.strptime(value, fmt).astimezone(timezone.utc)


def workflows(start, end, project):
    """Yield (UTC creation date, workflow name, credits, status, ID) in [start, end)."""
    if start >= end:
        raise ValueError("Expected a nonempty CircleCI date range")
    path = f"api/v2/insights/{project}/workflows"
    # The summary window moves with the query date. Use it only to discover
    # names, including workflows that ran before a rename or removal.
    names = set()
    for item in _items(path, {"reporting-window": "last-90-days"}):
        name = item["name"]
        if not isinstance(name, str) or not name.strip() or name in names:
            raise ValueError("Invalid or duplicate CircleCI workflow name")
        names.add(name)

    required = set(PR_WORKFLOWS)
    seen = set()
    dates = {"start-date": f"{start}T00:00:00Z", "end-date": f"{end}T00:00:00Z"}
    for name in sorted(names):
        for run in _items(f"{path}/{quote(name, safe='')}", dates):
            run_id = uuid(run["id"])
            created = _time(run["created_at"])
            credits, status = run["credits_used"], run["status"]
            if run_id in seen:
                raise ValueError(f"Repeated CircleCI workflow ID {run_id}")
            if (
                not start <= created.date() < end
                or _time(run["stopped_at"]) < created
                or type(credits) is not int
                or credits < 0
                or status
                not in ("success", "failed", "canceled", "error", "unauthorized")
            ):
                raise ValueError(f"Invalid CircleCI workflow run {run_id}")
            seen.add(run_id)
            required.discard(name)
            yield created.date(), name, credits, status, run_id
    if required:
        raise ValueError(f"Missing CircleCI workflow history for {sorted(required)}")


def _pages(fetch):
    cursor = None
    seen = set()
    while True:
        page = fetch(cursor)
        if not isinstance(page["data"], list):
            raise ValueError("Invalid CircleCI run search")
        yield from page["data"]
        pagination = page.get("page", {})
        if not isinstance(pagination, dict):
            raise ValueError("Invalid CircleCI pagination")
        cursor = pagination.get("next")
        if cursor is None:
            return
        if not isinstance(cursor, str) or not cursor or cursor in seen:
            raise ValueError("Invalid or repeated CircleCI run cursor")
        seen.add(cursor)


def _pipeline_workflows(pipeline, group):
    # Run search only embeds the first five workflows. A frequently retried
    # check can have more, and those retries contribute to the same check.
    items = group["items"]
    if group["is_truncated"]:

        def fetch(cursor):
            params = {"filter[run_id]": pipeline, "page[limit]": 20}
            if cursor:
                params["page[cursor]"] = cursor
            return _api(f"workflows?{urlencode(params)}")

        items = []
        for workflow in _pages(fetch):
            if workflow["references"]["run"]["id"] != pipeline:
                raise ValueError("CircleCI returned another pipeline's workflow")
            items.append({**workflow["attributes"], "id": workflow["id"]})
    if group["total_count"] != len(items):
        raise ValueError(f"Incomplete CircleCI workflows for {pipeline}")
    return items


def pr_checks(start, end, project, workflows):
    """Charge setup and native work once per PR pipeline, including retries."""
    project_id = uuid(_api(f"api/v2/project/{project}")["id"])
    scope = {
        "project_ids": [project_id],
        "from": f"{start}T00:00:00Z",
        "to": f"{end}T00:00:00Z",
    }

    def search(cursor):
        query = {
            "scope": scope,
            "filter": 'pipeline.event.name == "pull_request"',
            "include": ["workflows"],
            "page": {"limit": 20},
        }
        if cursor:
            query["page"]["cursor"] = cursor
        return _api("runs/search", "--data", json.dumps(query))

    # A branch may also have manual runs. Only the trigger identifies a PR.
    prices = {key: (name, amount) for _, name, amount, _, key in workflows}
    seen = set()
    for run in _pages(search):
        pipeline = uuid(run["id"])
        event = run["references"]["event"]["attributes"]
        attrs = run["attributes"]
        day = _time(attrs["created_at"]).date()
        if (
            run["references"]["project"]["id"] != project_id
            or event["type"] != "pull_request"
            or pipeline in seen
            or not start <= day < end
        ):
            raise ValueError(f"Unexpected CircleCI PR pipeline {pipeline}")
        seen.add(pipeline)
        if attrs.get("current_outcome") == "not_run" and "workflows" not in attrs:
            continue
        [pr] = event["vcs"]["pull_requests"]
        number = pr["number"]
        if type(number) is not int or number < 1:
            raise ValueError(f"Invalid PR for pipeline {pipeline}")
        charges = []
        for item in _pipeline_workflows(pipeline, attrs["workflows"]):
            if item["name"] not in PR_WORKFLOWS:
                continue
            if _time(item["created_at"]).date() >= end:
                continue
            key = uuid(item["id"])
            price = prices.pop(key, None)
            if price is None or price[0] != item["name"]:
                raise ValueError(f"Missing or duplicate CircleCI charge for {key}")
            charges.append(price[1])
        if charges:
            yield day, number, sum(charges)
