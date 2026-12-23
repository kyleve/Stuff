# 07 · Request a build for one app

**Status** · `complete` · [STU-407](https://linear.app/kve/issue/STU-407) · Depends on [06](06-ci-and-distribution.md#outcome)

A developer wants Mr Review on their phone. Today labeling that PR `installable` also requests Where. With `installable:mrreview`, only the Mr Review iOS app should be signed. If someone later asks for Where too, both apps can be available on the same PR.

## What happens as labels change?

Each exact `installable:<id>` label requests one app by its stable registry ID. Requests combine. The existing `installable` label still requests every app. Remove that broad label to narrow the selection. A label alone never enables signing. Only enabled, registered apps present at the chosen revision qualify for a new build. As today, an existing request keeps its page even if a build is disabled or the source is absent.

These examples assume two enabled apps, both present and previously published for this PR. A channel is an app’s install page and build history for the PR.

| Current labels on the open PR | Eligible for publication | Pages to retire |
| --- | --- | --- |
| `installable` with or without scoped labels | Both | Neither |
| `installable:where` and `installable:mrreview` | Both | Neither |
| `installable:mrreview` | Mr Review | Where |
| No matching label, or the PR closes | Neither | Both |

When someone removes Where, an older Where build may still finish. Check the live grant for that app before signing, uploading, showing progress and updating the catalog. A label for Mr Review cannot keep Where alive. Retire withdrawn pages together, including pages with only a pending status, and keep release history. A merge conflict that prevents a new build must still allow removal.

For example, replace the Where label with the Mr Review label while a Where run waits in the queue. The old event cannot start a Mr Review build and its Where build has lost authorization. The new request can build Mr Review and retire Where. If another catalog write wins the race and someone restores the Where label before retry, the retry must leave Where alone.

## Steps and checks

1. Give [distribution](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/InstallerKit/Sources/installer_distribution.py), [CircleCI](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/InstallerKit/Sources/circleci_archive.py) and the [feed](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/InstallerKit/Sources/installer_update_feed.py) one label rule. Validate PR identity and the exact planned head. Check both the event request and live authorization. A manual PR dispatch uses the live labels. Keep automatic main selection unchanged. Read no PR code in the controller.
2. Let [the planner](../../.github/workflows/installer-distribution.yml) request retirement alongside publication. Decide cleanup from live labels before waiting for mergeability. Give it an independent output that survives a failed planner and run the retirement command even with a blocked or empty publish matrix. Recheck live labels on every catalog write retry. A relabeled app survives. Preserve one queued workflow per channel, one retirement write and Pages request, missed deployment recovery and the one-job idle path. Include disabled or removed registrations in cleanup.
3. Have `./signing setup --app <id> --pr <n>` add only the scoped label when needed. Preserve concurrent removals throughout setup. If either the broad or matching label already covers the app, redispatch without adding a label. Check for the exact repository label before refresh or enablement if it needs adding. If missing, explain how to create it. Update the [signing rules](../../Tools/InstallerKit/AGENTS.md), dry run, [installer guide](../../Tools/InstallerKit/README.md) and [build instructions](../../.agents/skills/github-workflow/references/installable-builds.md). Make one scoped repository label available per registration. Use them only after the controller lands.
4. From the root run `python3 -m Tools.Testing.tool_tests --group InstallerKit`, `python3 -m unittest Tools.CI.Tests.test_ci_workflows`, `mise exec -- npm run lint` and `./sync-agents` followed by `./sync-agents --check`. Use temporary repositories, fake providers and public commands. Verify the table, unrelated and malformed labels, missing sources, forks, manual dispatch, moved heads, conflicts, failed siblings, retry after relabeling, superseded progress and setup races. No signing, live catalog changes or labeling a PR for rehearsal.

## Review focus

- [Narrowing a request](#what-happens-as-labels-change) — Could a mixed transition leave a withdrawn page online or allow a sibling's label to authorize signing?

## Boundaries and recovery

[US-05 and R-13](README.md#requirements) extend [Q-10](README.md#q-10) for explicit PR requests. [R-03, R-11](README.md#requirements) and [X-01–05](README.md#not-required-and-explicitly-avoided) still apply. Keep the [trusted controller and signing rules](../../Tools/InstallerKit/AGENTS.md). No distribution protocol model exists. The queue and conditional catalog writes stay intact. Test a changed grant at each retry boundary deterministically.

If rollout fails, stop new scoped requests, inspect existing grants and replay the corrected controller against current labels. An older controller does not understand scoped requests. Never add a broad label to recover a narrow request. Historical downloads remain intact.

## Outcome

[PR #814](https://github.com/kyleve/Stuff/pull/814) delivers the label change at `73977dccb` under the [Phase 07 revision](README.md#review-and-delivery). The planner and feed landed on the branch together in `89d9afea4` so scoped grants and retirement stay consistent. Setup and operator instructions followed.

The [commands above](#steps-and-checks) passed 217 Python and 25 Ruby InstallerKit tests and 49 workflow tests. Lint, guidance and whitespace checks passed. `./ide --no-open` and `mise exec -- ruby Tools/InstallerKit/signing_preflight.rb "$PWD" "$PWD"` verified Where, its widgets and its share extension without signing. This checkout had no Mr Review or Throw app source.

Independent review against `8557e1bc2` exercised 256 pairs of event and live label sets and 15 nonempty manual sets with fake providers. The lead fixed manual cleanup, rejected mismatched PR numbers even at the same commit, and covered a missed Pages dispatch after the final request disappeared. The reviewer rechecked the retry and the publication gate. An existing grant survives a catalog conflict. A manual retirement retry can redeploy an already retired catalog without another write.

## Resume point

The repository now has all three scoped labels. No labels were applied to PRs and no live archives, releases or Pages changes were requested for verification. The controller takes effect on merge. Check the next authorized scoped request for its exact app and head. The follow-ups are complete. See [shared discovery](07a-app-ownership.md#outcome), [registration](07b-app-registration.md#outcome) and [focused CI](07c-focused-native.md#outcome).
