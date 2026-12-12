# Keep review decisions in the app and give agents tools

- Revision 6720353f-524e-48fe-b4ac-1081ac7f8b8e
- Recorded 2026-12-08T16:55:10Z by Codex
- Parents [49708049-9e25-4f5d-a5c9-84bdc5fbb9c3](../49708049-9e25-4f5d-a5c9-84bdc5fbb9c3-track-review-progress-by-whole-file/README.md)
- [Captured inputs and reading order](inventory.json)

## Why

The owner chose five ways to simplify PR review and suggested giving agents tools for occasional operations. The app keeps frequent reading and decisions close at hand.

- README.md records the decisions, the proposed CLI and the snapshot example. The existing mini commands give us a place to start. An MCP adapter can reuse those operations if a client needs it.
- 04a-pr-reader.md opens rich plans from registered checkouts. Other Markdown stays in the diff. This gives the agent one place to verify a revision and keeps comments in the right conversation.
- 04b-diff-rules.md keeps temporary file choices in the app and delegates reusable edits to the agent. Test a proposed rule against real review inputs even if its own PR changes only settings.
- 04c-code-discussion.md sends selected drafts separately from unrelated pending GitHub reviews. Preserve interrupted submissions so switching clients cannot silently duplicate feedback.
- 04d-incremental-review.md and SYNC.md share one bookmark per device and review. Window layout stays local. Progress, interrupted reading and unsent drafts survive a bookmark change.
- 04e-inbox.md and illustrations/inbox.svg show work that needs attention. A read receipt cannot tell us whether the owner still needs to decide. Keep reminders and selective alerts.
- 05a-phone.md and 07-ios.md exercise those choices across devices, including independent filters, synced drafts and outstanding decisions.


## Changed sources

- [04a-pr-reader.md](../6720353f-524e-48fe-b4ac-1081ac7f8b8e-keep-review-decisions-in-the-app-and-give-agents/files/04a-pr-reader.md.source)
- [04b-diff-rules.md](../6720353f-524e-48fe-b4ac-1081ac7f8b8e-keep-review-decisions-in-the-app-and-give-agents/files/04b-diff-rules.md.source)
- [04c-code-discussion.md](../6720353f-524e-48fe-b4ac-1081ac7f8b8e-keep-review-decisions-in-the-app-and-give-agents/files/04c-code-discussion.md.source)
- [04d-incremental-review.md](../6720353f-524e-48fe-b4ac-1081ac7f8b8e-keep-review-decisions-in-the-app-and-give-agents/files/04d-incremental-review.md.source)
- [04e-inbox.md](../6720353f-524e-48fe-b4ac-1081ac7f8b8e-keep-review-decisions-in-the-app-and-give-agents/files/04e-inbox.md.source)
- [05a-phone.md](../6720353f-524e-48fe-b4ac-1081ac7f8b8e-keep-review-decisions-in-the-app-and-give-agents/files/05a-phone.md.source)
- [07-ios.md](../6720353f-524e-48fe-b4ac-1081ac7f8b8e-keep-review-decisions-in-the-app-and-give-agents/files/07-ios.md.source)
- [README.md](../6720353f-524e-48fe-b4ac-1081ac7f8b8e-keep-review-decisions-in-the-app-and-give-agents/files/README.md.source)
- [SYNC.md](../6720353f-524e-48fe-b4ac-1081ac7f8b8e-keep-review-decisions-in-the-app-and-give-agents/files/SYNC.md.source)
- [illustrations/inbox.svg](../6720353f-524e-48fe-b4ac-1081ac7f8b8e-keep-review-decisions-in-the-app-and-give-agents/files/illustrations/inbox.svg.source)
