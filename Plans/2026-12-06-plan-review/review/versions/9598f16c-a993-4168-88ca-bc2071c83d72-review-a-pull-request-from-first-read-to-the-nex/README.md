# Review a pull request from first read to the next push

- Revision 9598f16c-a993-4168-88ca-bc2071c83d72
- Recorded 2026-12-08T02:44:13Z by Codex
- Parents [f76033d6-d4ee-484e-946a-ec2403044d63](../f76033d6-d4ee-484e-946a-ec2403044d63-pair-an-owner-device-with-one-short-code/README.md)
- [Captured inputs and reading order](inventory.json)

## Why

The laptop can now reopen a real plan. The owner asked to design a complete PR review before starting the next implementation. This revision records the choices from that walkthrough.

- README.md records Q-40 through Q-46, the revised requirements, build order, shared verification steps and both design reviews. The five PR phases are ready as plans. Earlier installed checks, owner review and separate execution authorization still matter.
- 04-review.md points to the later connection between a PR and its agent so the existing plan walkthrough can finish independently.
- 04a-pr-reader.md takes a reader from automatic discovery through a continuous patch, stack jumps and image comparison. Sharing one conversation across related PRs calls for a retained checkout, explicit handling of ambiguity and recovery that protects unpublished comments.
- 04b-diff-rules.md makes the snapshot exception reproducible. Previewing and copying a patch keeps reusable preferences reviewable in Git. Only temporary overrides save directly. illustrations/mixed-hunk.svg shows why a visible version and a folded hash still share one review decision.
- 04c-code-discussion.md distinguishes private questions, selected drafts and the whole pending GitHub review. The last read can race another client, so keep receipts, reconcile uncertain delivery and require separate owner actions to resolve or reopen.
- 04d-incremental-review.md counts hidden lines on the one-tap hunk action. Each item keeps its own baseline so resuming after a push can show changed reviews and the full unseen work together.
- 04e-inbox.md groups outstanding PRs by stack and limits optional interruptions to replies, decisions, failures needing attention and reminders. Ordinary pushes stay visible on Home.
- Since the last named proposal, 05-tailscale.md and the overview also gained earlier implementation evidence from the pairing and login-service PRs. They explain supervision, the private Serve trial, laptop pairing and reuse after relaunch, and which installed checks remain. That work made this design pass possible.


## Changed sources

- [04-review.md](../9598f16c-a993-4168-88ca-bc2071c83d72-review-a-pull-request-from-first-read-to-the-nex/files/04-review.md.source)
- [04a-pr-reader.md](../9598f16c-a993-4168-88ca-bc2071c83d72-review-a-pull-request-from-first-read-to-the-nex/files/04a-pr-reader.md.source)
- [04b-diff-rules.md](../9598f16c-a993-4168-88ca-bc2071c83d72-review-a-pull-request-from-first-read-to-the-nex/files/04b-diff-rules.md.source)
- [04c-code-discussion.md](../9598f16c-a993-4168-88ca-bc2071c83d72-review-a-pull-request-from-first-read-to-the-nex/files/04c-code-discussion.md.source)
- [04d-incremental-review.md](../9598f16c-a993-4168-88ca-bc2071c83d72-review-a-pull-request-from-first-read-to-the-nex/files/04d-incremental-review.md.source)
- [04e-inbox.md](../9598f16c-a993-4168-88ca-bc2071c83d72-review-a-pull-request-from-first-read-to-the-nex/files/04e-inbox.md.source)
- [05-tailscale.md](../9598f16c-a993-4168-88ca-bc2071c83d72-review-a-pull-request-from-first-read-to-the-nex/files/05-tailscale.md.source)
- [README.md](../9598f16c-a993-4168-88ca-bc2071c83d72-review-a-pull-request-from-first-read-to-the-nex/files/README.md.source)
- [illustrations/mixed-hunk.svg](../9598f16c-a993-4168-88ca-bc2071c83d72-review-a-pull-request-from-first-read-to-the-nex/files/illustrations/mixed-hunk.svg.source)
