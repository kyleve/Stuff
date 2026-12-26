# 02. Compare CloudKit activity on two phones

**Status** `outline`. This covers the two-phone comparison in US-02, requirements R-03 and R-04. It depends on seeing both kinds of event from [phase 01](01-observe-sync-and-store-changes.md) in Logs. [Design decisions](README.md#design-decisions)

## Summary

When two phones disagree about Friday, it is hard to find the relevant activity among unrelated log entries.

1. **Filter Developer Logs to one timeline of CloudKit attempts and local changes.** This depends on both observations from phase 01.
2. **Export all matching entries from each phone, including unseen pages.** Check the saved value separately to confirm delivery.

## Tracing Friday’s correction

Suppose Friday still shows New York on phone B after we changed it to Ontario on A. On A, we want to find the manual edit and see whether an export followed. On B, we want to see whether an import ran, how it ended and whether any manual days changed locally.

Today we can browse a phone’s logs in Periscope. The difficult part during a trial would be finding the relevant entries among everything else Where records. Give **Developer → Logs** a **CloudKit Sync** choice that brings those entries together in one action.

## Reading one phone’s timeline

Keep CloudKit attempts and local changes in time order. Label each entry by its source so someone scanning the list can tell what happened.

- For an attempt, show the operation and its outcome. Details can include the original time, duration and any error details allowed by the existing privacy rules.
- For local history, show counts by record kind and operation. Two separate updates to Friday count twice. Explain any interval for which observations are missing.

A start from yesterday’s session might still be the last entry after relaunch. In that case, say that the attempt was in progress when we last saw it. Calling it “Syncing” today would suggest we’ve checked that it’s still running.

Keep the viewer’s existing states while the log database opens or if it’s unavailable or fails. When it opens successfully but the query returns nothing, distinguish a device using only local storage from a period in which we lack observations. Leaving CloudKit Sync should take us back to ordinary Logs.

This destination belongs to the DEBUG developer tools. The similarly named **Log View Mode** toggle helps inspect views and serves a separate purpose. [Logs destination](../../Where/WhereUI/Sources/Developer/DeveloperLogToolContent.swift) · [Developer tools](../../Where/WhereUI/Sources/Developer/AGENTS.md)

## Reuse Periscope’s filter

Periscope already follows new entries, loads older pages, filters by session and shows details and traces. The first thing to try is selecting the Where sync scope from phase 01. Linking related scopes lets one query find entries written by different parts of Where. [Log queries](../../Shared/Periscope/PeriscopeCore/Sources/Store/LogQuery.swift) · [Linked scopes](../../Shared/Periscope/PeriscopeCore/Sources/Loggers/Log.swift)

If the viewer needs a way to open directly into a filter, let the caller supply its title and initial scope. Where can then define what “CloudKit Sync” includes while PeriscopeTools continues to work with ordinary log events. [Viewer model](../../Shared/Periscope/PeriscopeTools/Sources/Viewer/PeriscopeViewerModel.swift)

## Comparing the exports

Use the viewer’s existing manual export on each phone. It writes newline-delimited JSON (NDJSON), with one JSON object per line. Label the two files by phone when comparing them.

Include every match for the active query, even on pages the tester never scrolled to. Preserve the session and build headers those entries reference. A reader should be able to recover the source, original UTC times, counts and outcomes. When an event reaches the log later, distinguish the observation time from the log time in both the detail view and the file.

UTC makes the timelines easier to read together. The clocks can still differ, and unrelated changes can occur around the same time. Check Friday’s actual value on B before concluding that this edit arrived. [Illustrative comparison](README.md#what-a-timeline-can-tell-us)

### What sharing a file includes

The CloudKit filter decides which entries the manual export includes. Each exported entry keeps its full fields and may carry additional context from the app. Sharing the file shares that context too. An export that explicitly filters fields, or a separately configured remote log destination, applies its own field permissions. [NDJSON exporter](../../Shared/Periscope/PeriscopeTools/Sources/Viewer/NDJSONExporter.swift) · [PeriscopeTools contracts](../../Shared/Periscope/PeriscopeTools/AGENTS.md)

## When to refine this outline

After phase 01, put a real CloudKit event that we matched to the store beside a test batch of mixed local changes in the standard viewer. Read the rows and open their details. Identify anything a tester would still struggle to interpret before deciding what custom presentation to add.

Use repeatable fixtures for the following checks so they can run regardless of when Apple schedules the next sync.

- **Navigation.** Open the filter, follow several operations including an error, and exit to ordinary Logs. Exercise a change of log database while the viewer is open and the empty states described above. [Viewer model tests](../../Shared/Periscope/PeriscopeTools/Tests/PeriscopeViewerModelTests.swift) · [Interaction tests](../../Shared/Periscope/PeriscopeTools/Tests/PeriscopeViewerInteractionTests.swift) · [Developer navigation tests](../../Where/WhereUI/Tests/DeveloperDestinationTests.swift)
- **Export.** Write enough matches across two sessions to fill at least two pages. Add an unrelated event between them. The exported file should include both referenced session headers and each match exactly once. The unrelated event should be absent. [Export tests](../../Shared/Periscope/PeriscopeTools/Tests/NDJSONExporterTests.swift)

Finish the implementation trial on two signed Development builds. Compare the exported files with what we saw in Where, including the value saved on B.
