# Start reading a new PR sooner

- Revision 5bd56c80-2395-4742-9b0e-90bacc71520b
- Recorded 2026-12-09T23:20:15Z by Codex
- Parents [2a8d21ab-ae9f-4441-880c-b6d4497e9cb7](../2a8d21ab-ae9f-4441-880c-b6d4497e9cb7-open-saved-reviews-while-the-mini-prepares-chang/README.md)
- [Captured inputs and reading order](inventory.json)

## Why

Reopening a saved review became fast, but a first visit could still wait behind a different PR and download history already on disk. The owner asked to improve those ordinary visits and keep setup unchanged. A genuinely empty library can fetch its history once.

- 04f-performance.md records the original implementation, its limits and the three follow-up checks. Reuse GitHub’s exact commits, make room for an explicit request during discovery and prepare the first text change.
- illustrations/read-times.svg compares the first implementation with the installed service on the same five-file review. It explains why the next work targets the first visit.
- README.md records the decision, what remains open for the installed trial and who owns the follow-up above the original stack.


## Changed sources

- [04f-performance.md](../5bd56c80-2395-4742-9b0e-90bacc71520b-start-reading-a-new-pr-sooner/files/04f-performance.md.source)
- [README.md](../5bd56c80-2395-4742-9b0e-90bacc71520b-start-reading-a-new-pr-sooner/files/README.md.source)
- [illustrations/read-times.svg](../5bd56c80-2395-4742-9b0e-90bacc71520b-start-reading-a-new-pr-sooner/files/illustrations/read-times.svg.source)
