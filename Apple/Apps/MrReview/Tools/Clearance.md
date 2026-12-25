# Check a plan before signing off

A reply can settle a question for you while its thread is still open. Resolve it in the channel where it was raised. Mr Review checks the entire series, including earlier pages and merged PRs. Sign-off asks whether the plan is settled. Completion also needs delivery evidence for the selected work. Neither result grants permission to act.

## Choose the checkout and evidence

Run the trusted installation’s command against the designated review checkout. Pass `--checkout /absolute/path` before the subcommand if these differ. Reconcile unpublished work there first. A clean clone cannot see another checkout’s pending discussion. Record the owner’s designation or explicit transfer confirmation. Never infer this from the registration hash.

```sh
series=Plans/YYYY-MM-DD-topic
private=$(mktemp -d)
./mr-review clearance inputs "$series" > "$private/inputs.json"
```

Inspect that private snapshot, including detached conversations, latest events, source hashes and named history. Check device queues before relying on the Mac. Prepare a private JSON request outside Git. Here is an illustrative first pass.

```json
{
  "registration": "copy from inputs",
  "checkoutEvidence": "Owner designated this checkout in the December 6 review",
  "fingerprint": "copy from inputs",
  "scope": "03-discussion.md",
  "criteria": [{
    "criterion": "Recover the same receipt after restart",
    "guidanceIDs": [],
    "source": "03-discussion.md#interrupt-every-write",
    "evidence": ["Link to the verified revision and restart test"]
  }],
  "sources": {},
  "links": [{
    "url": "https://github.com/example/project/pull/7",
    "comparison": null,
    "dispositions": {}
  }],
  "exclusions": {},
  "publicationPR": "https://github.com/example/project/pull/7"
}
```

- Select a numbered page or `series`. Map each effective requirement by note ID. A criterion may carry its own page `scope` to defer evidence for later work. Review actual sources, authority, acceptance and results. The command cannot judge whether a citation proves a claim.
- Use series-relative paths for mapped plan inputs. For a governing repository file outside the plan, use its repository path and include that path with its reviewed lowercase SHA-256 in `sources`. Recheck cited rules even when the plan is unchanged.
- List **all** linked PRs, including merged and earlier planning PRs. Use canonical github.com URLs. The checker also looks for links in plan inputs, discussion and prior checks. Explain unrelated examples by URL in `exclusions`. Only the operator’s explicit list initiates GitHub reads. Reconcile associations missing from the files yourself. For a genuinely unlinked series use an empty list, omit `publicationPR` and give an `unlinkedReason`.
- Stage the exact intended files. The command compares them to the live series. Keep private requests, responses and credentials outside the checkout.

## Reconcile PRs found while browsing

When you open a PR, Mr Review remembers possible associations for each plan already registered in that repository. A structured reference adds both the current PR and its named planning PR. A changed plan path adds the current PR, including a deleted or renamed path. A later description edit, a merge, repository retirement or a device reset cannot clear those observations. The mini keeps them in a private `observed-reviews` directory for the designated checkout. They grant no permission to fetch feedback.

When `clearance inputs` includes `observed`, inspect the URLs and reasons alongside the tracked handoff. Include each relevant URL in `links` and explain each unrelated URL in `exclusions`. Copy `observedDigest` into the private request after reconciling them. A newly observed association invalidates the dated result and requires a fresh reconciliation, even if a watch already excluded that URL for another reason. If a check is in progress, retry opening the PR after it finishes.

Keep recording every planning and implementation PR and its governing revision in the tracked handoff. The mini can miss reviews it never opened, references removed before registration and activity from other checkouts. Reconcile those before a transfer or a decision.

For a series with observed PRs, paired readers show decision status and direct you to the mini for details. A private report may name repositories no longer available to those devices. Inspect the local result for the specific blockers. Check the public suitability of every association and explanation before publishing a claim.

## Read the result

```sh
./mr-review clearance check "$series" < "$private/request.json" > "$private/result.json"
```

Read both decisions and the full feedback in `remote`. Unknown inputs withhold a decision. Copy each inspected pair of tree IDs into its link’s `comparison`. For each feedback URL supply a disposition like the following in that link’s `dispositions`.

```json
{
  "https://github.com/example/project/pull/7#discussion_r123": {
    "fingerprint": "copy after reading the entire item",
    "disposition": "addressed",
    "reason": "Link to the answer and the check covering the change"
  }
}
```

Use `outstanding` for unfinished work or `excluded` with a reason for irrelevant material. An addressed, unresolved inline thread still blocks. Only its owner can decide it is settled. Refresh after any change. The collector reads paginated conversations, reviews, threads and replies twice and rechecks heads. It compares the merge-base and head trees. An unchanged comparison can survive a rebase. Changed inputs or missing pages need another look. GitHub can change after the reported time.

Use `watch` instead of `check` to opt into repeated checks while the Mac service runs. It keeps the request privately and polls about every two minutes. A later successful manual check refreshes that configuration. Run `./mr-review clearance stop "$series"` to stop. The app can only read the dated report. It cannot configure GitHub access. A missing, stale or unverifiable result needs a fresh check. A watch never posts, approves or commits.

## Record and verify an authorized decision

1. Include the intended status and supporting evidence in the staged tree. For a linked decision first bring the publication PR to the reviewed parent. Check the result again. Run `clearance sign-off` or `clearance complete` with the same series and private stdin. This adds one proposed record under `review/checks/`. Inspect it for public suitability, including reasons, links and checkout evidence. Avoid local paths and secrets.
2. Stage that record. Run `python3 -m Tools.CI.ci_review_history --staged` and inspect the exact diff. Commit the reviewed tree plus the record. Run `clearance prepare-push` with the request. It pins that one successor and verifies its parent, tree and record. Reconcile any drift before publishing.
3. Publish through the normal authorized workflow. Run `clearance verify` with the request even after a lost push response. This checks arrival, refreshes feedback and compares local inputs again. Reconcile new feedback and repeat with updated dispositions. Arrival proof stays private and can survive a later rebase. Identical content alone cannot prove arrival. If proof is missing, report **Publication unverified**. An unlinked check can verify the local commit only.
4. Report the checked time, exact revision, both results, outstanding questions and unaffected work. Keep earlier records intact if new information reopens a decision. Repeat review for changed inputs. Retain the original checkout until unpublished work and private proof are reconciled.

The trusted command uses fixed Git plumbing, disables hooks, filesystem monitors, lazy fetching and external diff helpers, and clears inherited Git configuration for those reads. It reads GitHub with the operator’s authenticated `gh`. The checkout and local account must be trusted for decisions and authorship. Imported histories alone cannot establish identity.
