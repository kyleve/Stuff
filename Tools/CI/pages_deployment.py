"""Check the preceding Pages submission while holding the workflow's deployment queue."""

import json
import os
import re
import subprocess
import sys


TERMINAL = {
    "succeed",
    "deployment_failed",
    "deployment_perms_error",
    "deployment_content_failed",
    "deployment_cancelled",
    "deployment_lost",
}


def _get(path: str):
    try:
        data = subprocess.check_output(
            ["gh", "api", f"repos/{os.environ['GITHUB_REPOSITORY']}/{path}"],
            stderr=subprocess.PIPE,
        )
    except subprocess.CalledProcessError as error:
        if (
            path.startswith("pages/deployments/")
            and json.loads(error.output).get("status") == "404"
        ):
            return {"status": "not_found"}
        raise
    return json.loads(data)


def _earlier_jobs(get, run: int, attempt: int):
    # Deployment order follows admission to the environment, including reruns
    # of older workflow numbers. A later run number can contain an older build.
    current_seen = False
    for page in range(1, 11):
        deployments = get(
            f"deployments?environment=github-pages&per_page=100&page={page}"
        )
        if not isinstance(deployments, list):
            raise ValueError("Incomplete Pages deployment history")
        for deployment in deployments:
            statuses = get(f"deployments/{deployment['id']}/statuses")
            match = re.search(
                r"/actions/runs/([0-9]+)/job/([0-9]+)$", statuses[0]["log_url"]
            )
            if not match:
                raise ValueError("Cannot identify the Pages job")
            run_id, job_id = match.groups()
            job = get(f"actions/jobs/{job_id}")
            if (
                job["id"] != int(job_id)
                or job["run_id"] != int(run_id)
                or job["head_sha"] != deployment["sha"]
                or job["name"] != "deploy"
                or job["workflow_name"] != "App Install Site"
                or job["head_branch"] != "main"
            ):
                raise ValueError("Unexpected Pages job identity")
            if (job["run_id"], job["run_attempt"]) == (run, attempt):
                current_seen = True
                continue
            if not current_seen or job["status"] != "completed":
                raise ValueError("Cannot establish the order of Pages submissions")
            yield job
        if len(deployments) < 100 and current_seen:
            return
    raise ValueError("Cannot establish the preceding Pages submission")


def check_previous(get, run: int, attempt: int, resolved_jobs: str) -> None:
    confirmed = {job.strip() for job in resolved_jobs.split(",")}
    for job in _earlier_jobs(get, run, attempt):
        identifier = str(job["id"])
        steps = [step for step in job["steps"] if step["name"] == "Deploy install site"]
        if len(steps) == 1:
            if steps[0]["conclusion"] == "skipped":
                continue
            if steps[0]["conclusion"] == "success":
                return
        # deploy-pages v4 uses the workflow SHA as its version. The API may
        # return a prior attempt's status for that SHA after a lost reply.
        status = get(f"pages/deployments/{job['head_sha']}")["status"]
        if status in ("", "not_found"):
            # A job can fail before the POST. Absence alone proves nothing.
            if f"unsent-{identifier}" not in confirmed:
                raise ValueError(
                    f"Check interrupted Pages job {identifier}. Only after verifying it never "
                    f"submitted, start App Install Site on main with unsent-{identifier}."
                )
        elif status not in TERMINAL or confirmed.isdisjoint(
            {identifier, f"unsent-{identifier}"}
        ):
            raise ValueError(
                f"Check interrupted Pages job {identifier}. After resolving it in Pages, "
                "start App Install Site on main with that resolved job ID."
            )
        # A job that died during setup may never have checked an earlier
        # submission. Walk back to the last known successful deployment.


def main() -> int:
    try:
        check_previous(
            _get,
            int(os.environ["GITHUB_RUN_ID"]),
            int(os.environ["GITHUB_RUN_ATTEMPT"]),
            os.environ.get("RESOLVED_PAGES_JOBS", ""),
        )
    except ValueError as error:
        print(f"::error::{error}", file=sys.stderr)
        return 1
    except (
        AttributeError,
        KeyError,
        IndexError,
        TypeError,
        OSError,
        subprocess.CalledProcessError,
    ):
        print(
            "::error::Unable to verify the previous Pages deployment. Check Pages before starting a fresh build.",
            file=sys.stderr,
        )
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
