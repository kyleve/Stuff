# Tool test discovery and execution

Run `python3 -m Tools.Testing.tool_tests --list` for case identities, groups, languages and source paths. Use `--group NAME` to run a complete group. [Testing commands](../../README.md#testing) describe language filters and individual cases.

The hosted verifier uses [discover and run](Sources/tool_tests.py) with the same group inventory. The Ruby adapter records class and method names from each source before loading the next.
