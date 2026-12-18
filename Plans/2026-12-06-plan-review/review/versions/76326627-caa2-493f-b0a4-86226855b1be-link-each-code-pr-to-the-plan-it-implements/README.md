# Link each code PR to the plan it implements

- Revision 76326627-caa2-493f-b0a4-86226855b1be
- Recorded 2026-12-08T16:31:24Z by Codex
- Parents [9598f16c-a993-4168-88ca-bc2071c83d72](../9598f16c-a993-4168-88ca-bc2071c83d72-review-a-pull-request-from-first-read-to-the-nex/README.md)
- [Captured inputs and reading order](inventory.json)

## Why

The owner asked whether the way we open and stack PRs could simplify Mr Review. Ten PRs in the original stack touched this plan. Inspecting their changed paths could never reliably tell us where to save a comment.

- README.md revises Q-41 and R-14. Keep planning work in separate PRs, give the planning agent responsibility for registration and Git reconciliation, and retain the original decisions and review findings for comparison. Incremental review is unchanged pending discussion.
- 04a-pr-reader.md replaces automatic branch management and ancestry matching with an explicit phase, named revision and planning PR in the description. Both versions of a plan can share a registered conversation. Unstructured PRs remain readable. The revised checks cover stale references, evidence-only follow-ups and bringing the publication parent and live discussion together for existing batch and clearance checks.
- illustrations/plan-stack.svg shows why an earlier code PR opens its original proposal even after a new planning PR appears.
- 04e-inbox.md counts a shared thread once using its registration, while keeping progress separate for each PR.


## Changed sources

- [04a-pr-reader.md](../76326627-caa2-493f-b0a4-86226855b1be-link-each-code-pr-to-the-plan-it-implements/files/04a-pr-reader.md.source)
- [04e-inbox.md](../76326627-caa2-493f-b0a4-86226855b1be-link-each-code-pr-to-the-plan-it-implements/files/04e-inbox.md.source)
- [README.md](../76326627-caa2-493f-b0a4-86226855b1be-link-each-code-pr-to-the-plan-it-implements/files/README.md.source)
- [illustrations/plan-stack.svg](../76326627-caa2-493f-b0a4-86226855b1be-link-each-code-pr-to-the-plan-it-implements/files/illustrations/plan-stack.svg.source)
