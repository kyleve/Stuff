# MrReviewUI

Use one `ReviewLaunch` per app process, call `start()` at boot and report aggregate foreground activity with `setActive(_:)`. Each `ReviewWindow` hosts the LifecycleKit container, Broadway root and its own navigation. Cold links wait for local restoration and pairing. The library accepts pasted links through the same parser.

Use the pages menu to jump to included pages or headings. Relative Markdown links stay inside the supplied series. External links, unsupported blocks and missing figures keep a local explanation or source fallback. Selectable prose retains Markdown run positions for source mapping. Exact commenting and editing are outside the reader. Interface copy is currently English.

The clock menu opens **Versions and Change Notes**. Step through named revisions with ⌥⌘← or ⌥⌘→, choose an earlier comparison base, toggle changes or return to **Latest Draft**. Tap a comparison title to read both explanations. Copying a review link preserves the page, section and selected endpoints. A newer draft offers an explicit refresh while the displayed comparison stays pinned. Included text supplements open in a source sheet when the service supplies their text.

Expand **Changed inputs** in a version’s notes to see which paths changed against each parent. **Jump to Change** moves between edits in the comparison. If two revisions share a parent, the version list marks them as siblings. You can compare them in either direction. Before reconciliation, stepping follows only unambiguous edges. A damaged history keeps verified revisions available by explicit selection and disables stepping.

The focus list includes unplaced questions. **Focus Only** keeps marked blocks and their ancestor headings. Open an individual gap to restore context. The toolbar changes to **Show Full Plan** while filtering. Keyboard shortcuts include ⌘O for a pasted link, ⌘R to refresh the library, ⇧⌘F for the filter, ⇧⌘J for the focus list and ⌥⌘↑ or ⌥⌘↓ to step between marks.

Run `./test MrReviewUITests` and `./test --snapshots --only MrReviewUISnapshotTests`. The reader preview shares its fixtures with SnapshotKit. Check scrolling, selection, link handoff and real window behavior separately.
