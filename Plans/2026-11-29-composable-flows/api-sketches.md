# What would we write in OnboardingFlow.swift?

The examples are alternative **Swift API sketches**. They express the same decision: after choosing a theme, a fresh installation enters a region flow; a prepared restore goes directly to recording. The region flow owns its picker, ordered editor and Back behavior. The parent only consumes its result. Each approach would keep the product's node declarations, child wiring and destinations together in `OnboardingFlow.swift`. Views, clients and service implementations keep their own files.

## The common contract

| Value | Example | Ownership |
| --- | --- | --- |
| Entry input | `RecordingInput` with the installation context and a purpose (fresh setup, prepared restore, or verification on an existing installation) | The parent constructs this value when entering a child. Required inputs have concrete types. |
| Mutable context | Theme, selected regions and appearance edits | One owner writes each draft. A child receives a scoped draft or emits an edit as an action. Back retains edits within the active run. |
| Dependencies | Discover recording devices, request permission, or finish setup | The caller injects narrow capabilities. An isolated preview supplies fakes. The entry check can read input and known facts but has no access to these clients. |
| Output | `Regions.Output.finished(RegionSelection)` | The child reports its result. The parent selects the successor and translates the result into its input. |

Every node, including a single-screen flow, uses this entry contract. An unconditional screen uses `.allow`; the editor requires a nonempty selection. Check before installing the destination on every entry path, including programmatic entry and Back. A rejected Next retains the picker and its draft. A redirect has an authored edge. Data that requires I/O gets a loading state, a scoped effect, and an explicit success or failure event. Constructing the graph, inspecting it in Flyover, and evaluating entry requirements are side-effect free. Once recording has been admitted, its scoped discovery effect may prepare the real store for authority checks. The user’s explicit Finish action owns the permission request.

All three sketches share this proposed input. Launch translates the existing gate decision to `.firstRun` or `.verifyInstallation` once. A previously onboarded user with an unconfirmed installation enters recording with `.verifyExistingInstallation`, without inventing a region selection or a pending restore.

```swift
struct RecordingInput {
    let installation: InstallationRecordingContext
    enum Purpose {
        case fresh(RegionSelection)
        case restore(PreparedRestore)
        case verifyExistingInstallation
    }
    let purpose: Purpose
}
```

In the snippets, `recordingInput(_ purpose: RecordingInput.Purpose)` supplies the parent’s installation context. `PreparedRestore` is a run-local handle to the existing restore selection and its chosen strategy.

### A. An enum and a reducer

Use associated values for valid states and an exhaustive switch for decisions. A child reduces its own events and sends an output to the parent. Here `enter` checks the destination's entry requirement before replacing the active state.

```swift
enum Step {
    case intro(Intro.State), theme(Theme.State), regions(Regions.State)
    case recording(Recording.State)
}

func route(_ event: Event, state: inout State) -> Effect {
    switch (state.step, event) {
    case (.theme, .theme(.continued)):
        switch state.setup {
        case .fresh: return state.enter(.regions(.picking(state.draft)))
        case .restore(let archive): return state.enter(.recording(.init(input: recordingInput(.restore(archive)))))
        }
    case (.regions, .regions(.finished(let selection))):
        return state.enter(.recording(.init(input: recordingInput(.fresh(selection)))))
    // Other state/event pairs include child input, cancellation and rejected events.
    }
}
```

A reviewer can step through this with a debugger. Associated values make payloads and mutually exclusive states easy to check. Swift can check exhaustive switches; a blanket default would also hide missing transitions. A tooling consumer can witness the paths its fixtures take. Listing every possible edge from arbitrary Swift requires extra structure. Count a second hand-maintained catalog as a real cost in the experiment. TCA's SyncUps parent consumes a child delegate action and appends its destination. [SyncUps source](https://github.com/pointfreeco/swift-composable-architecture/blob/bf66bd83f3165fe4f5fdb9a6c99249276505723e/Examples/SyncUps/SyncUps/AppFeature.swift)

### B. A typed transition table

Declare a screen as a one-node flow with typed input and outputs. A composite has the same interface. This excerpt shows the author-facing surface of one file; the named checks and input projections are ordinary Swift functions. Stable edge keys are explicit values. Declarations can use plain Swift arrays and initializers before trying a result builder or a macro.

```swift
let intro = PagerFlow(Intro.self, pages: [.welcome, .automatic, .privacy],
                      onLastContinue: .finished,
                      actionsOnEveryPage: [restoreBackup, exploreDemo])
let theme = Screen(ThemeScreen.self, entry: .allow)
let pick = Screen(RegionPicker.self, entry: .allow)
let edit = Screen(RegionEditor.self, entry: .require(.selectedRegions))
let recording = Screen(RecordingChoice.self, entry: .allow,
                       dependencies: { $0.recording })

let regions = Flow(Regions.self, start: pick, context: { $0.regionDraft }) {
    edge(.pickNext, from: pick.next, to: edit, input: selectedRegions)
    edge(.editBack, from: edit.backAtFirst, to: pick, input: existingDraft)
    finish(from: edit.doneAtLast, output: Regions.Output.finished)
}

// Launch supplies this input only after its existing onboarding gate admits the run.
let admission = Entry(OnboardingInput.self) {
    when(.firstRun, to: intro, input: introInput)
    when(.verifyInstallation, to: recording, input: installationRecording)
}

let onboarding = Flow(Onboarding.self, start: admission, dependencies: clients) {
    edge(.introDone, from: intro.finished, to: theme, input: themeInput)
    edge(.restoreChosen, from: intro.restorePrepared, to: theme, input: restoreThemeInput)
    branch(from: theme.continued, on: setupInput) {
        when(.fresh, edge: .themeToRegions, to: regions, input: regionDraft)
        when(.restore, edge: .themeToRecording, to: recording, input: restoreRecording)
    }
    edge(.regionsDone, from: regions.finished, to: recording, input: selectedRecording)
    finish(from: recording.setupSucceeded, output: Onboarding.Output.configured)
    finish(from: intro.demoActivated, output: Onboarding.Output.demo)
}
```

Here `restoreBackup` is a child flow that chooses an archive and strategy and emits `.restorePrepared`; cancellation returns to the current page. `exploreDemo` invokes the existing demo operation and emits `.demoActivated` only after success. The code omits views, progress, error handling and the one-file definitions of those two children. `recording.setupSucceeded` is emitted by the finish operation after setup succeeds. The Finish button starts that operation. A precommit import error can instead return to intro with a recoverable failure.

In B, `setupInput` is a discriminated value, `.fresh(RegionDraft)` or `.restore(PreparedRestore)`. The `when` API uses typed case handles (sketched with dot syntax) to pass only the matched payload to the row’s input function. Thus `restoreRecording(PreparedRestore, ParentContext) -> RecordingInput` cannot be attached to the fresh case. The direct entry projection builds `recordingInput(.verifyExistingInstallation)`. Proving that Swift can express these case handles succinctly is part of 01.

Each row ties a source output's payload to a destination's input projection. For example, `selectedRecording` accepts a region selection and the parent context and produces a `RecordingInput`. A wrong output/input pairing should fail at the call site. The parent supplies `clients` at construction. The recording leaf receives only its recording capabilities. The restore input references the run's existing archive owner so copying a value cannot acquire a second security scope.

The typed choice above names both possible targets up front. The presenter, tests, and Flyover all interpret those rows. The difficult part is storing heterogeneous rows while keeping that call-site type check. Try internal erasure after constructing each checked row; any cast the feature author must write counts against the design. Catch duplicate stable keys and missing endpoints when building the graph. Use mutually exclusive enum cases for this choice. With arbitrary predicates, define precedence or reject ambiguity and test overlapping and uncovered inputs.

### C. A coordinator composing child workflows

Make the active child the source of its local state and rendering. Each child receives its inputs and dependencies when the parent attaches it. The parent gives each attachment a visit identity and translates child output into a transition.

```swift
func showTheme(_ input: ThemeInput) {
    host.show(ThemeScreen(input: input, clients: clients.theme)) { output in
        guard case .continued = output else { return }
        switch setup {
        case .fresh: self.showRegions(self.regionDraft)
        case .restore(let archive): self.showRecording(recordingInput(.restore(archive)))
        }
    }
}

func showRegions(_ draft: RegionDraft) {
    host.attach(RegionsFlow(input: draft, clients: clients.regions)) { output in
        switch output {
        case .finished(let selection): self.showRecording(recordingInput(.fresh(selection)))
        }
    }
}
```

The same `host.show`/`attach` admission path checks the target input, scopes work to this visit, and tears it down on exit. The region child can be reused under a different parent without changing what it emits. Multiple outputs may happen during a visit; this sketch uses terminal outputs specifically for transferring control. An unrestricted callback can choose any successor, so a complete list for Flyover requires declared output-to-destination alternatives. If adding those alternatives reproduces B's edge rows, prefer a single set of rows. Square's Workflow associates an active child with a key and maps its typed outputs into parent actions. [RenderContext](https://github.com/square/workflow-swift/blob/08eb59a20b56a20a713a4ba53c1434a9751bbbf5/Workflow/Sources/RenderContext.swift)

## Choosing a surface

| Design | What the author edits for a new branch | What Flyover can know before running | Main cost to measure |
| --- | --- | --- | --- |
| A · Reducer | State/event cases and a switch arm | With plain switches, only declared IDs; observed branches come from fixtures | Duplicated route metadata or conventions needed for complete enumeration |
| B · Table | A typed row, its named check and input mapping | Source, event, possible targets and entry-check identity | Generic inference, misuse diagnostics and the size of the declaration |
| C · Coordinator | An attachment and its output handler | Declared children; computed successors require an edge contract | Coordinating lifetime, interactive dismissal and metadata across children |

**Test B first.** The user needs to read every route and let Flyover list every possible destination. Rows directly serve both readers. Choose A if domain logic reads appreciably better and the same source can still enumerate the graph. Choose C if child lifetime or embedding dominates and its output contracts can expose all alternatives. A timeboxed comparison should be able to overturn the recommendation. [Trial and decision criteria](01-compare-flow-apis.md) · [Optional Swift macros](macros.md)
