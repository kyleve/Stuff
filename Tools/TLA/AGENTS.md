# TLA+ checking

Read the [module guide](README.md) and [repository contract](../../AGENTS.md).

Keep the checker inputs in [model selection](Manifest/Sources/tla_selection.py) current when changing the runner or launcher. They must select all concerns, including checks expected to fail.

Run `python3 -m Tools.Testing.tool_tests --group TLA` for offline checks. The [command fixture](Tests/tla_check_command_test.rb) runs both Python modules with a simulated Java process.
