# Testing tools

[NativeGraph](NativeGraph/README.md) reads product and test inputs. [Selection](Selection/README.md) maps changes to work. [ToolRunner](ToolRunner/README.md) discovers and executes Python and Ruby cases.

The group also owns [native execution](Sources/test_runner.py), test result reporting and [snapshot sharding](../README.md#snapshot-shard-policy). Use the [public commands](../README.md#testing) for execution, previews and ownership audits. Run the whole group with `python3 -m Tools.Testing.tool_tests --group Testing`.
