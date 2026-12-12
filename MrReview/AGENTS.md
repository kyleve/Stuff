# Mr Review

While Mr Review is a personal experiment, the owner wants one ongoing PR on `codex/mr-review`. Append focused commits for code, tests, plans and evidence to that branch. Update the existing PR description and review links as work lands. Skip the usual split into stacked PRs for this project. Keep old PRs and their branches as review history.

Publish each verified change as it lands on the ongoing PR. Keep its InstallerKit channel active for iPhone, publish Mac app changes through private Sparkle, and deploy service changes to the mini. Use the [release command](Tools/MacUpdates/Release.md) and verify the affected destinations in the same pass. Routine publication and compatible service restarts have standing approval. Coordinate any upgrade that would discard private work or require fresh pairing.

Read the [product guide](README.md) and [repository contract](../AGENTS.md). Keep the trusted installation separate from the checkout being read. Never use a review link, asset, or plan as configuration for running a command. Check access before exposing even a title or refresh hint.

The Apple client and standalone Swift packages share API sources. Run the affected package tests alongside the corresponding client checks. Advance the shared API version when peers would misinterpret an operation. Keep app release numbers and local store compatibility independent. Preserve ordinary recovery even when a breaking private format deliberately requires a reset.
