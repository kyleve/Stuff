# Test design

Pick a plausible broken implementation. Which assertion would fail? For example, a selector that always runs every suite can pass a test that only checks whether one required suite ran. Check the expected omissions as well when selection is part of the contract.

Trace the [test boundaries](../../../../.agents/references/test-design.md). What would a fake hide? What does repeating a real process for every case establish? If cases can move, name the integration check that still proves the real interaction.

When a [harness controls an event](../../../../.agents/references/test-design.md#what-should-the-harness-control), trace it through the consumer. Does the same code handle the real event? Could the harness produce the expected result even if the production behavior were broken?

For injected failures, identify the event a [call count](../references/repository-checks.md#ordinary-path) stands for. Could an unrelated retry move the failure to another operation while the test stays green?
