"""Verify the web suites for this Actions attempt using public CircleCI reads."""

from datetime import datetime, timedelta, timezone
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time
from urllib.error import HTTPError, URLError
from urllib.request import build_opener

from Tools.CI import web_evidence as web
from Tools.CI.ci_native_evidence import public_circleci_get, status_second
from Tools.circleci_pipeline import ArtifactRedirects, artifact_url, uuid
from Tools.repository import repository_root


def _unique(entries):
    result = dict(entries)
    if len(result) != len(entries):
        raise ValueError("Duplicate web record field")
    return result


def read_artifact(url):
    # Never send the Actions token to a worker-controlled URL. Job artifacts
    # redirect to object storage and can include arbitrary bytes.
    with build_opener(ArtifactRedirects).open(artifact_url(url), timeout=10) as stream:
        limit = 256 * 1024
        data = stream.read(limit + 1)
        if len(data) > limit:
            raise ValueError("Oversized web record")
        return json.loads(data, object_pairs_hook=_unique)


def _artifact(get, download, job, project, filename):
    number = job["job_number"]
    if job["project_slug"] != project or type(number) is not int or number <= 0:
        raise ValueError("Invalid artifact owner")
    page = get(f"project/{project}/{number}/artifacts")
    matches = [
        item
        for item in web.provider_items(page)
        if item["path"] == f"comparison/{filename}"
    ]
    if not matches:
        raise web.Pending("Missing web artifact")
    [entry] = matches
    return download(entry["url"])


def pipeline_project(get, pipeline, repository, event, revision, base, pr, merge):
    values = get(f"pipeline/{uuid(pipeline)}/values")
    url = f"https://github.com/{repository}"
    expected = {
        "pipeline.id": pipeline,
        "pipeline.project.git_url": url,
        "pipeline.git.repo_url": url,
        "pipeline.git.revision": revision,
        "pipeline.config.repository.url": url,
        "pipeline.config.file_path": ".circleci/config.yml",
        "pipeline.config.sha": revision,
        "pipeline.event.name": event,
    }
    if event == "pull_request":
        expected.update(
            {
                "pipeline.event.github.pull_request.base.ref": merge.base_ref
                if merge
                else "main",
                "pipeline.event.github.pull_request.base.sha": base,
                "pipeline.event.github.pull_request.head.sha": revision,
                "pipeline.event.github.pull_request.number": int(pr),
            }
        )
        if merge and merge.base_ref != "main":
            expected["pipeline.event.context.stack.base.ref"] = "main"
    elif event == "push":
        expected["pipeline.git.branch"] = "main"
        expected["pipeline.config.ref"] = "refs/heads/main"
    elif event == "api":
        expected["pipeline.parameters.manual_full_gate"] = "true"
    else:
        raise ValueError("Unsupported web trigger")
    project = values["pipeline.project.slug"]
    if not re.fullmatch(r"circleci/[A-Za-z0-9_-]+/[A-Za-z0-9_-]+", project) or any(
        values.get(k) != v for k, v in expected.items()
    ):
        raise ValueError("CircleCI trigger or revision mismatch")
    return project


def _workflow(items, *, setup=False):
    rows = [
        item
        for item in items
        if (item.get("tag") == "setup" if setup else item.get("name") == web.WORKFLOW)
    ]
    if not rows:
        raise web.Pending("Workflow not yet visible")
    [row] = rows
    return uuid(row["id"])


def _only_job(page):
    items = web.provider_items(page)
    if not items:
        raise web.Pending("Job not yet visible")
    [job] = items
    return job


def verify_pipeline(
    *,
    preview,
    repository,
    event,
    base,
    revision,
    tree,
    pr,
    pipeline,
    workflows,
    run,
    attempt,
    get=public_circleci_get,
    download=read_artifact,
    status_ids=None,
    merge=None,
):
    """Recompute the required assignment for fresh validation and prior PR reuse."""
    project = pipeline_project(
        get, pipeline, repository, event, revision, base, pr, merge
    )
    items = web.provider_items(workflows)
    initial = _workflow(items, setup=True)
    selectors = get(f"workflow/{initial}/job")
    selector = _only_job(selectors)
    if status_ids is not None and (initial, selector["id"]) != status_ids:
        raise ValueError("A different setup posted the commit status")
    expected = web.assignment(
        preview,
        repository=repository,
        event=event,
        pr=str(pr),
        base=base,
        revision=revision,
        tree=tree,
        config=revision,
        policy="ownership-v1",
        pipeline_id=pipeline,
        setup_job_id=selector["id"],
        merge=merge,
    )
    setup = _artifact(get, download, selector, project, "web-assignment.json")
    jobs = worker = None
    if expected["expected"]:
        workflow = _workflow(items)
        jobs = get(f"workflow/{workflow}/job")
        job = _only_job(jobs)
        worker = _artifact(get, download, job, project, "web.json")
    return web.verify_attempt(
        expected,
        setup,
        workflows=workflows,
        setup_jobs=selectors,
        jobs=jobs,
        worker=worker,
        run=str(run),
        attempt=str(attempt),
    )


def _wait(operation, deadline, clock, sleep):
    failures = 0
    while True:
        try:
            return operation()
        except web.Pending:
            failures = 0
        except (URLError, ConnectionError, TimeoutError) as error:
            category = type(error).__name__
            if isinstance(error, HTTPError):
                error.close()
                if error.code not in (404, 429, 500, 502, 503, 504):
                    raise
                category = f"HTTP {error.code}"
            failures += 1
            if failures > 3:
                raise
            print(f"Retrying provider read ({category}).", file=sys.stderr)
        remaining = deadline - clock()
        if remaining <= 0:
            raise TimeoutError("Timed out waiting for CircleCI evidence")
        sleep(min(15, remaining))


def _paired_native(items, pipeline, name, pinned):
    if any(row.get("pipeline_id") != pipeline for row in items):
        raise ValueError("Mixed CircleCI pipelines")
    if len({row["id"] for row in items}) != len(items):
        raise ValueError("Repeated CircleCI workflow ID")
    matches = [row for row in items if row.get("name") == name]
    if not matches and pinned is None:
        return None
    if len(matches) != 1 or matches[0].get("tag") == "setup":
        raise ValueError("Missing or ambiguous native workflow")
    current = uuid(matches[0]["id"])
    if current != matches[0]["id"] or (pinned is not None and current != pinned):
        raise ValueError("Native workflow changed during verification")
    return current


def _check_web_status(get, items, required):
    initial = _workflow(items, setup=True)
    for row in items:
        if row["id"] != initial and row.get("name") != web.WORKFLOW:
            continue
        if row["status"] in ("running", "on_hold", "queued"):
            raise web.Pending("Workflow still running")
        if row["status"] != "success":
            identifier = uuid(row["id"])
            url = f"https://app.circleci.com/workflow/{identifier}"
            print(f"Failed workflow {url}", file=sys.stderr)
            try:
                job = _only_job(get(f"workflow/{identifier}/job"))
                print(
                    f"Logs and artifacts {url}/job/{uuid(job['id'])}", file=sys.stderr
                )
            except HTTPError as error:
                error.close()
            except (OSError, ValueError, TypeError, KeyError):
                # Missing diagnostics cannot turn a terminal failure into a retry.
                pass
            raise ValueError("Failed CircleCI workflow")
    if required:
        _workflow(items)


def _since(env, github, revision):
    run = env["GITHUB_RUN_ID"]
    attempt = env["GITHUB_RUN_ATTEMPT"]
    result = github(f"actions/runs/{run}/attempts/{attempt}")
    if (
        result["id"] != int(run)
        or result["run_attempt"] != int(attempt)
        or result["head_sha"] != revision
        or result["event"] != env["GITHUB_EVENT_NAME"]
        or result["repository"]["full_name"] != env["GITHUB_REPOSITORY"]
    ):
        raise ValueError("Wrong GitHub attempt")
    if attempt != "1":
        return result["run_started_at"]
    # CircleCI and Actions start independently. A pending setup can precede
    # this run's creation, but must belong to the same GitHub event window.
    since = status_second(result["created_at"])
    if env.get("GITHUB_EVENT_PATH") and result["event"] in ("pull_request", "push"):
        payload = json.loads(Path(env["GITHUB_EVENT_PATH"]).read_text())
        if result["event"] == "pull_request":
            fired = status_second(payload["pull_request"]["updated_at"])
        else:
            pushed = payload["repository"].get("pushed_at")
            if pushed is None:
                return since.isoformat()
            fired = (
                datetime.fromtimestamp(pushed, timezone.utc)
                if type(pushed) is int
                else status_second(pushed)
            )
        if timedelta(0) < since - fired < timedelta(minutes=1):
            since = fired
    return since.isoformat()


def verify(
    root,
    env,
    github,
    web_plan,
    *,
    get=public_circleci_get,
    download=read_artifact,
    clock=time.monotonic,
    sleep=time.sleep,
):
    # The worker has 30 minutes. Share another 10 across queueing, startup
    # and provider delays, leaving time for the Actions artifact upload.
    deadline = clock() + 2400

    def wait(operation, seconds=180):
        return _wait(operation, min(deadline, clock() + seconds), clock, sleep)

    event = env["GITHUB_EVENT_NAME"]
    repository = env["GITHUB_REPOSITORY"]
    revision = env["CI_HEAD_SHA"]
    base = env["CI_BASE_SHA"] if event == "pull_request" else ""
    pr = env["CI_PR_NUMBER"] if event == "pull_request" else ""
    checkout = subprocess.check_output(
        ["git", "rev-parse", "HEAD"], cwd=root, text=True, timeout=10
    ).strip()
    if checkout != env["GITHUB_SHA"] or (event == "pull_request" and not base):
        raise ValueError("Wrong web checkout")
    merge = None
    if event == "pull_request":
        merge = web.pull_merge(
            root,
            checkout,
            pr=pr,
            base_ref=env["CI_BASE_REF"],
            base=base,
            revision=revision,
            trunk=env["CI_STACK_BASE_SHA"],
        )
        tree = merge.tree
    else:
        tree = web.checkout_tree(root, checkout, revision, base)
    print("Matching the GitHub run and checkout to a CircleCI setup.", flush=True)
    since = wait(lambda: _since(env, github, revision))
    status_ids = None
    selection = env.get("CI_SELECTION") or "full"

    triggers = {}

    def includes(workflow):
        # Installer, daily and API jobs can post the same status on main while
        # CI runs. Exclude them only after checking their immutable trigger.
        if workflow not in triggers:
            if len(triggers) >= 8:
                raise ValueError("Too many setup workflows")
            source = get(f"workflow/{workflow}")
            if source["id"] != workflow or source.get("tag") != "setup":
                raise ValueError("Commit status points to a different workflow")
            key = uuid(source["pipeline_id"])
            values = get(f"pipeline/{key}/values")
            if (
                values.get("pipeline.id") != key
                or values.get("pipeline.git.revision") != revision
                or values.get("pipeline.git.repo_url")
                != f"https://github.com/{repository}"
            ):
                raise ValueError("Unrelated setup workflow")
            triggers[workflow] = (key, values["pipeline.event.name"])
        return triggers[workflow][1] not in {"api", "schedule"}

    def setup_status():
        return web.fresh_setup(
            github(f"commits/{revision}/statuses?per_page=100"),
            since,
            includes=includes,
        )

    if event in ("pull_request", "push"):
        status_ids = wait(setup_status)
        pipeline = triggers[status_ids[0]][0]
    elif event in ("schedule", "workflow_dispatch"):
        # A manual full gate is launched on CircleCI first. Nightly receives
        # the controller's pipeline directly, without starting another one.
        pipeline = uuid(env["CI_PIPELINE_ID"])
        start = status_second(since)
        if event == "workflow_dispatch" and env["GITHUB_RUN_ATTEMPT"] == "1":
            start -= timedelta(hours=1)
        source = wait(lambda: get(f"pipeline/{pipeline}"))
        if source["id"] != pipeline or status_second(source["created_at"]) < start:
            raise ValueError("Stale manual pipeline")
        event = "api"
        selection = "full"
    else:
        raise ValueError("Unsupported GitHub trigger")
    print(f"Verifying https://app.circleci.com/pipeline/{pipeline}", flush=True)
    preview = web_plan(
        root, base=base, revision=revision, checkout=checkout, selection=selection
    )
    jobs = json.loads((root / "Tools/CI/ci-validation-jobs.json").read_text())
    native_name = jobs["circleci"]["workflow"]
    if not native_name or native_name == web.WORKFLOW:
        raise ValueError("Invalid native workflow name")
    native_id = None
    discovery_deadline = clock() + 180

    def ready():
        # Pin iOS as soon as continuation exposes it, including while the web
        # worker runs. The separate iOS checks own its eventual outcome.
        nonlocal native_id
        workflows = get(f"pipeline/{pipeline}/workflow")
        items = web.provider_items(workflows)
        native_id = _paired_native(items, pipeline, native_name, native_id)
        if native_id is None and clock() >= discovery_deadline:
            raise ValueError("Missing native workflow")
        _check_web_status(get, items, bool(preview["assigned"]))
        if native_id is None:
            raise web.Pending("Native workflow not yet visible")
        return workflows

    workflows = wait(ready, 2400)
    print(
        "Checking the public assignment and results against the checkout.", flush=True
    )
    record = wait(
        lambda: verify_pipeline(
            preview=preview,
            repository=repository,
            event=event,
            base=base,
            revision=revision,
            tree=tree,
            pr=pr,
            pipeline=pipeline,
            workflows=workflows,
            run=env["GITHUB_RUN_ID"],
            attempt=env["GITHUB_RUN_ATTEMPT"],
            get=get,
            download=download,
            status_ids=status_ids,
            merge=merge,
        )
    )
    # Success from an earlier attempt can arrive while a retry is running.
    if status_ids is not None and wait(setup_status) != status_ids:
        raise ValueError("Setup changed during verification")
    final = web.provider_items(wait(ready))
    if {row["id"] for row in final if row.get("name") == web.WORKFLOW} != (
        {record["workflow_id"]} if record["workflow_id"] else set()
    ) or _workflow(final, setup=True) != _workflow(
        web.provider_items(workflows), setup=True
    ):
        raise ValueError("CircleCI changed during verification")
    return record


def main():
    from Tools.CI.ci_merge_validation import github_reader
    from Tools.CI.ci_routing import web_plan

    try:
        env = os.environ
        github = github_reader(env["GITHUB_REPOSITORY"], env.get("GH_TOKEN"))
        result = verify(repository_root(__file__), env, github, web_plan)
        with Path(env["CI_WEB_VERIFICATION"]).open("x") as output:
            json.dump(result, output)
        with Path(env["GITHUB_OUTPUT"]).open("a") as output:
            print(f"pipeline_id={result['pipeline_id']}", file=output)
        if result["job_id"]:
            print(
                f"Verified https://app.circleci.com/workflow/{result['workflow_id']}/job/{result['job_id']}"
            )
        else:
            print("Verified an empty CircleCI web assignment.")
        return 0
    except Exception as error:
        # API errors can contain authorization headers or signed artifact URLs.
        reason = type(error).__name__
        if isinstance(error, HTTPError):
            error.close()
            reason = f"HTTP {error.code}"
        print(f"Could not verify the CircleCI web attempt ({reason}).", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
