# Signing policy

Read the [module guide](README.md), [installer rules](../AGENTS.md) and [repository contract](../../../AGENTS.md).

Keep maintenance local and archives read-only.
Enable expired-certificate renewal for local maintenance only. Disable it explicitly for archives.
CI signing uses an isolated runner with an empty profile directory and a dedicated read-only deploy key.
Never include raw `security` output or arguments in failure messages. Guard: `SigningStateTest.test_security_failure_never_reports_arguments_or_output`.
Keep temporary keychain/profile ownership in `signing_state.rb`, including partial-failure cleanup.

Keep the [controller entry point](../signing_workflow.rb) available to deployed validators.
Run one unsigned validator process per pinned controller against the same generated source.
Check both the original two-file descriptors and the combined registry with the current target validator.

Guards include the [preflight](Tests/signing_preflight_test.rb), [workflow](Tests/signing_workflow_test.rb),
[cleanup](Tests/signing_state_test.rb) and [profile](Tests/test_signing_profiles.py) tests.
