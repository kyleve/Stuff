# Tool test discovery and execution

Read the [module guide](README.md) and [repository contract](../../../AGENTS.md).

The Python and Ruby loaders may only load files selected by discovery. Keep their dynamic loads covered by the [consumer checks](../../CI/Sources/tool_consumers.py) and [Ruby import guard](../../CI/Sources/ci_test_boundaries.rb). Missing files in a sparse checkout must fail discovery.

Exercise [list and execution failures](Tests/test_tool_tests.py) and [hosted observation](../../CI/Tests/test_ci_observation.py).
