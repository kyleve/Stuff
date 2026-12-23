# Required suites

Read the [module guide](README.md) and [repository contract](../../../AGENTS.md).

Keep requirements independent of runner assignments. A group that happens to run for another reason cannot prove a dependency. Check an individual changed path before combining edits, including the case where a wider run would mask a missing reader.

Run the [dependency cases](Tests/test_ci_affected.py) and [comparison checks](../Tests/test_compare_affected.py). Compare both replay modes on the same inputs.
