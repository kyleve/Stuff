"""Offline CircleCI responses for a workflow, job and artifact chosen by the caller."""

PROJECT = "circleci/fixture/project"
PIPELINE = "11111111-1111-4111-8111-111111111111"
WORKFLOW = "22222222-2222-4222-8222-222222222222"
DEFINITION = "33333333-3333-4333-8333-333333333333"
ARTIFACT_URL = "https://output.circle-artifacts.com/fixture/artifact"


class CircleCIServer:
    def __init__(self, *, workflow, job, artifact):
        self.requests = []
        self.pipeline = {
            "id": PIPELINE,
            "project_slug": PROJECT,
            "state": "created",
            "errors": [],
        }
        self.workflows = [
            {
                "id": WORKFLOW,
                "project_slug": PROJECT,
                "pipeline_id": PIPELINE,
                "name": workflow,
                "status": "success",
            },
            {
                "id": "44444444-4444-4444-8444-444444444444",
                "project_slug": PROJECT,
                "pipeline_id": PIPELINE,
                "name": "Prepare workflow",
                "status": "success",
            },
        ]
        self.jobs = [{"name": job, "status": "success", "job_number": 7}]
        self.artifacts = [{"path": artifact, "url": ARTIFACT_URL}]

    def __call__(self, request):
        self.requests.append(request)
        path = request.full_url.removeprefix("https://circleci.com/api/v2/")
        if path == f"project/{PROJECT}/pipeline/run" and request.method == "POST":
            return {"id": PIPELINE}
        if path == f"pipeline/{PIPELINE}":
            return self.pipeline
        if path == f"pipeline/{PIPELINE}/workflow":
            return {"items": self.workflows}
        if path == f"workflow/{WORKFLOW}/job":
            return {"items": self.jobs}
        if path == f"project/{PROJECT}/7/artifacts":
            return {"items": self.artifacts}
        raise AssertionError(f"Unexpected CircleCI request: {request.method} {path}")
