# Keep trusted devices paired when review data resets

- Revision d8781512-1250-4a46-859a-35fc8f7ccf2e
- Recorded 2026-12-08T19:30:27Z by Codex
- Parents [6720353f-524e-48fe-b4ac-1081ac7f8b8e](../6720353f-524e-48fe-b4ac-1081ac7f8b8e-keep-review-decisions-in-the-app-and-give-agents/README.md)
- [Captured inputs and reading order](inventory.json)

## Why

The 0006 to 0011 rollout asked an already trusted laptop for a new code. After trying it, the owner amended Q-32 on December 8. Keep exact build matching and allow breaking review storage changes. Carry valid owner pairings across both. Implementation waits for phase 06.

- README.md, 01-reader.md and 06-api.md separate the identity of a trusted installation from the lifetime of its review data. The first upgrade must bring eligible 0011 devices along. The example follows an offline reply so the owner can see why a reset still needs a fresh snapshot.
- SYNC.md and 07-ios.md require old work to stay out of a replacement store and test revocation separately. A trusted phone can reconnect even when its old queue is unsafe to replay.
- 05-tailscale.md distinguishes the earlier switch to owner grants from routine upgrades. It and 05a-phone.md record the actual service replacement and signed downloads requested after revision twelve. Those releases still clear pairing on reset.
- The overview and 04a-pr-reader.md, 04b-diff-rules.md, 04c-code-discussion.md, 04d-incremental-review.md and 04e-inbox.md also collect the implementation evidence added since the parent. The owner approved development ahead of installed acceptance. Those PRs still follow revision twelve. Their device checks remain open.
- The drawing in illustrations/service-structure.svg and storage table show which records must survive. Only the live figure changed. Earlier captures retain the original layout.


## Changed sources

- [01-reader.md](../d8781512-1250-4a46-859a-35fc8f7ccf2e-keep-trusted-devices-paired-when-review-data-res/files/01-reader.md.source)
- [04a-pr-reader.md](../d8781512-1250-4a46-859a-35fc8f7ccf2e-keep-trusted-devices-paired-when-review-data-res/files/04a-pr-reader.md.source)
- [04b-diff-rules.md](../d8781512-1250-4a46-859a-35fc8f7ccf2e-keep-trusted-devices-paired-when-review-data-res/files/04b-diff-rules.md.source)
- [04c-code-discussion.md](../d8781512-1250-4a46-859a-35fc8f7ccf2e-keep-trusted-devices-paired-when-review-data-res/files/04c-code-discussion.md.source)
- [04d-incremental-review.md](../d8781512-1250-4a46-859a-35fc8f7ccf2e-keep-trusted-devices-paired-when-review-data-res/files/04d-incremental-review.md.source)
- [04e-inbox.md](../d8781512-1250-4a46-859a-35fc8f7ccf2e-keep-trusted-devices-paired-when-review-data-res/files/04e-inbox.md.source)
- [05-tailscale.md](../d8781512-1250-4a46-859a-35fc8f7ccf2e-keep-trusted-devices-paired-when-review-data-res/files/05-tailscale.md.source)
- [05a-phone.md](../d8781512-1250-4a46-859a-35fc8f7ccf2e-keep-trusted-devices-paired-when-review-data-res/files/05a-phone.md.source)
- [06-api.md](../d8781512-1250-4a46-859a-35fc8f7ccf2e-keep-trusted-devices-paired-when-review-data-res/files/06-api.md.source)
- [07-ios.md](../d8781512-1250-4a46-859a-35fc8f7ccf2e-keep-trusted-devices-paired-when-review-data-res/files/07-ios.md.source)
- [README.md](../d8781512-1250-4a46-859a-35fc8f7ccf2e-keep-trusted-devices-paired-when-review-data-res/files/README.md.source)
- [SYNC.md](../d8781512-1250-4a46-859a-35fc8f7ccf2e-keep-trusted-devices-paired-when-review-data-res/files/SYNC.md.source)
- [illustrations/service-structure.svg](../d8781512-1250-4a46-859a-35fc8f7ccf2e-keep-trusted-devices-paired-when-review-data-res/files/illustrations/service-structure.svg.source)
