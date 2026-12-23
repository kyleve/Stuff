# Simplicity

Pick a branch, wrapper, flag or fallback and walk through what would happen if it disappeared. Which reachable failure justifies each safeguard, including one you propose? Check supported inputs and compatibility before recommending deletion.

Compare the same ordinary case and failure path with a concrete simpler alternative. Which decisions would a reader still have to keep in mind? A longer implementation with a concrete type or a [named view with explicit inputs](../references/repository-checks.md#ui-structure-and-broadway) can be easier to follow.

Show what becomes unnecessary. Identify any behavior the alternative would give up.
