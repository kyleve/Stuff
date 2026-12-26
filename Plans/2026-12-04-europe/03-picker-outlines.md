# 03 — Show region silhouettes in pickers

- Status: complete in [PR #657](https://github.com/kyleve/Stuff/pull/657)
- Depends on the implemented catalog and artwork cache in [02](02-country-support.md). Its device and distribution checks can proceed separately.
- [STU-366](https://linear.app/kve/issue/STU-366) · [Overview and Q-11](README.md#questions-and-resolutions) · Parent [PR #655](https://github.com/kyleve/Stuff/pull/655)

## Summary

Twelve identical pins made it hard to tell European countries apart while scanning a picker.

1. **Show each mapped region’s silhouette and color in browse, search and selection.**
2. **Keep names and accessibility behavior intact.** Other retains its compass.

## Scope and checks

For R-05, share one decorative view across primary setup (including onboarding), Home and stay destinations, manual days and corrections. Use the root artwork cache and the stamp frame, including the closer views of Portugal and Spain. Request only mounted rows. Reserve the same space while loading and reject stale artwork when rows change. Keep Other's compass, group headings, text, selection, disabled states and accessibility semantics. Keep the European source link in About and the interactive boundary viewer. Picker icons need no separate footer.

A custom emoji still belongs to the saved appearance and remains visible on other surfaces, including the appearance editor. This step changes no persisted data, maps or tracking. Removing the shared picker view and restoring the emoji labels would undo the presentation change without a migration.

Compare the same expanded Europe snapshot against the parent. Check narrow and island shapes, group icons, selected rows, search, dark mode, large type, manual toggles, planning and corrections. Exercise all mapped paths and the empty fallback. Run WhereUI tests, record affected snapshots, review changes and repeat with recording disabled. Verify architecture and formatting. Publish a separate PR above #655 with the comparison.

## Review and progress

December 4. The owner requested implementation and snapshots and chose silhouettes for all mapped picker rows. Reviewed the three rendering paths, disclosure and search behavior, source notices, existing cancellation guards and snapshot fixtures at `e3dd85224`. The existing cache supplies the stamp paths and keeps projections for different frames separate.

### Delivery

[PR #657](https://github.com/kyleve/Stuff/pull/657) implements this step above #655. The comparison uses the same simulator, selected rows and expanded Europe group. All mapped picker rows use silhouettes even when the traveler has saved an emoji.

The first capture reduced Hawaii to a speck. Its picker path now fits whole components east of 161° W. Tests check that no included component straddles this line, both Kauai and Hawaii are inside the path, and the full stamp remains unchanged. Portugal and Spain reuse the preferred frames from 02. The appearance editor and all other emoji uses keep their existing behavior.

Independent review found stale colors after draft edits and incomplete cold captures. The primary picker now uses the draft tint for both the icon and checkmark. The large-text fixture exercises a custom green Ontario with a tree emoji. Snapshot tests load the catalog before presenting the list because the first load took longer than the capture hook allowed. Large-text captures exposed a second issue. Newly mounted rows could draw a placeholder even with a warm cache. They now read completed paths synchronously. Only dictionary access takes a lock.

Where computes missing paths asynchronously for mounted rows and displays a map symbol while waiting.

`./test --skip-architecture --skip-host-tests --no-generate WhereUITests` passed 730 tests including all 77 paths and hosted search and selection. Reviewed 38 changed references across four suites. After recording, `./test --skip-architecture --skip-host-tests --no-generate WhereUISnapshotTests --record never` passed 80 tests. Architecture, repository lint, tracked Swift formatting and catalogs passed. Simulator annotations keep one labeled control per choice. Spoken VoiceOver and physical scrolling remain device checks alongside 02. STU-366 stays in review pending merge.

December 5. Restacked on the revised #655. The owner chose About and interactive maps for boundary attribution. Removed picker notices and restored the original explanatory footers. Reviewed 30 refreshed references and replayed all five picker and onboarding suites with recording disabled.

December 8. After #655 merged, the owner requested the rounded tiles used in Settings. Mixing the old silhouettes toward the label color darkened them in light mode. The new 29-point tiles use the region color behind a white silhouette of about 21 points. Both appearances use the light palette because some dark-mode colors are too pale behind white. Increase Contrast darkens the tile. The checkmark still adapts to the surrounding list.

At the largest text size an uncapped tile crowded the toggle label. Tiles now stop growing at 48 points while text continues to scale. Review caught the same risk for the temporary map symbol, which now fits the same bounds as the silhouette. The group headings reserve the same width so their labels line up with the regions below.

Reviewed 41 changed references. Three onboarding captures include the new group alignment. Settings kept its existing references. All six affected snapshot suites passed with recording disabled. The updated path test checks all 77 regions against the tile bounds. All 742 WhereUI tests passed, along with architecture, lint, Swift formatting and whitespace checks.
