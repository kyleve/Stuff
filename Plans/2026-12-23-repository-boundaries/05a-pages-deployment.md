# 05a · Independent Pages publication

- Status: superseded
- Depends on: None
- Replaced by: [05.2 · Assemble and deploy the whole site](05.2-offline-assembly.md#who-queues-the-refresh)
- Shared context: [Overview](README.md#what-can-ship-independently)

## Summary

Letting one website go live while another builder was broken would have required [a second publication system](https://github.com/kyleve/Stuff/blob/91d132a9121574e59c9676a00b44fd33b6235f49/Plans/2026-12-23-repository-boundaries/05a-pages-deployment.md).

1. **Keep the independent builders.** Each release unit still owns its files and checks. The existing Pages workflow queues one complete refresh from published inputs.
2. **Cancel separate website publication.** Do not provision a private deployment repository or GitHub App, save website candidates or rollback copies, or track a live version per unit. A broken required site now blocks the refresh.

## Decisions and revisions

On December 26 the owner chose [one deployment](README.md#what-can-ship-independently) after comparing [build and transfer costs](experiments.md#what-did-the-pages-workflow-spend-time-on). [05](05-flyover-and-pages.md#how-should-pages-retry) covers safe retries at the first workflow change. [05.2](05.2-offline-assembly.md) covers final assembly and deployment. This proposal never ran. There is no migration or deletion step.
