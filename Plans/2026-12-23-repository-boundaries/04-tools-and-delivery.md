# 04 · Separate repository commands from delivery authority

- Status: outline
- Depends on: [03](03-installer-handoff.md)
- Shared context: [Overview](README.md)

## Summary

The [distribution command](../../Tools/InstallerKit/installer_distribution.py) and the feed writer call each other to decide which builds to offer.

1. **Give release and retirement decisions one owner.** A maintainer should be able to test eligibility without writing a catalog or contacting GitHub.
2. **Keep retired builds out of the installer.** If a PR loses its installable label during an archive, finishing the build must never reactivate the channel.
3. **Reuse tools without importing release policy.** Give a second command the same tested package setup when it needs a shared dependency.

## Known design and assumptions

**First change.** Give one pure module the channel, eligibility, freshness and retirement decisions used by both commands. The trusted workflow reads the event, current remote state and app registration and passes values in. The archive adapter receives a request. The release and feed adapters validate a receipt, recheck current state and conditionally write. Keep the signing profile registry, credentials and Fastlane lane behind the signing entry point.

| Owner | Allowed to consume | Keep outside |
| --- | --- | --- |
| Installer catalog and presentation | Versioned public data, display registration and artwork | API tokens, events and shipping policy |
| Delivery policy | Event and channel state, verified build identity | Network, filesystem mutation and subprocesses |
| Controller and adapters | Policy, explicit GitHub and CircleCI clients, trusted configuration | PR code running with controller credentials |
| Native client and UI | Public catalog, install URLs and app-provided state | Release authoring or repository commands |

A publishing step takes an artifact **and new evidence of eligibility**. Having a green build never grants permission. Stale runs, rejected receipts, missing artifacts and failed uploads must never replace the previous successful build. Still record the current attempt’s failure when required. Retiring a channel clears progress and disables installation while preserving its history. Keep the two unsigned controller checks and the separate main-only signing context.

**Next independent changes.** Apply [the packaging trial](experiments.md#will-a-package-catch-a-missing-import-dependency) where there is a real second consumer. Good candidates are the CircleCI transport shared by Flyover and InstallerKit, and a local Ruby gem around file transactions shared by agent installation, icons and regions. Keep shared adapters free of product imports. Put test-only support in the consuming project's tests until a second suite needs a fixture. Do not give reporting commands a path back into deployment. Migrate one command with its tests per change.

## Refinement trigger and resume point

After 03, measure its fresh install and trace the current and previous controller commands. Establish which historical callers must still work [under Q-10](README.md#questions-and-resolutions) before moving a deployed entry point. Show that an eligibility edit has one owner, removing the import breaks only its declared consumers, and both real package checks and fake-provider tests catch a stale job, delayed workflow, retirement, retry and lost dispatch. A second first-class package should eliminate a real cross-directory import.

[US-02, US-03 and R-03, R-06, R-07](README.md#requirements) apply. Follow [X-01–03](README.md#not-required-and-explicitly-avoided). No bulk rewrite, rotation of secrets or change to public URLs. No implementation started.
