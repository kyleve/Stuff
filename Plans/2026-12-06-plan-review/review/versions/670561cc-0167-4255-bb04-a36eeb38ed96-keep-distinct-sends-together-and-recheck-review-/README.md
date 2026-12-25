# Keep distinct sends together and recheck review after a rebase

- Revision 670561cc-0167-4255-bb04-a36eeb38ed96
- Recorded 2026-12-07T01:56:45Z by Codex
- Parents [3ed769d9-43e8-42e6-928a-a30ebc69112b](../3ed769d9-43e8-42e6-928a-a30ebc69112b-compare-revisions-and-prepare-discussion/README.md)
- [Captured inputs and reading order](inventory.json)

## Why

The owner settled four questions before implementation of phases 03 and 04. A lost acknowledgement, a change of handler or a rewritten commit can otherwise make a review appear to say something the reviewer never intended.

- `03-discussion.md` implements Q-33 in the placement design. When the reader cannot verify an exact range, offer the containing paragraph and preserve the selected words as a quote. Test both acceptance and cancellation, including transformed text on either comparison side.
- `03-discussion.md` and `SYNC.md` distinguish three outcomes under Q-34. A retry finds the saved message, an explicitly sent edit follows it in the same thread and an unsent edit stays private. The revised sequence diagram shows a lost receipt between sends. Check both arrival orders, competing actions and recovery after a branch switch.
- `03-discussion.md` and `04-review.md` carry the current assignment through Q-35. Transfer on acceptance, reject a late answer and keep started edits visible for reconciliation. Independent review identified the race with the first edit, so check the assignment and record the start together.
- `04-review.md` applies Q-36 to the rebased stack. Automatically refresh evidence and feedback. Reuse review of unchanged inputs only when verified. Relevant unresolved threads still need the owner, and identical bytes alone cannot prove publication.
- `README.md` records Q-33 through Q-36, updates requirements and review focus, and brings the checkpoint and review record forward after the planning PR merged. Both phases remain ready in sequence and await execution authorization.


## Changed sources

- [03-discussion.md](../670561cc-0167-4255-bb04-a36eeb38ed96-keep-distinct-sends-together-and-recheck-review-/files/03-discussion.md.source)
- [04-review.md](../670561cc-0167-4255-bb04-a36eeb38ed96-keep-distinct-sends-together-and-recheck-review-/files/04-review.md.source)
- [README.md](../670561cc-0167-4255-bb04-a36eeb38ed96-keep-distinct-sends-together-and-recheck-review-/files/README.md.source)
- [SYNC.md](../670561cc-0167-4255-bb04-a36eeb38ed96-keep-distinct-sends-together-and-recheck-review-/files/SYNC.md.source)
