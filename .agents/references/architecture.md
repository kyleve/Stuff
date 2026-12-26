# Architecture and prework

## Before choosing a design

Once the intended behavior is clear, trace an ordinary change through the current source, tests and callers. Include unchanged code. Compare similar cases where they exist.
What would it take to add the next app, tool or onboarding step? Which decisions would someone have to repeat? Where could two answers drift?

When a change calls for an exception, repeated state or elaborate [test setup](test-design.md#when-setup-overwhelms-the-behavior), ask **what would we still have to handle if we could change the underlying design?**

- **Essential complexity** comes from the requirements. If combining two cases would change behavior, break compatibility or grant unintended authority, keep the distinction explicit where the decision belongs.
- **Accidental complexity** comes from the design. A local workaround can reveal a missing concept, a decision split across callers or an assumption the system has outgrown. Trace the extra steps back to the choice that forces them. Does it still fit today's cases?

In Where, [an App Intent can arrive before the store is ready](../../Apple/Apps/Where/WhereIntents/README.md). Launch and intents used to race to create that store. Giving launch sole responsibility for opening it removed the race and [the reason for a general launch retry](../../Apple/Shared/LifecycleKit/README.md#correctness-points-designed-in-deliberately). Early intents still need to wait and support cancellation.

When the structure makes the change harder, compare extending the current design with removing the cause first. Use the same case to weigh the work, migration risk, guarantees and cost of the next change. Show which decisions or failure paths would disappear. Keep the current design when a new abstraction would just move the complexity.
For substantial work, get an [independent architecture review](../skills/code-review/SKILL.md#independent-review) while the approach can still change.

For example, if every new app needs path exceptions in CI and distribution, try discovering a conventional app from its declared targets. Can a temporary fourth app get the right tests without shared workflow edits? Check that unknown ownership still selects full coverage. Finding an app on disk cannot grant permission to sign it.

## Decide what belongs in the work

- During authorized implementation, clean up directly related code as you go. Isolate meaningful behavior-preserving groundwork in a focused step and verify the existing guarantees before building on it.
- If later work depends on a structural change, make that dependency explicit. Identify work it could eliminate. For a substantial migration or scope expansion outside the request, explain the payoff and risks and get authorization before proceeding.
- Respect exclusions and unresolved product choices. Route separate actionable work through [backlog triage](../skills/todo-triage/SKILL.md) within the task's permissions. Planning and review alone do not authorize cleanup.

## Reassess the result

Revisit a decision as soon as implementation needs an unexpected exception or reveals an assumption that no longer holds. After a major phase and before final handoff, use [independent review](../skills/code-review/SKILL.md#independent-review) and retrace the same case across the resulting source, including earlier deliveries. Would you choose this design now? What remains harder than expected?

Look for duplicated decisions, temporary adapters and safeguards whose original failure is no longer reachable. Check consumers and compatibility before removing anything. Apply the same scope rules, revise dependent work and repeat affected checks. Explain material findings and decisions in the existing plan or handoff. A sound design needs no cleanup phase.
