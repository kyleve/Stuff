# Delivering code feedback

Read the entire conversation, review list, inline threads and both sets of nested comments through `GitHubDiscussion.read`. A failed page invalidates that refresh. Show a warning and the date of the last complete read. Keep submitted reviews, pending GitHub work and private drafts distinct.

## Before publication

Only the trusted mini invokes `gh`. Enable writes at the service composition root after verifying the supported operations. GitHub credentials and arbitrary API requests never cross the paired interface.

Bind the preview to the authenticated owner, enabled repository generation, PR, exact comparison, inspected thread contents and selected draft versions. Display each draft’s `publicationBody`, including any agent attribution, plus the race warning. A new thread needs the exact GitHub path. A range needs the source text of every selected line joined with LF, without adding a final newline. The old side identifies the merge base and the new side identifies the head. A file target omits both side and range. A reply also names its existing thread. Keep unsupported targets private.

GitHub’s file endpoint covers at most 3,000 changed files and can omit patch data. The adapter refuses delivery when it cannot verify the complete file inventory or the requested lines. A file comment can still work when text is unavailable. An old name on a rename may need a fresh selection. Keep the original draft.

## One explicit submission

Serialize work across paired devices by immutable account, repository and PR identity. Keep network waits outside the library lock.

1. Recreate the preview from trusted state. Compare exact bytes with `matchesExactly`. Reject an existing pending review. Persist the authorized operation and freeze its selected versions. Another operation ID cannot bypass a hold.
2. Before each step, verify the pinned comparison and anchors with `verifyTargets`, then read fresh feedback. Recheck authority and the selected versions locally. Call `prepare` on the service-owned journal. Save the changed journal even when the result is nil.
3. Check cancellation, authority and the active operation immediately before saving a write intent. Cancellation observed at the final check leaves the previous stage available for explicit continuation. Cancellation racing with the save can still reach GitHub. After a successful save, hand the write to the worker without another cancellation gate. Record its acknowledgement through `accept` and save before continuing. A timeout, process death or failed save after dispatch leaves the persisted operation uncertain. No automatic replay is safe.
4. After the final write, use a complete fresh read to reconcile actual membership and links. Retire only the matching versions with verified publication receipts. Keep newer edits and expose changed contents or targets. Refresh feedback, draft state and clearance on connected devices.

The only publication event is `COMMENT`. The adapter addresses the exact pending review for every new thread, reply and submission. [GitHub’s review mutations](https://docs.github.com/en/graphql/reference/pulls) cannot atomically check the PR comparison and entire review membership at the moment of submission. Changes between the final check and the remote write can still affect what gets published.

## Recovery

**Check GitHub** reads the remote state and reconciles a submission or a pending thread action without sending another write. A submitted review can still be missing proof for individual comments. Save exact matches across checks. If A matches today and B matches tomorrow, both versions can be retired even when A has since been edited. Show current changes separately and never reopen a submitted review for writing. A verified partial pending review can continue under the same operation after explicit confirmation. An unknown create or add result stays on hold. Matching text cannot prove ownership. A lost submit acknowledgement can be settled from the recorded review ID, exact comment IDs and published state.

Finish unrelated or changed pending reviews on GitHub. If the owner confirms discarding a known pending review there, `confirmDiscard` checks the account, PR, complete feedback and a separate missing-node response. A missing list item alone cannot release a hold. A lost create without an ID or an uncertain final submission remains protected.

Resolve and reopen use separate persisted actions. Check the complete selected thread and current permissions. Save the uncertain action before dispatch and reread to show the observed state, including concurrent changes. These actions cannot alter a plan discussion.

## Recovery after access changes

Retiring a repository or recovering from account denial invalidates its old routes. A delivery hold also follows the immutable GitHub account, repository and PR across registration changes. The new registration cannot read the old drafts or bypass an uncertain send. If the repository or login was renamed, recovery stops before querying an obsolete name. An attempted delivery stays on hold for inspection. A failure against the old name could otherwise disable the newly authorized source.

On the mini, use `./mr-review code-recover OWNER/REPO NUMBER` to inspect and reconcile retired operations. Its output contains private text. Finish an identified partial review on GitHub. If you discarded it there, pass `--discarded OPERATION_UUID` to check the missing review independently. These commands cannot publish. An unknown creation response or final submission remains on hold when ownership or delivery cannot be established.
