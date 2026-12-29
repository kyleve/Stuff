# Test design

Start with the failure a test should catch. Exercise each distinct behavior or compatibility guarantee at the simplest level that can expose that failure.
For every costly dependency, ask what defect would escape if you replaced it with an input value or a fake.

Skip tests solely for generated equality, hashing or ordinary field assignment. Cover custom behavior and persisted or wire-format identity guarantees.

## Where do the cases belong?

Consider a change to how CI verifies native test coverage.

| Boundary | What to exercise | Example |
| --- | --- | --- |
| Unit | Decisions over ordinary values | Given a JUnit report in memory, does a suite with only skipped cases count as covered? |
| Component | Coordination and failure handling | Leave out one worker’s report. Does verification fail even if its shard was empty? |
| Integration | The real dependency's semantics | Convert a result bundle from Xcode. Can the verifier recover the original modules of tests that ran in the shared host? |
| End to end | The public entry point and observable results | Follow a build through both schemes and all workers. Do the reported cases cover the full inventory on this revision? |

Put the combinations where the decision lives. Keep representative cases across boundaries, including failures only the assembled system can reveal.
When moving coverage, identify what each real interaction proved and retain a check for it. A synthetic JUnit file cannot catch a change in Xcode’s result format.

## Which data should a test use?

**Use sample data the test controls by default.** Exercise the real behavior with the smallest example that can expose the defect. Share a fixture when readers need to agree on the same format.

Use real product data only when you can name a failure that a sample would miss. Keep that check separate so a routine product edit cannot break unrelated tests.

For example, InstallerKit renders [fictional apps](../../Tools/InstallerKit/Examples/installer_update_fixtures.py) through the real website to check card layout. A separate [registration test](../../Tools/InstallerKit/Tests/test_installer_apps.py) checks that every icon an app declares exists and is valid, even before the app’s first release.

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
