# Periscope

Periscope is a typed, hierarchical observability stack.
It provides classified `Codable` events through scope-typed loggers (`Log<Scope>`).
Events are timed with spans, persisted to SwiftData so days of history stay queryable on device, and browsable from inside the app.

Each module has its own `README.md` with the narrative and API.
This file is the map.

## Modules

- **PeriscopeMacros** ([PeriscopeMacros/](PeriscopeMacros)) — the compile-time implementation for classified event authoring. It depends on SwiftSyntax and runs only on the build host.
- **PeriscopeCore** ([PeriscopeCore/](PeriscopeCore)) — the model and the machinery: events, levels, scopes, links, tags, spans, attachments, the sink pipeline (OSLog + SwiftData), ambient event sources, the crash journal, and the store. Foundation-level. No SwiftUI.
- **PeriscopeUI** ([PeriscopeUI/](PeriscopeUI)) — the SwiftUI integration: the `logContext` modifier and environment accessors that flow log scopes down a view hierarchy. Depends on PeriscopeCore.
- **PeriscopeTools** ([PeriscopeTools/](PeriscopeTools)) — the on-device developer surfaces: the latest-logs viewer, tracer, span views, scope-tree browser, debug toast, and inspect mode. Depends on PeriscopeCore, PeriscopeUI, and Broadway for styling.

Durability underneath the store comes from [`JournalKit`](../../Apple/Shared/JournalKit), the generic append-only crash-durable journal.
It is deliberately payload-agnostic, so it knows nothing about log semantics.

[`Prototypes/JournalBenchmark`](Prototypes/JournalBenchmark) is a standalone macOS benchmark harness that informed the journal design.
It ships in no target and no CI job.

## Build & test

Libraries are declared in the root [`Package.swift`](../../Package.swift).
Their hosted test bundles are in [`Tests/Project.swift`](../../Tests/Project.swift).
Run `./test PeriscopeMacrosTests` for the host macro suite.
Run `./test PeriscopeCoreTests`, `./test PeriscopeUITests`, or `./test PeriscopeToolsTests` for the hosted suites.

## Open work

Cross-module design and follow-up work for the whole stack is tracked in one place: [Periscope backlog](https://linear.app/kve/view/c0511a6281eb).
