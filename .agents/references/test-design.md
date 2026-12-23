# Test design

Start with the failure a test should catch. Exercise each distinct behavior or compatibility guarantee at the simplest level that can expose that failure.
For every costly dependency, ask what defect would escape if you replaced it with an input value or a fake.

Skip tests solely for generated equality, hashing or ordinary field assignment. Cover custom behavior and persisted or wire-format identity guarantees.

## Where do the cases belong?

Consider a change to how CI selects tests for an edit to a shared tool.

| Boundary | What to exercise | Example |
| --- | --- | --- |
| Unit | Decisions over ordinary values | Vary source text and file modes in memory. Which suites consume the tool? |
| Component | Coordination and failure handling | Inject an inventory reader that fails. Does selection widen safely? |
| Integration | The real dependency's semantics | In a temporary Git repository, remove an import in the index and edit the working copy again. Does discovery read the requested tree? |
| End to end | The public entry point and observable results | Run a representative change through the command. Check the selected work, exit status and diagnostics. |

Put the combinations where the decision lives. Keep representative cases across boundaries, including failures only the assembled system can reveal.
When moving coverage, identify what each real interaction proved and retain a check for it. A fake returning the expected inventory cannot catch a broken Git invocation.

## What should the harness control?

[Supply dependencies when assembling the system](api-design.md#who-chooses-the-dependencies). When substituting a dependency, implement its production contract in test support. Keep simulated conditions, fault controls and assertions on the test side of that contract. Do not add cases to production types solely to support a fake.

For example, to test that retrying a post never duplicates a comment, give each device its own connection. Have the harness drop the request or drop the reply after the service saves the comment. The client sees the same connection error either way.
Verify that the interruption happened and the send remains pending. Before the retry, expect no saved comment for a lost request and one for a lost reply.
Let the client retry normally. In both cases, check for one saved comment, a receipt for the original send and no pending send. Checking only the comment count would miss a client that gave up after losing the reply.

For a sync test, control which edits arrive and when. Let the real sync code import and merge them. Check each device against the expected values independently. Both devices can agree after losing an edit.

## When setup overwhelms the behavior

If a fixture reconstructs a workflow through many calls, check [which state the decision actually needs](modeling-state.md#can-a-test-supply-the-facts-directly). Can the test [supply values directly](api-design.md#what-does-the-operation-need)?
For a coordinator that retries a read, use a small deterministic fake whose responses can change. Trigger failures at meaningful events.
Assert outcomes and effects. Check call counts or order only when the behavior requires them, as with a retry limit.

For races, hold the dependency at the relevant event, perform the competing action, then release it. Avoid fixed delays. Await observable conditions and check whether a late result changed state or produced an effect.
For state machines with many branches, consider generating adversarial event sequences with a seed that lets you replay failures.

Keep the applicable [Swift testing constraints](swift-conventions.md#testing), [tool command checks](../../Tools/AGENTS.md#validation) and module requirements. Use [running-tests](../skills/running-tests/SKILL.md) to select and run checks.
