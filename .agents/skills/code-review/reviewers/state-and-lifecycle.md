# State and lifecycle

Compare the states the workflow permits with those the model can represent. If you have to infer phases from flags, optionals or callback order, recommend an [explicit state machine](../../../../.agents/references/swift-conventions.md#modeling-state). Show how to make invalid states unrepresentable while keeping independent facts separate.

For example, can a delete confirmation appear without a target? Carrying the target in `confirmingDeletion(Item.ID)` lets the view derive visibility from the phase. An unrelated sort preference can still change independently.

Check transitions separately. Who owns each transition and when does that authority end? Look for events with no defined response in the current phase, such as a second confirmation during deletion.

For asynchronous work, pause an operation, replace its owner or restart it for the same entity, then deliver the old completion. Inspect the visible result, persistent writes and cleanup. Could a retiring owner cancel the replacement's work?

Use [mounted view interruptions](../references/repository-checks.md#mounted-views-and-interrupted-transitions) or [launch and reset](../references/repository-checks.md#composition-and-transactions) where applicable. Distinguish a combination the type allows from a bug reachable today. For a bug, give the shortest event sequence that produces it.
