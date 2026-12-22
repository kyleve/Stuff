# WhereShareExtension

The **Where** share extension.
It is a Share-sheet action that saves shared content — a boarding pass, a PDF receipt, a screenshot, a forwarded reservation email, a Wallet ticket — into Where as a new piece of [`Evidence`](../WhereCore/Sources/Evidence/Evidence.swift).

Pick "Where" from any app's Share sheet, confirm the kind / date / note in the compose sheet, and tap **Save**.
The attachment bytes and metadata are written straight into the shared App Group SwiftData store the app reads.

## How it works

Before opening shared history locally in any build, Save checks the app's compatibility receipt.
The receipt must grant access to this exact data version. Otherwise, the extension asks the user to open Where and saves nothing.
Development uses the same required access checker. The app publishes its local verification receipt; the extension never verifies with CloudKit itself.

```
Host app Share sheet
    └─▶ ShareViewController (principal class)
            └─▶ SharedItemLoader           (extract bytes from NSItemProviders)
            └─▶ ShareEvidenceView + Model  (SwiftUI compose sheet)
                    └─▶ SwiftDataStore.perform { write(evidence:blob:) }
                            └─▶ audience-selected App Group store
```

- **`SharedItemLoader`** takes one attachment per `NSItemProvider` that yields bytes (so a multi-item share — the activation rule allows up to 20 — keeps them all), preferring the most preview-friendly representation each registered: PDF → image → concrete file (`.pkpass`, `.eml`, …) → text → URL (kept as its string). A share with nothing loadable still composes as a metadata-only note, with whatever reason the provider gave logged as a warning. The whole load is one Periscope span, since it is what the wait between tapping Share and seeing the compose form is spent on.
- **`ShareEvidenceModel`** holds the editable fields, classifies each attachment with [`EvidenceContentType.classify`](../WhereCore/Sources/Evidence/EvidenceContentType+Classify.swift), and persists one `Evidence` per attachment (all sharing the form's kind/date/note) in a single transaction.
- **`ShareEvidenceView`** is the compose form.
  Kind names/symbols reuse WherePresentation's public `EvidenceKind` presentation helpers so they read identically to the in-app "Add evidence" sheet.
  Extension-only chrome resolves through this target's own catalog via its generated symbols (`String(localized: .shareTitle)`).

## Why write to the store directly

The compose sheet captures the confirmed installation and generation from the host’s backup-excluded App Group receipt. At Save, `SharedEvidenceWriter` verifies the same grant before opening the local store. It checks the profile and removal/reset state inside a generation-checked transaction, stamps every attachment or metadata-only note with its adding device, and rechecks the grant before committing. An expired grant shows Open Where.

The extension writes through `SwiftDataStore.perform`.
Those assemble a live GPS ingestor, notification reconcilers, and widget publishing — machinery with no place in a short-lived share process.
The commit enters persistent history. The app’s container-scoped `HistoryObserverRemoteChangeSource` classifies external authors and forwards the change to its reconciliation streams; Beta and App Store also mirror the shared store through CloudKit.

The extension opens `.localOnly` storage on purpose.
It must not initialize CloudKit (it holds only the App Group entitlement, not iCloud).
The app's CloudKit container picks the write up from the shared store's history.

## Installation

`WhereShareExtension` is a Tuist app-extension target in
[`Apps/Project.swift`](../../../../Apps/Project.swift), with a bundle ID and App Group selected
by the Where audience (Development is isolated; Beta and App Store share the
production family),
depending on **WhereCore**, **WherePresentation**, and **PeriscopeCore**. The main **Where** app
embeds the extension with the same audience-selected App Group entitlement so
both processes open the same SwiftData store.

## Limitations

- **No test bundle.** WhereCore tests cover the store-write contract and production history observation against temporary on-disk stores. This extension’s compose model, item loader, and view-controller glue remain untested; see [Where backlog](https://linear.app/kve/view/1cdf347a9c54).
- **Refresh depends on app execution.** Both local-only and CloudKit app stores observe external commits through SwiftData history. Services reconcile when their observer can run, and scene-scoped reports subscribe while active and refresh on activation. A suspended app cannot repaint; the source does not deliberately defer every external write until the next foreground. Live cross-process and CloudKit delivery still require device validation.
