# Simplicity

Pick a branch, wrapper, flag or fallback and walk through what would happen if it disappeared. For each safeguard, including one you propose, identify the reachable failure it prevents and [what makes that failure possible](../../../../.agents/references/architecture.md#before-choosing-a-design). Could changing the model or the owner rule it out? Check supported inputs and compatibility before recommending deletion.

Compare the same ordinary case and failure path with a concrete simpler alternative. Which decisions would a reader still have to keep in mind? A longer implementation with a concrete type or a [named view with explicit inputs](../references/repository-checks.md#ui-structure-and-broadway) can be easier to follow.

Could a function taking [ordinary values](../../../../.agents/references/api-design.md#what-does-the-operation-need) replace a dependency? Check whether the operation needs fresh observations along the way. Show what becomes unnecessary and which behavior the alternative would give up.
