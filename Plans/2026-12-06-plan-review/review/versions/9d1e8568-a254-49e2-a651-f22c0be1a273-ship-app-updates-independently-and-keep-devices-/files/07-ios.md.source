# 07 — Deliver Mr Review on iOS and Mac Catalyst

- **Status** outline
- **Depends on** [05a — Physical phone trial](05a-phone.md), which exercises [06 — Updates](06-api.md)
- **Shared context** [Review from the Mac mini](README.md#review-from-the-mac-mini)

Start a review on the Mac with a keyboard and a wide window. Continue on the phone, enlarge a diagram and reply. Back at the desk, find the same conversation beside the same change. Finish the one native app introduced in 01 and exercised on a phone in [05a](05a-phone.md). Adapt controls to each input method while retaining the same review and authorization rules.

This delivers [US-06](README.md#user-stories) and [R-11, R-12 and R-18–22](README.md#requirements). Preserve the earlier features and [scope boundaries](README.md#not-required-and-explicitly-avoided). Git, publication, review decisions and agent work remain on the Mac hosting the API.

## Open a review from chat

Complete the [handoff](README.md#open-the-change-from-chat) on both platforms. Test the scheme registered in 01 through the actual installed app and chat client. These illustrative links open a plan comparison with a thread and a GitHub pull request respectively.

```text
mrreview://plan/r7/p2?revision=002&from=001&thread=t7
mrreview://pr/kyleve/Stuff/665
```

The plan route works before any PR exists. Here `r7` abbreviates a service-bound review ID and `p2` identifies a page. The PR route names a GitHub repository and number. Resolve it only within the paired service’s authorized reviews. For a pinned comparison or private PR context include a service binding such as `?review=r7` alongside the exact target. Reject a binding from a different service, even for the same repository and PR.

Treat [custom scheme](https://developer.apple.com/documentation/xcode/defining-a-custom-url-scheme-for-your-app) input as untrusted. Other apps can claim a scheme. Exclude secrets, private text, filesystem paths and arbitrary server addresses. Opening a link can only navigate. Restore its destination after pairing or reconnection, verify the expected digest for a draft and explain unavailable targets.

When chat suppresses the scheme, use **Paste review link** in Mr Review with the same validation. Keep the commit-pinned Git link for published material or the labeled originating-Mac file fallback for unpublished work. Give startup instructions for the service on the mini and reconnection steps for the laptop or phone. Before registration, give the source fallback and setup steps. After reset, explain an unavailable binding and let the owner reopen the review from the library. A mini-only file path cannot open an unpublished draft on the laptop or phone. Never publish to make a link work.

Test cold launch, an active scene with unsent text, two rapid taps, malformed input, an absent app and a retired checkout. Verify the actual destination and fallback in each environment. A late load must never replace the current selection.

On both platforms, also follow a `mrreview://` link into a code-only PR. Pin the comparison and original path, side, line range and optional thread. Fold the range, push a newer head and open the old link. Reveal the precise original target or explain why it is unavailable. Preserve drafts and check authorization independently of any associated plan.

## Continue reviewing on either device

Verify [R-28–30](README.md#requirements) through the [sync design](SYNC.md). In the inbox, show the originating device, last activity, review and saved location beside **Continue reviewing**. Test a plan from phone to Mac and a PR in the opposite direction. Offer one bookmark per review from each device. Open its comparison and reveal the target passage or line. Offer the synced private draft separately. Keep filters and expanded context local. Use a content anchor so different screen sizes still lead to the same material. Explain unavailable targets. An explicit chat link wins. Activity elsewhere must never scroll an active window or replace text under the cursor.

Read cached content offline, including after terminating the app. Identify missing assets, stale results and operations awaiting the Mac. Restore connectivity with the socket unavailable and verify REST catch-up. Compare concurrent draft edits and recover both texts. Confirm that syncing a draft alone cannot post a message. Check that background return and reconnect also restore live updates without a manual refresh.

Exercise [R-35 and R-36](README.md#carry-guidance-into-implementation). Promote a comment to guidance on the phone, resolve the thread and reopen the note on the Mac. Remove its passage and return to the phone. Reach the original context with VoiceOver and reattach the note. Check that both devices distinguish the author, scope and current decision even when the thread stays closed.

## Finish the native experience

Carry [R-23 and R-24](README.md#requirements) through delivery. Use the native navigation, toolbars and Liquid Glass chrome introduced in 01. Let system controls adapt to the platform and window size. Keep dense review text and diff marks legible as they scroll beneath the controls. The sketches explain content and behavior. They do not prescribe custom bars or materials.

- Preserve reading position, selection and unsent text while resizing, navigating between plans and diffs, switching revisions and returning from background. Support keyboard and pointer use on Mac, touch on iOS and VoiceOver on both. Test long native documents, zoomable figures, tables, code and source fallbacks.
- With [review focus](README.md#read-just-the-focus-areas) highlighted, identify reasons, unplaced notes, additions and threads independently of color. Exercise **Focus only** at enlarged text sizes. Hear folded counts, follow a hidden discussion, then restore the full view.
- Test [R-25](README.md#requirements) on both sides of [the lockfile example](04b-diff-rules.md). Highlight **Critical** changes in place. Show **Regular** changes normally, **Skim** as a compact preview with less context and **Unimportant** collapsed by default. Expand a preview and a fold without changing diff order. Check that focus and explicit reveals remain visible. With VoiceOver, distinguish importance from focus, inspect the base rule and temporary PR override, then enter and leave the labeled proposal preview.
- Verify [the inbox as home](04e-inbox.md) on both installations. Start fresh, follow a chat link, bring an active review forward and return to the same inbox row. Use a keyboard on Mac, touch on iPhone and VoiceOver for group names, outstanding actions and snooze times. Reach quiet reviews and recover from a partial refresh.
- Exercise notification permission granted, denied and later withdrawn. Check a scheduled reminder, an alert after refresh, a stale tap after revocation and sync after a device was offline. Inspect lock-screen privacy and record delivery limits with the app open, backgrounded and closed. V1 catches up on foreground return without relying on background socket delivery. Apple Push Notification service remains on the [roadmap](ROADMAP.md).
- Start [incremental review](04d-incremental-review.md) on the Mac and resume on iPhone after a push. Reverse devices for a live plan edit. Verify reading position, per-item comparisons, unchanged marks and changed skips. Check labels and counts with VoiceOver, undo a mark and open a pinned chat link without moving the saved review forward.
- Show where each message will live. Keep **Add to batch** as the plan default. Rejoin interrupted **Ask now** requests. Reach detached threads, reattach, resolve and reopen. Show pending batch work and publication evidence separately. A private code answer stays private through **Copy to draft**. Keep attribution and review the account, target and exact text before explicit submission.
- Preserve unsent text and target through recoverable interruptions. Protect credentials on each device. Scope retained private data to the owner, service and checkout or PR. Sync through the paired Mac and exclude this data from cloud backup and cloud sync. Warn about pending work before voluntary sign-out, clear protected caches on sign-out or detected revocation and prevent replay under another session. Document offline limits.

Follow [UI conventions](../../.agents/skills/building-ui/SKILL.md) and [Liquid Glass guidance](../../.agents/skills/building-ui/references/glass.md). Exercise each transition twice on supported runtimes. Check toolbar overflow, edge taps, keyboard focus, VoiceOver order, Reduce Motion and Reduce Transparency. Inspect settled captures with real chrome and verify navigation and return paths live.

Rehearse a changed PR head while backgrounded, a reply on a removed line, a code-only PR and cancellation before submission. Confirm the resulting Git diff, drafts and delivery status. Use [04c’s authorization rules](04c-code-discussion.md) for any actual post.

Rehearse the [app structure](README.md#app-structure) on the installed iOS and Catalyst builds. Cold-open a chat link during startup, return from background offline and reconnect. Open two Catalyst windows on different reviews. Close one during refresh and verify the other retains its destination and draft. Change text size, appearance and contrast while a discussion is visible. Check Broadway styling through the sheet and native selection surface, including distinct focus, guidance and criticality markers. Exercise Liquid Glass toolbar overflow in the same session.

## About and credits

Use [CreditKit](../../Shared/CreditKit/README.md) for the About screen on iOS and Catalyst. Follow Where’s [bundle loader](../../Where/WhereCore/Sources/About/AppAttribution.swift) and [About view](../../Where/WhereUI/Sources/Settings/AboutSettingsView.swift). Load the app’s own `AttributionManifest` in MrReviewCore. In MrReviewUI show the installed version and build, group shipped libraries separately from development tools and let the reviewer open each full license notice offline.

Check the actual bundled resource in an [app-hosted test](../../Where/Where/Tests/AppAttributionTests.swift). Surface a missing or unreadable report. Let `./attribution --check` verify freshness. Use a small SnapshotKit fixture with a long credit to check wrapping. Verify navigation to a notice on both installed builds and confirm release builds offer no Inspector launch option.

## Verify installation and updates

Keep the [single target](README.md#product-name-and-identifiers) in [Apps/Project.swift](../../Apps/Project.swift). The proposal uses `MrReview` and base bundle ID `com.stuff.mrreview`. Check the generated identifiers, signing, entitlements, API connectivity and scheme registration on each installed product. [RegionViewer](../../Where/RegionViewer/README.md#running-it) demonstrates opting into Catalyst per target and documents an SDK mismatch that can break launch. Launch on the intended Mac even when compilation succeeds.

Use [target and distribution guidance](../../.agents/references/targets.md) to select private installation and update steps. Verify any existing installer against this product and destination before promising support. Keep a working local Mac installation independent of Tailscale. Verify Sparkle and InstallerKit separately. Document how to install a compatible release, identify an API mismatch and reconnect. Rehearse a [review data reset](06-api.md#reset-private-state) on both devices without entering another code. Separately revoke one device and verify that only it needs to pair again. Include removal steps. No public store release is required.

## Resume point

December 8, 2026 · Q-47 narrows the device checks to shared work and bookmarks. Each window keeps its presentation.

Use the physical trial from 05a to settle remaining [Q-09](README.md#later-decisions) device coverage with the owner. After the trial, expand with the tested update procedure, signing steps and platform acceptance cases. Regenerate through `./ide --no-open` and select tests and snapshots through [running-tests](../../.agents/skills/running-tests/SKILL.md). Record native Mac launch, simulator results, matched captures, accessibility checks and off-LAN physical-device evidence separately. The [0011 downloads](05a-phone.md#first-phone-download) established distribution. Final platform acceptance is still open.
