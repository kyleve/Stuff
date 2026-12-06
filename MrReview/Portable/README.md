# MrReviewDocuments

This Swift package builds independently of the app and its Apple frameworks. It uses Swift Markdown for source locations and parsed links, with CryptoKit on macOS and system OpenSSL on Linux. Use Swift 6.2 or later. Install Git and, on Ubuntu, `libssl-dev`. Run `swift test --package-path MrReview/Portable` from the checkout root.

## Reading

Create a `PlanLibrary(root:)` for a Git checkout or linked worktree. `discover()` returns series directory names. `scan()` returns their local identities, parsed content or explicit failures. `read(series:)` provides the same content with source bytes and assets for that series. All three perform synchronous filesystem work. Run them away from the UI and request loops. The caller owns grants, pairing and service-bound public IDs.

Start with each dated plan’s overview and numbered pages. Follow in-series Markdown links, embedded images and explicit [review inputs](../../Plans/README.md). Preserve the overview’s linked numbered page order, then append remaining numbered pages and linked supplements. Focus questions use parsed headings, optional quoted paragraph text or unique embedded figures. Ambiguous placements retain their original question and source line. A figure embedded in prose has its own block following that prose. Code, diagrams and raw HTML retain their source. Consumers must treat it as untrusted.

A digest covers sorted logical paths, media kinds and exact input bytes. Missing inputs appear as issues. A changed checkout registration requires a new selection. A scan can reuse parsing only after checking membership and actual bytes. A read rechecks its inputs, so edits racing a read can require a refresh. Editors outside the service can make later changes at any time.

## Boundaries

Run tools from a trusted installation. The package invokes system Git only for `ls-files` with a fixed environment, explicit checkout, disabled monitor and hooks, and no external diff or filter operations. It uses repository ignore rules with global and system Git configuration disabled. Include unpublished working files that match the input rules. Keep private files outside the series or ignore them in the repository. Do not rely on a personal global excludes file. Supply local Git metadata from a checkout you control.

Open path components relative to directory descriptors. Refuse symlinks, multiply linked or special files. Never fetch remote content. Current bounds are 512 inputs, 32 path components, 2 MiB per page, 16 MiB per asset and 64 MiB per series. Limit review focus to 512 entries and 65,536 marked blocks across the series, counting overlapping placements separately. An unavailable page or asset has no silent replacement. Inspect issues before sharing.
