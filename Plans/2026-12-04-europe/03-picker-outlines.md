# 03 — Show region silhouettes in pickers

- Status: executing
- Depends on the implemented catalog and artwork cache in [02](02-country-support.md). Its device and distribution checks can proceed separately.
- [STU-366](https://linear.app/kve/issue/STU-366) · [Overview and Q-11](README.md#questions-and-resolutions) · Parent [PR #655](https://github.com/kyleve/Stuff/pull/655)

When someone opens Europe, twelve identical pins give them little help scanning the names. Show each mapped choice as a small filled silhouette in its region color. The same shape should follow a row from browse or search into the selection.

## Scope and checks

For R-05, share one decorative view across primary setup (including onboarding), Home and stay destinations, manual days and corrections. Use the root artwork cache and the stamp frame, including the closer views of Portugal and Spain. Request only mounted rows. Reserve the same space while loading and reject stale artwork when rows change. Keep Other's compass, group headings, text, selection, disabled states and accessibility semantics. Keep the European source link in About and the interactive boundary viewer. Picker icons need no separate footer.

A custom emoji still belongs to the saved appearance and remains visible on other surfaces, including the appearance editor. This step changes no persisted data, maps or tracking. Removing the shared picker view and restoring the emoji labels would undo the presentation change without a migration.

Compare the same expanded Europe snapshot against the parent. Check narrow and island shapes, group icons, selected rows, search, dark mode, large type, manual toggles, planning and corrections. Exercise all mapped paths and the empty fallback. Run WhereUI tests, record affected snapshots, review changes and repeat with recording disabled. Verify architecture and formatting. Publish a separate PR above #655 with the comparison.

## Review and progress

December 4. The owner requested implementation and snapshots and chose silhouettes for all mapped picker rows. Reviewed the three rendering paths, disclosure and search behavior, source notices, existing cancellation guards and snapshot fixtures at `e3dd85224`. The existing cache supplies the stamp paths and keeps projections for different frames separate.

Implemented on `codex/where-picker-outlines`. All 730 WhereUI tests passed. Reviewed 38 changed references, including the large-text manual form that previously showed placeholders. All 80 snapshot tests passed with recording disabled. Publish the stack and link the comparison.
