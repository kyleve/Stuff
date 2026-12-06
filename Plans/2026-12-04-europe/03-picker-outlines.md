# 03 — Show region silhouettes in pickers

- Status: complete in [PR #657](https://github.com/kyleve/Stuff/pull/657)
- Depends on the implemented catalog and artwork cache in [02](02-country-support.md). Its device and distribution checks can proceed separately.
- [STU-366](https://linear.app/kve/issue/STU-366) · [Overview and Q-11](README.md#questions-and-resolutions) · Parent [PR #655](https://github.com/kyleve/Stuff/pull/655)

When someone opens Europe, twelve identical pins give them little help scanning the names. Show each mapped choice as a small filled silhouette in its region color. The same shape should follow a row from browse or search into the selection.

## Scope and checks

For R-05, share one decorative view across primary setup (including onboarding), Home and stay destinations, manual days and corrections. Use the root artwork cache and the stamp frame, including the closer views of Portugal and Spain. Request only mounted rows. Reserve the same space while loading and reject stale artwork when rows change. Keep Other's compass, group headings, text, selection, disabled states and accessibility semantics. Keep the European source link in About and the interactive boundary viewer. Picker icons need no separate footer.

A custom emoji still belongs to the saved appearance and remains visible on other surfaces, including the appearance editor. This step changes no persisted data, maps or tracking. Removing the shared picker view and restoring the emoji labels would undo the presentation change without a migration.

Compare the same expanded Europe snapshot against the parent. Check narrow and island shapes, group icons, selected rows, search, dark mode, large type, manual toggles, planning and corrections. Exercise all mapped paths and the empty fallback. Run WhereUI tests, record affected snapshots, review changes and repeat with recording disabled. Verify architecture and formatting. Publish a separate PR above #655 with the comparison.

## Review and progress

December 4. The owner requested implementation and snapshots and chose silhouettes for all mapped picker rows. Reviewed the three rendering paths, disclosure and search behavior, source notices, existing cancellation guards and snapshot fixtures at `e3dd85224`. The existing cache supplies the stamp paths and keeps projections for different frames separate.

### Delivery

[Implementation `54eb0705c0`](https://github.com/kyleve/Stuff/commit/54eb0705c0ea9956ffc39cdc12d8ac06ad5178ad) is in [PR #657](https://github.com/kyleve/Stuff/pull/657) above #655. The comparison uses the same simulator, selected rows and expanded Europe group. All mapped picker rows use silhouettes even when the traveler has saved an emoji.

The first capture reduced Hawaii to a speck. Its picker path now fits whole components east of 161° W. Tests check that no included component straddles this line, both Kauai and Hawaii are inside the path, and the full stamp remains unchanged. Portugal and Spain reuse the preferred frames from 02. The appearance editor and all other emoji uses keep their existing behavior.

Independent review found stale colors after draft edits and incomplete cold captures. The primary picker now uses the draft tint for both the icon and checkmark. The large-text fixture exercises a custom green Ontario with a tree emoji. Snapshot tests load the catalog before presenting the list because the first load took longer than the capture hook allowed. Large-text captures exposed a second issue. Newly mounted rows could draw a placeholder even with a warm cache. They now read completed paths synchronously. Only dictionary access takes a lock.

Where computes missing paths asynchronously for mounted rows and displays a map symbol while waiting.

`./test --skip-architecture --skip-host-tests --no-generate WhereUITests` passed 730 tests including all 77 paths and hosted search and selection. Reviewed 38 changed references across four suites. After recording, `./test --skip-architecture --skip-host-tests --no-generate WhereUISnapshotTests --record never` passed 80 tests. Architecture, repository lint, tracked Swift formatting and catalogs passed. Simulator annotations keep one labeled control per choice. Spoken VoiceOver and physical scrolling remain device checks alongside 02. STU-366 stays in review pending merge.

December 5. Restacked on the revised #655. The owner chose About and interactive maps for boundary attribution. Removed picker notices and restored the original explanatory footers. Reviewed 30 refreshed references and replayed all five picker and onboarding suites with recording disabled.
