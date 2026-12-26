# 01 · Keep the build browser attached to the update page

**Status** · complete. This pilot had no prerequisite. It established how to
apply [R-01–R-03 and X-01–X-02](README.md#stories-and-requirements) before
the other three plans proceeded.

## Summary

Separating the Other Builds button from App Updates could leave the browser unable to reopen after dismissal.

1. **Give the complete button a name so its action and appearance stay together.**
2. **Let the page present the browser on every visit, including from compatibility lockout.**

## Why the second visit matters

On the App Updates page, tap **Other Builds**, dismiss the browser, then
open it again. Both visits should work, including when Where opens App
Updates from its compatibility lockout. A reference image can show that
the button still looks right. It takes a second visit to show that the
page can present the sheet again.

## Why this was the pilot

Two Installer files covered the main decisions in a small, testable change.
One already contained a named page large enough for its own file. The other
contained a small summary shared by two screens. The page mixed a browser
button, install choices, refresh work and several different layouts for
available builds.

In the [original page](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Shared/InstallerKitUI/Sources/AppUpdatesView.swift#L57),
the Other Builds label was only three lines. Including the action, sizing,
style and capsule shape brought the button to nine. Naming the whole control
let the page say what happens when someone taps it.

## What stayed on the page

[AppUpdatesView](../../Shared/InstallerKitUI/Sources/AppUpdatesView.swift)
remains the public entry point. It installs the stylesheet and passes the
host's model, branding and section decoration to
[UpdatePage](../../Shared/InstallerKitUI/Sources/UpdatePage.swift). The
children read styles inside that root, even when another app supplies an
outer theme.

The page passes the button a callback that sets `isBrowsingBuilds`. The
page presents the sheet, starts refresh work and cancels an outstanding
manual refresh on disappearance. Those lifetimes extend beyond any one
button. The install action can even disappear when there is nothing to
install.

| Original measurement | Placement after formatting |
| --- | --- |
| `UpdatePage` took 30 lines | Its 28-line body has its own file. The public wrapper remains four lines. |
| Other Builds took 9 lines and `installAction` took 13 | `OtherBuildsButton` takes 7 and `UpdateInstallAction` takes 13. Both live with the page. |
| `availability` took 34 lines | [UpdateAvailabilitySections](../../Shared/InstallerKitUI/Sources/UpdateAvailabilitySections.swift) takes 31 and has its own file. |
| The summary took 18 lines and `metric` took 12 | [UpdateBuildSummary](../../Shared/InstallerKitUI/Sources/UpdateBuildSummary.swift) now wraps a 16-line grid in three lines. Its 12-line metric lives in the same file. |

The availability sections still appear in page order. A retired channel
shows a notice even when there is no main build to offer. The page decorates
the installed build with `.check` and the sections decorate changes with
`.changes`, so a host can still find the right section. The five-line
[notice](../../Shared/InstallerKitUI/Sources/UpdateNoticeCard.swift) also
serves unpublished builds.

The summary remains shared with [build detail](../../Shared/InstallerKitUI/Sources/UpdateBuildView.swift).
Each metric combines its title and value for accessibility and keeps the
localized fallback for missing data. Its short wrapper illustrates why
final size and caller ownership both matter.

## How the pilot was checked

The November 27 review compared the pilot with `dbc169471`. The change at
`d1f20b068` went through [PR #594](https://github.com/kyleve/Stuff/pull/594)
and reached main in [PR #593](https://github.com/kyleve/Stuff/pull/593).

Four behavior tests passed on an iPhone 17 simulator. The
[page tests](../../Shared/InstallerKitUI/Tests/AppUpdatesViewTests.swift)
covered a forced refresh and navigation back through the cache. The
[refresh test](../../Shared/InstallerKitUI/Tests/UpdatePageRefreshTests.swift)
covered cancellation. The
[Where lockout test](../../Where/WhereUI/Tests/WhereCompatibilityModelTests.swift)
activated the accessible Other Builds button and dismissed its browser
twice on the mounted page.

Both `AppUpdatesViewSnapshotTests` and `UpdateBuildViewSnapshotTests` passed
against existing images with recording disabled. SwiftFormat lint and
architecture checks passed. No pilot work remains. The rest of the Installer
browser is covered in [plan 02](02-shared-modules.md).
