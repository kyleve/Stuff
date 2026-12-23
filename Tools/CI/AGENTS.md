# CI tools

Read the [group guide](README.md), [selection rules](../AGENTS.md#ci-selection) and [repository contract](../../AGENTS.md).

Keep classifier integration tests in `Tools/CI/Tests`, where [CI’s private fixture](Tests/Support/ci_repository.py) supplies the commands needed in a temporary history. Other histories should need only [Git support](../Tests/Support/git_repository.py). Copying CI into every checkout makes unrelated groups depend on the classifier.

Run the [CI group](README.md) and check [CircleCI helpers](../../.circleci/Tests) when provider inputs change.
