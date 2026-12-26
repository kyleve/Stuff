# 05a · Queue releases to the shared Pages site

- Status: outline
- Depends on: [05.2 · Offline assembly](05.2-offline-assembly.md)
- Shared context: [Overview](README.md)

## Summary

Two products releasing to the same Pages site can overwrite each other’s changes if they both start from yesterday’s deployment.

1. **Release one product while another build is broken.** Keep a separate release for each Flyover app alongside InstallerKit and Station Type. Reuse verified copies of unchanged sites from a private repository. A missing or damaged archive blocks the release.
2. **Queue deployments while builds run in parallel.** Choose the companion versions after entering the queue so the next deployment preserves the previous fix.
3. **Keep the last confirmed site recoverable.** Resolve an interrupted deployment before retrying or deleting any rollback copies.

## Which work waits?

Build and check each product independently. An upload gives us a **candidate**. Only a successful deployment tells us which version users got. Queue the publisher in `Stuff` from the first read of the deployed versions through confirmation and recording of the new set. Use a dedicated publisher workflow in Stuff. Every product, manual request, retry and rollback enters its single workflow-level GitHub Actions concurrency group with `queue: max` and `cancel-in-progress: false`. Keep product builds outside that workflow.

Illustrative example. A broken Mr Review build leaves its last good website M1 live. Where and the installer can still ship. Each letter identifies a complete website, including the viewer for each Flyover app.

| Turn in the queue | InstallerKit | Station Type | Where | Mr Review |
| --- | --- | --- | --- | --- |
| Last successful deployment | I1 | S1 | W1 | M1 |
| InstallerKit publishes I2 | **I2** | S1 | W1 | M1 |
| Where reads that deployment and publishes W2 | I2 | S1 | **W2** | M1 |

If Where chose companion sites before waiting, the last row could contain I1. Queue **one website** at a time. Assemble the whole site inside the queue. No other app needs to rebuild.

Suppose Pages accepts W2 and the publisher stops before updating `live.json`. The next release could read W1 and undo W2. Block the queue and cleanup until we can establish which versions went live. [Q-20](README.md#questions-and-resolutions) leaves the evidence needed to resume open for 05a refinement.

[Today's workflow](../../.github/workflows/installer-pages.yml) replaces a waiting fresh request with a newer one. It can do that because it rebuilds the site from shared state. [GitHub's longer queue](https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#example-queueing-multiple-pending-runs) allows 100 pending runs and cancels further arrivals. Arrival at the queue can differ from dispatch order. Preserve candidates for retry and report a missing or cancelled dispatch. Use the built-in queue first.

## What starts a release?

Preserve main push and manual paths even when signing is disabled. A main push can build the installer, Station Type and every registered Flyover website with an eligible capture independently. A viewer change can reuse [each app’s own verified images](05-flyover-and-pages.md#can-the-viewer-run-without-capture). A failed build must not cancel another or gate its publication. Manual rebuilds use trusted main. A retry may request the same candidate subject to freshness checks.

Today [the catalog writer](../../Tools/InstallerKit/github_catalog.py) and [Flyover](../../Tools/Flyover/flyover_distribution.py) both request Pages. Route catalog changes to the installer builder. Send each newly published capture to its app’s builder. Give each app a stable product key, for example `flyover/where`. A trusted step verifies and uploads the finished website and requests publication for just that key. Keep signing and catalog writes separate.

## Who stores and publishes what?

- **Stuff** keeps source, public signed IPAs, the authoritative update catalog and the workflow that deploys to the existing Pages site.
- **A private deployment repository** keeps candidates and rollback copies as versioned [Release assets](https://docs.github.com/en/rest/releases/assets). The [December 23 Flyover archive](https://github.com/kyleve/Stuff/releases/tag/flyover-atlas-51297838471-1) alone was about 425 MB. Record the last confirmed deployment as a map from product key to verified version. Proposed names are `Stuff-Deployments` and `live.json`. Pin each product's asset identity, size, digest, route, format and original Stuff revision and build identity. Record the installer catalog revision too. For each Flyover app keep [05’s capture identity](05-flyover-and-pages.md#what-crosses-the-boundary) and viewer revision separately. The private release tag belongs to the storage repository and proves neither. A public daily capture contains no viewer and cannot serve as a rollback copy of the website.
- **The trusted publisher** uses a [GitHub App](https://docs.github.com/en/apps/creating-github-apps/authenticating-with-a-github-app/making-authenticated-api-requests-with-a-github-app-in-a-github-actions-workflow) installed only on the private repository. The built-in token is scoped to Stuff. Limit private read and write access to the corresponding trusted steps. Only the Stuff deploy job gets Pages permission. Pass files to assembly. Give renderers, PR jobs and signing workers no storage credentials. Keep private inputs and credentials out of the public tree.

## What if a release fails or arrives late?

1. On first use, require a verified baseline for the installer, editor and every live Flyover site before switching publishers. On later turns, resolve any interrupted deployment and read the last confirmed set. Check whether this candidate is still authorized for its product. Decide how to establish ordering under Q-20 before implementation. A slower old build or duplicate cannot replace a newer release. An unrelated release cannot invalidate another product's pending change.
2. Replace just that key. Fetch every other pinned website even if newer candidates exist. Verify each archive and build a fresh tree with [05.2’s assembler](05.2-offline-assembly.md#which-sites-go-into-the-deployment). Add an app on its first successful publication. Retire its route and directory entry together on explicit removal. Reject a delayed candidate for a retired ID. Reject missing, corrupt or incompatible inputs before upload. Preserve the last successful deployment on failure.
3. An installer request must still match the authoritative catalog before deployment. If retirement raced rendering, discard the stale candidate and request fresh output. If a PR retires while I1 is live and Where goes first, W2 still serves I1. I2 removes the retired paths when it goes live. After that, even a delayed retry of I1 must never restore those paths. For an intentional installer rollback, authorize a new request for an earlier compatible template against the **current** catalog and artwork. Restoring historical manifests could reactivate retired builds. Test [the retirement example](experiments.md#what-survives-retirement).
4. Record the intended set and attempt before submitting one complete Pages artifact. Advance the live record only after confirmed success. If acknowledgement is lost, reconcile the attempt with Pages before another write or cleanup. Stop for recovery if the result is ambiguous. [Partial retries can reuse earlier job outputs](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/re-run-workflows-and-jobs). Require fresh assembly against the current set or a full rerun. Run retention only after confirmed success. Protect live, pending and rollback assets, including during recovery. Preserve [Flyover's retention rules](../../Tools/AGENTS.md#flyover-publication) for each app’s capture releases.

## Refinement trigger and resume point

After 05.2, give the trusted publisher its own code, the assembler and verified archives. Rehearse the table in both orders with fake providers, no product sources, build commands or signing tools. Withhold or corrupt the pinned editor archive. The installer release must then stop before Pages upload. Never fall back to a rebuild or to an unverified candidate.

Repeat the queue rehearsal with the actual candidate format. Break Mr Review’s website build and check that Where deploys while Mr Review’s previous site stays byte-identical. Rehearse first publication, retirement and a late app retry. Include a failing editor, an older same-product retry, a queue overflow, an old workflow retry at cutover, a catalog write during rendering, a deployment accepted before a crash and a delayed cleanup. Verify byte-identical companions, a recoverable version record and no return of retired manifests after I2. A failed or missing deployment must never be reported as live.

[Q-20 and Q-35](README.md#questions-and-resolutions) cover recovery, ordering, cutover and per-app sites. Decide how a queued viewer change and a newer capture for the same app preserve both updates. Start with deterministic interleavings. Reconsider a small TLA+ model if recovery ordering still changes the design. No existing model owns Pages deployment.

[US-02, US-04 and R-06, R-09–12](README.md#requirements) apply. [X-01–03](README.md#not-required-and-explicitly-avoided) apply. Verification uses temporary files and fake services. Provisioning the private repository and App, configuring credentials and switching live traffic require separate authorization. No implementation started.
