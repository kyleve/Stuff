# State and lifecycle

Reconstruct the [valid states and transitions](../../../../.agents/references/swift-conventions.md#modeling-state) from flags, callbacks and stored values. Who owns each transition and when does that authority end?

Pause an operation, replace its owner or restart it for the same entity, then deliver the old completion. Inspect the visible result, persistent writes and cleanup. Could a retiring owner cancel the replacement's work?

Use [mounted view interruptions](../references/repository-checks.md#mounted-views-and-interrupted-transitions) or [launch and reset](../references/repository-checks.md#composition-and-transactions) where applicable. Give the shortest event sequence that reaches an invalid state or effect.
