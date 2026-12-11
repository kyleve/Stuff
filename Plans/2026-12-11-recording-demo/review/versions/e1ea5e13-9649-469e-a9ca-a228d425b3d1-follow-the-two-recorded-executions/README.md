# Follow the two recorded executions

- Revision e1ea5e13-9649-469e-a9ca-a228d425b3d1
- Recorded 2026-12-11T19:39:42Z by Codex
- Parents [39bf25c2-d662-43fa-baaa-d12c60dfd89f](../39bf25c2-d662-43fa-baaa-d12c60dfd89f-discard-the-late-permission-reply/README.md)
- [Captured inputs and reading order](inventory.json)

## Why

Reading the actual TLC traces revealed two different late events. In the broken run the older start has already run and publishes after the recorder stops. In the corrected run a stale permission grant returns before that enable ever starts. README.md links the review question to these two executions, 01-recording-indicator.md describes the step to inspect in each run, and illustrations/permission-reply.svg places their final recorder and indicator states side by side with the event that produced them.

README.md also points to the PR file list and the plan revision selector. Those controls reach the model and history from inside the app, where links outside the captured plan pages cannot be opened. It identifies the synthetic events and read-only gallery so reviewers know where to try the replay.


## Changed sources

- [01-recording-indicator.md](../e1ea5e13-9649-469e-a9ca-a228d425b3d1-follow-the-two-recorded-executions/files/01-recording-indicator.md.source)
- [README.md](../e1ea5e13-9649-469e-a9ca-a228d425b3d1-follow-the-two-recorded-executions/files/README.md.source)
- [illustrations/permission-reply.svg](../e1ea5e13-9649-469e-a9ca-a228d425b3d1-follow-the-two-recorded-executions/files/illustrations/permission-reply.svg.source)
