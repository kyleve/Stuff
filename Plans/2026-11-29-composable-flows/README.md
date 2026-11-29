# Composable screen flows, starting with onboarding

A reviewer should be able to open `OnboardingFlow.swift` and answer three questions: which screen can appear next, which input admits it, and what happens when its child finishes? Flyover should be able to read the same declaration, list the possible transitions, and demonstrate selected transitions using fixtures. The sketches compare a Swift enum reducer, a typed transition table, and a coordinator composed from child workflows. **Try the transition table first.** Its rows can supply both the live handoff and the Flyover description. That advantage depends on whether Swift can keep the declaration short and reject mismatched inputs. [Side-by-side Swift APIs](api-sketches.md) · [Optional macro and expansion](macros.md)

## Planning checkpoint

November 29, 2026 · planning · based on [onboarding PR #418](https://github.com/kyleve/Stuff/pull/418) at `4a628aa5e`. The maintainer requested research, several API sketches and a plan PR stacked on onboarding. They selected possible transitions plus fixture-backed demonstrations for Flyover, and asked to consider optional Swift macros. The route inventory, pattern research and drafts are complete. Stage: review handoff. The series received an independent review against the parent revision. The next decision is whether to authorize experiment 01. Plan 02 awaits its result and a maintainer selection. [Linear STU-353](https://linear.app/kve/issue/STU-353) · [Related composition ownership work, STU-335](https://linear.app/kve/issue/STU-335)

## Stories and requirements

| Story | Requirement | Where to judge it |
| --- | --- | --- |
| S1 · An onboarding maintainer can trace or change a route in one file. | R1 · Compose named flows from leaves and other flows. Each exposes typed input and output. A parent owns the destination for a child's output. | [Three declarations](api-sketches.md) and [01](01-compare-flow-apis.md) |
| S2 · A child gets the facts, draft and services its host intended, including in developer preview. | R2 · Declare entry checks over passed data, project context downward, and inject narrowly scoped dependencies. A rejected entry keeps a defined screen visible. | [API contract](api-sketches.md#the-common-contract) and [01](01-compare-flow-apis.md) |
| S3 · Someone restoring, going Back, or closing a preview can continue or exit safely. | R3 · Preserve the current route, draft ownership, cancellation and irreversible import boundary. Keep lifecycle admission and completion authoritative. | [Acceptance traces](01-compare-flow-apis.md#acceptance-traces) |
| S4 · A Flyover reader can distinguish a declared possibility from a route that ran. | R4 · Enumerate named source, trigger, guard and possible destination without executing the flow. Demonstrate selected edges using isolated fixtures that send real actions. | [01](01-compare-flow-apis.md) and [02](02-flyover-fixtures.md) |

**Scope.** X1 keeps the current screens, copy, gestures and durable behavior intact. X2 leaves framework adoption, production migration and package boundaries to a later decision. X3 limits Flyover to a transition inventory and selected demonstrations. Automatic exploration of every path, session replay, a persisted navigation stack and changes to the web export schema are outside this series. X4 keeps macros optional. Handwritten Swift must express every behavior.

## What the declaration has to explain

This is the existing successful onboarding path, including two alternative entries. Each box is a user-visible step or an existing owner. The edge labels are user actions or domain outcomes. The diagram omits progress, errors and the editor's per-region loop; those appear below. [Current flow model](../../Where/WhereUI/Sources/Onboarding/OnboardingFlowModel.swift) · [Current screen routing](../../Where/WhereUI/Sources/Onboarding/OnboardingView.swift) · [Launch admission](../../Where/WhereUI/Sources/Launch/WhereLaunchSteps.swift)

```mermaid
flowchart TD
    Gate["Launch admits onboarding"] -->|Fresh install| Intro["Intro pager"]
    Gate -->|Previously onboarded, device unconfirmed| Recording["Confirm recording"]
    Intro -->|Continue on Privacy| Theme["Theme"]
    Intro -->|Select backup and strategy| Theme
    Theme -->|Ordinary setup| Pick["Pick regions"]
    Theme -->|Prepared restore| Recording
    Pick -->|Next with selection| Edit["Customize selected regions"]
    Edit -->|Back from first| Pick
    Edit -->|Done on last| Recording
    Recording -->|Finish succeeds| Welcome["Welcome cover and launch handoff"]
    Intro -->|Demo activates| Welcome
```

- **A page is a valid leaf; a group of pages can be a child.** Welcome, Automatic and Privacy are ordered pages. A swipe changes the pager selection directly. Restore and Demo are reachable from all three. The region flow owns the ordered draft, the current edit index, and the loop through the chosen regions. Back on its first editor returns to its picker. Represent these interactions without converting them all to navigation pushes. [Intro pager](../../Where/WhereUI/Sources/Onboarding/OnboardingIntroPages.swift) · [Region editor](../../Where/WhereUI/Sources/Regions/RegionCustomizeView.swift)
- **Entry has a reason and a lifetime.** Test the editor guard before constructing its view or starting work; an empty draft leaves Next disabled and a programmatic Next must also stay put. Device discovery can load or fail after entering the recording screen. If compatibility is revoked mid-flow, the existing process owner retires the scope. It can retire a run even after an entry check succeeded. [Recording choice](../../Where/WhereUI/Sources/Onboarding/OnboardingRecordingChoice.swift) · [Compatibility and launch contract](../../Where/Guidance/launch.md)
- **Back and restart have different consequences.** Keep the draft on local Back. Closing and reopening the developer preview creates a fresh run. On process restart, derive the next entry from existing onboarding, installation and import recovery facts. An archive URL has scoped access; retain one owner and release it on discard or commit. A failure before commit can return to browsing. A postcommit failure preserves recovery evidence and must never offer a second import of that backup as a retry. [Restore ownership](../../Where/WhereUI/Sources/Onboarding/OnboardingRestoreSelection.swift) · [Recovery](../../Where/WhereUI/Sources/Onboarding/OnboardingImportRecoveryModel.swift)
- **A route change can launch asynchronous work.** Accept Finish once, serially commit the transition, and deliver effect outcomes as new events. Key replies to the active visit; invalidate that visit on Close, cancel its task and drain work that owns the scope. Keep the actual write, confirmation, admission and gate completion with their owners. The separate welcome cover waits for a ready destination and visible hold before revealing it. [Operation owner](../../Where/WhereUI/Sources/Model/WhereModel.swift) · [Preview teardown](../../Where/WhereUI/Sources/Developer/DeveloperOnboardingModel.swift) · [Welcome lifecycle](../../Where/WhereUI/Sources/Onboarding/OnboardingWelcomeModel.swift)

## Research and evidence

Primary sources inspected November 29, 2026. The repo's package manifest declares Swift tools 6.2 and the checkout pins Xcode 27.2. These are design precedents; compatibility or build costs for third-party libraries have not been measured. [Package manifest](../../Package.swift) · [Xcode pin](../../.xcode-version)

| Pattern | What the source establishes | Consequence for this design |
| --- | --- | --- |
| SwiftUI value navigation | A bound path exposes a stack of lightweight values and destinations render those values. [Apple, Understanding the navigation stack](https://developer.apple.com/documentation/swiftui/understanding-the-navigation-stack) | Use native presenters for pushes, modals and the pager. A path alone does not describe which inputs permit the next step. |
| Reducer and child actions | TCA's SyncUps parent scopes child state, receives a delegate action, and appends the destination. [SyncUps example](https://github.com/pointfreeco/swift-composable-architecture/blob/bf66bd83f3165fe4f5fdb9a6c99249276505723e/Examples/SyncUps/SyncUps/AppFeature.swift) | Model the child's result in its own vocabulary. If branches live in code, cost out how to enumerate unexecuted branches. |
| Composable child workflows | Square's Workflow gives a child a key and maps its typed outputs into parent actions. The child produces a rendering. [Workflow RenderContext](https://github.com/square/workflow-swift/blob/08eb59a20b56a20a713a4ba53c1434a9751bbbf5/Workflow/Sources/RenderContext.swift) | Separate stable screen IDs from repeat visits and scope an effect to the visit that launched it. Keep the parent's wiring readable when children are reused. |
| Hierarchical statecharts | SCXML defines nested states, event processing and completion. XState v5 uses pure synchronous guards and invoked actors whose lifetime follows the invoking state. [W3C SCXML 1.0](https://www.w3.org/TR/scxml/) · [XState guards](https://stately.ai/docs/xstate/v5/guards) · [XState invocation](https://stately.ai/docs/xstate/v5/invoke) | Separate checking from doing. Declare ownership of cancellation, child completion and fallback. Use typed branch cases when possible to make priority unambiguous. |
| Repo-owned typed composition | LifecycleKit already composes typed steps using `then`, `thenKeeping` and `gate`. Flyover already validates registered endpoints. [LaunchPlan](../../Shared/LifecycleKit/Sources/LaunchPlan.swift) · [Flyover validation](../../Shared/Flyover/Sources/FlyoverCatalogValidationIssue.swift) | Borrow type checking and validation. Keep lifecycle scheduling with LifecycleKit and product navigation with the feature. |

## From a declared edge to a Flyover demonstration

A static description carries stable, namespaced node and edge IDs, a trigger, guard description, possible destination and presentation semantics. Reading it constructs no screen and has no I/O capabilities. A fixture starts a fresh isolated flow, supplies the input and dependencies, sends the same user actions as the real screen, and records which edge actually ran. A blocked action can show its guard reason. It cannot count as a visit to the target. The declaration supplies possibilities even when no fixture exercises a branch. [Two concrete demonstrations](02-flyover-fixtures.md)

The proposed data flow keeps inspecting routes and running actions independent. The runner publishes a transition record only after the move succeeds. Leaf views and the details of scope retirement are omitted here.

```mermaid
flowchart LR
    Definition["OnboardingFlow.swift"] --> Runner["Flow runner"]
    Definition --> Inventory["Possible transitions"]
    Host["App or isolated fixture"] -->|Input and scoped clients| Runner
    Runner -->|Active child and input| Screen["Existing screen"]
    Screen -->|Action or child output| Runner
    Runner -->|Completed transition| Witness["Fixture evidence"]
    Inventory --> Atlas["Flyover transition list"]
    Witness --> Atlas
```

Today's Flyover registers screen variants and forward `.push` and `.modal` relationships. Its duplicate key uses source, destination and kind. Two actions reaching one screen can therefore collide, and the intro pager and in-place theme branches have no matching kind. Keep full flow descriptors in a DEBUG adapter, show replacements as replacements, and project only faithfully representable edges onto the existing atlas. A snapshot constructed at a screen proves appearance. A fixture must actually traverse the edge to claim a demonstration. [Transition representation](../../Shared/Flyover/Sources/FlyoverTransition.swift) · [Where adapter](../../Where/WhereUI/Sources/Developer/Flyover/WhereFlyoverData.swift) · [Isolated preview fixtures](../../Where/WhereUI/Tests/DeveloperOnboardingModelTests.swift)

## Horizon and decisions

1. [01 · Compare three Swift APIs](01-compare-flow-apis.md) is the next proposed experiment. Use the same inputs and actions to test all three. Favor typed rows only if they stay readable, catch input mismatches, expose possible transitions and preserve ownership.
2. [02 · Demonstrate two transitions in Flyover](02-flyover-fixtures.md) is a later outline. Refine the adapter after 01 produces a viable declaration. A production rollout would need a further decision.

| Question | Status, impact and next action |
| --- | --- |
| Q-01 · How much should Flyover drive? | Closed. On November 29 the maintainer selected listing possible transitions and demonstrating selected ones with fixtures. R4, 01 and 02 use this boundary. |
| Q-02 · Which API should advance to a Flyover demonstration? | Open, R1–R4. The timeboxed trial is designed to gather this evidence. The maintainer chooses after comparing its results, before the adapter is refined. Library adoption would require its own build, compatibility and maintenance evidence. |
| Q-03 · Should macros be part of the API? | Closed for the trial's scope. The maintainer asked on November 29 to consider them as optional. Compare the [macro expansion](macros.md) with handwritten Swift after evaluating the base API. Revisit adoption only if the trial exposes repeated mechanical declarations. |

## Plan review

November 29, source baseline `4a628aa5e`. Independent review covered all five documents. It caught the direct-to-recording entry lacking a distinct input, a potential reimport after commit, and the ambiguity between a logical destination and its visible leaf. The revised sketches and fixtures cover all three. The review also distinguished pure entry checks from the admitted recording screen’s discovery effect, and added a reproducible trial handoff before Flyover refinement. A final pass corrected the reducer’s explicit construction of recording state from its input.

Both Mermaid diagrams were rendered locally and repository links and headings were checked. The handwritten Swift node-ID example ran with both cases and distinct payloads. These are documentation checks. The proposed flow APIs and macro plugin remain sketches; execution awaits a separate request.
