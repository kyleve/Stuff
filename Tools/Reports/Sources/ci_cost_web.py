"""Match a CircleCI web assignment with its worker and GitHub verifier."""

from dataclasses import dataclass

from Tools.CI.Sources import web_evidence
from Tools.Shared.CircleCI.Sources.circleci_pipeline import uuid
from Tools.Reports.Sources.ci_cost_records import REPOSITORY


WORKFLOW = web_evidence.WORKFLOW


@dataclass(frozen=True)
class Web:
    assignment: dict
    seconds: float
    credits: int
    workflow: str
    job: str

    @property
    def comparison(self):
        plan = self.assignment
        return plan["tree"], plan["policy"], tuple(sorted(plan["inventory"]))

    @property
    def full(self):
        return set(self.assignment["inventory"]) == set(self.assignment["expected"])

    @property
    def browsers(self):
        return {
            suite.split(":")[1]
            for suite in self.assignment["expected"]
            if suite.startswith("npm:") and ":test:browser:" in suite
        }


def verified(plan, identity, charges, proofs, timestamp, read):
    """Join setup, worker and GitHub proof to their provider identities."""
    try:
        web_evidence.validate_assignment(plan)
        if plan["repository"] != REPOSITORY or any(
            plan[key] != value for key, value in identity.items()
        ):
            return None

        seconds = credits = 0
        workflow_id = job_id = ""
        if plan["expected"]:
            [(workflow, credits, status)] = charges
            group = workflow["jobs"]
            [job] = group["items"]
            if (
                status != "success"
                or workflow["outcome"] != "succeeded"
                or workflow["name"] != WORKFLOW
                or group["is_truncated"]
                or group["total_count"] != 1
                or job["name"] != web_evidence.JOB
                or job["outcome"] != "succeeded"
            ):
                return None
            seconds = (
                timestamp(job["ended_at"]) - timestamp(job["started_at"])
            ).total_seconds()
            if seconds < 0:
                return None
            workflow_id, job_id = uuid(workflow["id"]), uuid(job["id"])
            record = read(job_id, ("web.json",)).get("web.json", {})
            web_evidence.validate_worker(plan, record, workflow_id, job_id)
        elif charges:
            return None

        if identity["pr"]:
            # The Actions reader has checked the run, attempt and PR merge
            # markers against GitHub. Require that exact CircleCI handoff.
            [proof] = [
                item
                for item in proofs
                if item.get("pipeline_id") == identity["pipeline_id"]
            ]
            web_evidence.validate_verification(
                plan, proof, proof["run"], proof["attempt"], workflow_id, job_id
            )
        return Web(plan, seconds, credits, workflow_id, job_id)
    except (AttributeError, KeyError, TypeError, ValueError):
        return None
