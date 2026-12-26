# CircleCI client

[circleci_pipeline](Sources/circleci_pipeline.py) reads pipeline, workflow, job and artifact state. Publication controllers pass their expected workflow, job and artifact, plus the credential for that operation. `wait_for_archive` polls the active operation until completion or timeout.

CI evidence and reporting can reuse the identity and artifact URL validators independently of publication.
