# Test design

Start with the failure a test should catch. Exercise each distinct behavior or compatibility guarantee at the simplest level that can expose that failure.
For every costly dependency, ask what defect would escape if you replaced it with an input value or a fake.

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

## When setup overwhelms the behavior

If a fixture reconstructs a workflow through many calls, check [which state the decision actually needs](modeling-state.md#can-a-test-supply-the-facts-directly). A classifier can accept files directly. A coordinator that retries a read needs a dependency whose responses can change.
Use a small deterministic fake at that boundary. Match the production contract and trigger failures at meaningful events. Assert outcomes and effects. Check call counts or order only when the behavior requires them, as with a retry limit.

For races, hold the dependency at the relevant event, perform the competing action, then release it. Avoid fixed delays. Await observable conditions and check whether a late result changed state or produced an effect.

Keep the applicable [Swift testing constraints](swift-conventions.md#testing), [tool command checks](../../Tools/AGENTS.md#validation) and module requirements. Use [running-tests](../skills/running-tests/SKILL.md) to select and run checks.
