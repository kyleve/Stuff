# MrReviewDocuments

This Swift package builds independently of the app and its Apple frameworks. It uses Swift Markdown for source locations and parsed links, with CryptoKit on macOS and system OpenSSL on Linux. Use Swift 6.2 or later. Install Git and, on Ubuntu, `libssl-dev`. Run `swift test --package-path MrReview/Portable` from the checkout root.

## Reading

Create a `PlanLibrary(root:)` for a Git checkout or linked worktree. `discover()` returns series directory names. `scan()` returns their local identities, parsed content or explicit failures. `read(series:)` provides the same content with source bytes and assets for that series. All three perform synchronous filesystem work. Run them away from the UI and request loops. The caller owns grants, pairing and service-bound public IDs.

Start with each dated plan’s overview and numbered pages. Follow in-series Markdown links, embedded images and explicit [review inputs](../../Plans/README.md). Preserve the overview’s linked numbered page order, then append remaining numbered pages and linked supplements. Focus questions use parsed headings, optional quoted paragraph text or unique embedded figures. Ambiguous placements retain their original question and source line. A figure embedded in prose has its own block following that prose. Code, diagrams and raw HTML retain their source. Consumers must treat it as untrusted.

A digest covers sorted logical paths, media kinds and exact input bytes. Missing inputs appear as issues. A changed checkout registration requires a new selection. A scan can reuse parsing only after checking membership and actual bytes. A read rechecks its inputs, so edits racing a read can require a refresh. Editors outside the service can make later changes at any time.

## Boundaries

Run tools from a trusted installation. The package invokes system Git only for `ls-files` with a fixed environment, explicit checkout, disabled monitor and hooks, and no external diff or filter operations. It uses repository ignore rules with global and system Git configuration disabled. Include unpublished working files that match the input rules. Keep private files outside the series or ignore them in the repository. Do not rely on a personal global excludes file. Supply local Git metadata from a checkout you control.

Open path components relative to directory descriptors. Refuse symlinks, multiply linked or special files. Never fetch remote content. Current bounds are 512 inputs, 32 path components, 2 MiB per page, 16 MiB per asset and 64 MiB per series. Limit review focus to 512 entries and 65,536 marked blocks across the series, counting overlapping placements separately. Optional inline asset source shares a 4 MiB JSON budget per map. A source omitted for size still contributes its original bytes and digest. An unavailable page or asset has no silent replacement. Inspect issues before sharing.

## Named history

Use the [Mac command](../Tools/README.md) to prepare and record. Keep the serialized `PreparedRevision` and exact explanation outside the checkout. Review the paths and content against every parent. Mention each changed logical path in the explanation, including removed files and the initial scope. The validator checks coverage. The author is responsible for explaining the reasons.

Each dated series owns its `review/versions/` tree. The immutable directory name starts with the full revision UUID. Its Markdown log links parents, changed files and the complete `inventory.json`. Each inventory input gives its logical path, owning revision ID and SHA-256 digest. To recover it, find that owner's directory and read `files/<logical path>.source`. Reused bytes can belong to an earlier ancestor. Resolve links against the logical paths. `archivedPath` returns the exact series-relative path after validation.

`history(series:)` verifies entries, including the original map and explanations. Derive additions, removals and changed byte digests against each parent from the verified inventories. Each log, inventory or expanded parent comparison list can occupy up to 2 MiB. Together they can occupy up to 64 MiB per validation. A single tip owns reading order. Multiple tips remain inspectable in deterministic branch-list order. Use explicit IDs for comparisons until reconciliation. `check(series:)` rejects divergent tips. A pinned `read(series:revision:)` validates its ancestors independently of later or unrelated damage. `historyDigest` returns nil before adoption and checks all archived bytes on each poll. A matching previous verification saves parsing. The reader can call `reviewHistory(series:)` for surviving entries plus an issue when damage prevents full validation. Its digest distinguishes an incomplete view even when the same entries previously formed a complete timeline. Use explicit IDs until repaired. Strict publication checks still fail.

A recorder locks the series directory, checks the original registration and request, writes into a fresh `mr-review-stage-*` directory in that worktree's Git administration directory, verifies the result, rechecks the live inputs and history, then installs by exclusive rename. The two directories must share a filesystem. Other editors and Git can still change the draft. After interruption inspect history and retry the same request. A matching installed ID returns the prior result. Never promote a leftover stage manually. Remove abandoned stages only after ensuring no recorder is using them.

## Independent publication check

Build `swift build --package-path MrReview/Portable --product mr-review-check` from the trusted installation. Run `mr-review-check check-all CHECKOUT` on an export of the exact Git tree to publish. Include every series overview and everything under every `review/versions/`. No Git metadata, private store, live assets or running service is needed. The validator allows an unadopted repository. Separately compare immutable entries with prior published trees to detect whole-entry deletion or a coordinated rewrite.
