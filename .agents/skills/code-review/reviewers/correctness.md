# Correctness

Cover the whole diff, including interactions between changes assigned to other reviewers. Pick an existing caller and follow its inputs to the result and any durable effects. When a step fails or returns incomplete data, can the caller still [choose the right recovery](../../../../.agents/references/api-design.md#who-can-recover)? Compare behavior before and after the change.

Check the other side of a changed contract. Can an older reader consume a new write? Can a retry repeat a side effect that already succeeded? Use the relevant [compatibility](../references/repository-checks.md#dates-and-persisted-data) or [publication](../references/repository-checks.md#tools-and-publication) examples.

For a suspected regression, show the reachable input, expected outcome and first point where actual behavior diverges.
