"""Read the duration of every GitHub Actions workflow attempt."""

from datetime import datetime, time, timedelta, timezone
import json
import subprocess
from urllib.parse import urlencode


def page(start, end, number):
    query = urlencode(
        {
            "created": f"{start:%Y-%m-%dT%H:%M:%SZ}..{end - timedelta(seconds=1):%Y-%m-%dT%H:%M:%SZ}",
            "exclude_pull_requests": "true",
            "per_page": 100,
            "page": number,
        }
    )
    return json.loads(
        subprocess.check_output(
            ["gh", "api", f"repos/{{owner}}/{{repo}}/actions/runs?{query}"],
            timeout=90,
        )
    )


def runs(start, end):
    response = page(start, end, 1)
    count = response["total_count"]
    if type(count) is not int or count < 0:
        raise ValueError("Invalid GitHub Actions run count")
    # GitHub caps filtered searches at 1,000 results, even with pagination.
    # Split into disjoint whole-second intervals, including on a busy day.
    if count >= 1000:
        seconds = (end - start) // timedelta(seconds=1)
        if seconds < 2:
            raise ValueError("Too many GitHub runs in a single second")
        middle = start + timedelta(seconds=seconds // 2)
        left = yield from runs(start, middle)
        right = yield from runs(middle, end)
        if left + right < count:
            raise ValueError("GitHub Actions history is incomplete after splitting")
        return left + right
    for offset in range(0, max(count, 1), 100):
        if offset:
            response = page(start, end, offset // 100 + 1)
        items = response["workflow_runs"]
        if response["total_count"] != count or len(items) != min(100, count - offset):
            raise ValueError("GitHub Actions history changed or a page is incomplete")
        yield from items
    return count


def attempts(run):
    # The list endpoint only gives timing for the latest attempt of each run.
    number = run["run_attempt"]
    if type(number) is not int or number < 1:
        raise ValueError("Invalid GitHub Actions attempt")
    yield run
    for previous in range(1, number):
        path = f"repos/{{owner}}/{{repo}}/actions/runs/{run['id']}/attempts/{previous}"
        attempt = json.loads(subprocess.check_output(["gh", "api", path], timeout=90))
        if attempt["id"] != run["id"] or attempt["run_attempt"] != previous:
            raise ValueError("Unexpected GitHub Actions attempt")
        yield attempt


def workflows(start, end):
    """Measure each attempt in the original run's UTC creation week."""
    seen = set()
    for run in runs(
        datetime.combine(start, time.min, timezone.utc),
        datetime.combine(end, time.min, timezone.utc),
    ):
        identifier = run["id"]
        if type(identifier) is not int or identifier in seen:
            raise ValueError("Invalid or duplicate GitHub Actions run ID")
        seen.add(identifier)
        name = run["name"]
        fmt = "%Y-%m-%dT%H:%M:%SZ"
        created = datetime.strptime(run["created_at"], fmt)
        if (
            not isinstance(name, str)
            or not name.strip()
            or not start <= created.date() < end
        ):
            raise ValueError(f"Invalid GitHub Actions run {identifier}")
        for attempt in attempts(run):
            # GitHub can retain a queued run for weeks. Do not charge it zero
            # seconds or treat all the time since submission as execution.
            if attempt["status"] != "completed":
                yield created.date(), name, None
                continue
            started = datetime.strptime(attempt["run_started_at"], fmt)
            stopped = datetime.strptime(attempt["updated_at"], fmt)
            if not created <= started <= stopped:
                raise ValueError(f"Invalid GitHub Actions timing for {identifier}")
            seconds = int((stopped - started).total_seconds())
            yield created.date(), name, seconds
