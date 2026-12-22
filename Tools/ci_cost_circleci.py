"""Read complete CircleCI Insights workflow runs for the weekly cost audit."""

from datetime import datetime, timezone
import json
import subprocess
from urllib.parse import quote, urlencode

from Tools.circleci_pipeline import uuid


def _items(path, query):
    params = {"all-branches": "true", **query}
    seen = set()
    for _ in range(100):
        endpoint = f"{path}?{urlencode(params)}"
        page = json.loads(
            subprocess.check_output(["circleci", "api", endpoint], timeout=60)
        )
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
    fmt = "%Y-%m-%dT%H:%M:%S.%f%z" if "." in value else "%Y-%m-%dT%H:%M:%S%z"
    return datetime.strptime(value, fmt).astimezone(timezone.utc)


def workflows(start, end, project):
    """Yield (UTC creation date, workflow name, credits, status) in [start, end)."""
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

    required = {"iOS CI", "Select workflows"}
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
            yield created.date(), name, credits, status
    if required:
        raise ValueError(f"Missing CircleCI workflow history for {sorted(required)}")
