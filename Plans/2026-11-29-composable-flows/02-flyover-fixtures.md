# 02 — Show possible transitions and demonstrate selected paths in Flyover

**Status** — outline. Depends on [01 — Compare three Swift flow APIs](01-compare-flow-apis.md). The proposed DEBUG prototype evaluates R4 using the declaration, typed child outputs, entry guards and scoped dependencies assessed under [R1–R3](README.md).

## What the reader can inspect

List the source, action, guard and destination of each declared transition before running a fixture. A reader can select a demonstrated transition and see the action and the two screens it connected. Reading the list invokes no effects. A possible transition without a completed demonstration stays visible.

Use these two branches of [Continue from theme](../../Where/WhereUI/Sources/Onboarding/OnboardingFlowModel.swift). Start each fixture at its own onboarding gate, with fresh in-memory dependencies and a fixed clock. Follow the same actions the screen sends.

| Fixture | Actions and expected witness |
| --- | --- |
| Ordinary setup | Advance through the intro, then Continue from theme. Show Theme → Region picker. Send Next with an empty draft and show the rejected guard. The picker stays visible and the rejection adds no traversal to Customize. |
| Restore | Open a synthetic ZIP from the intro, choose Merge, then Continue from theme. Show Theme → Recording. The picker is skipped. The fixture can stop here, before import or permission requests. |

Record both the logical destination and the resolved visible leaf. For `themeToRegions` the edge targets the composite `regions`; its declared entry resolves to `regions.pick`. Match on schema version, stable edge ID and logical endpoints, then check the leaf against that entry. The picker matches; an unexpected editor leaf fails even though it belongs to the same composite. The restore edge targets the recording leaf directly. A partial run demonstrates only its completed transitions. Report an unknown edge or incompatible schema as unmatched evidence. Apply this check with both a deliberately mismatched record and a truncated run.

## Repository seams and verification

Use the [isolated onboarding runner](../../Where/WhereUI/Sources/Developer/DeveloperOnboardingModel.swift) and its [backup fixture](../../Where/WhereUI/Tests/DeveloperOnboardingModelTests.swift). Reuse the trial’s pinned declaration and fixtures in a developer-only host. Translate fixture actions through the isolated onboarding model and compare its observed screen changes with the declared targets. A mismatch is visible evidence of drift. Prototype a focused transition list in native Flyover through [Where’s DEBUG adapter](../../Where/WhereUI/Sources/Developer/Flyover/WhereFlyoverData.swift). Both theme branches replace content in place. Preserve that meaning alongside the atlas’s existing [push and modal relationships](../../Shared/Flyover/Sources/FlyoverTransition.swift). Scope ends at the native prototype.

**Refinement and resume** — after plan 01 records a viable API and the maintainer selects it for the demonstration, use the pinned trial’s declaration and fixture results to choose the adapter shape and write executable acceptance checks. Add focused assertions to `WhereFlyoverCatalogTests` and run `./test --only WhereUITests/WhereFlyoverCatalogTests --only WhereUITests/DeveloperOnboardingModelTests`. Record the witnessed edges, guard rejection, unmatched evidence and a native rendering before deciding whether to retain the prototype. Execution awaits authorization.
