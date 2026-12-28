# Follow a comment from selection to sign-off

- Revision 38ed6b11-7aa1-4802-b969-5080e8efb0c4
- Recorded 2026-12-07T03:15:09Z by Codex
- Parents [670561cc-0167-4255-bb04-a36eeb38ed96](../670561cc-0167-4255-bb04-a36eeb38ed96-keep-distinct-sends-together-and-recheck-review-/README.md)
- [Captured inputs and reading order](inventory.json)

## Why

The owner found it hard to judge phases 3 and 4 even in a separate PR. We kept the four agreed choices, asked a fresh reader to explain them, revised the pages and then checked the design against the implementation.

- `03-discussion.md` puts the original quote, paragraph fallback and two-device example before storage details. The reader could now tell when a second send is intentional. Technical review tightened checks for a reused version ID and for recovering an installed revision after its guidance changes.
- `04-review.md` follows one question through a transfer, an interrupted edit and publication. It distinguishes the proposed authority for agent guidance from settled decisions. Technical review found that dropping a stale reply would still let an old job send context. Check permission before dispatch too. Also check for local comments during publication, cover drafts without named history and retain separate recovery tests.
- `README.md` links the choices directly, removes an obsolete focus excerpt and records what each reviewer found and rechecked. Both phases remain ready in sequence. Execution still needs a request.


## Changed sources

- [03-discussion.md](../38ed6b11-7aa1-4802-b969-5080e8efb0c4-follow-a-comment-from-selection-to-sign-off/files/03-discussion.md.source)
- [04-review.md](../38ed6b11-7aa1-4802-b969-5080e8efb0c4-follow-a-comment-from-selection-to-sign-off/files/04-review.md.source)
- [README.md](../38ed6b11-7aa1-4802-b969-5080e8efb0c4-follow-a-comment-from-selection-to-sign-off/files/README.md.source)
