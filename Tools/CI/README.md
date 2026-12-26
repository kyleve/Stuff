# CI tools

[Classification](Sources/ci_changes.py) chooses the work for a change. [Suite assignment](Sources/ci_suites.py) maps that work to the existing jobs. [Observation](Sources/ci_observation.py) records what ran.

Use `./test --explain PATH --json` to inspect current selection. [Required suites](Requirements/README.md) gives an independent answer for comparison. [The tooling guide](../README.md#comparing-affected-suites) covers the two commands.

Run `mise exec -- python3 -B -m Tools.Testing.tool_tests --group CI`. The group covers the comparison, active selection and provider contracts.
