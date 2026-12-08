# How Home decides what needs attention

Home reads registered plan discussions, worker records, private drafts and the enabled GitHub repositories. A single review can have several reasons to appear. Opening a row does not claim a request, post a comment, resolve a decision, mark a file read or approve a plan.

## Following a handoff

Saving a question for a batch leaves an action for the owner. Copying the batch records exactly which request assignments were included. A copied request stays with the owner until there is evidence of work. Forwarding a different request or reassigning the same one creates a separate handoff.

A queued or active Ask now request belongs to the agent. A failure needs the owner. Once the last answer arrives in an open plan thread, the owner can decide whether to resolve it. A completed private code answer can notify the owner without adding an outstanding decision. A guidance proposal opens its own note, even when the originating thread has closed.

The local changes shortcut compares the current plan inputs and discussion files with the checkout commit. It can miss deletions, changes confined to named history and commits that still need pushing. Always use the publication and sign-off checks before reporting completion.

## Refreshing GitHub

An enabled repository contributes all open PRs, including drafts. A new PR can appear before its first patch download. An unknown count means the service still needs the inventory. Only verified stack membership controls grouping. Closing a PR removes it from Ready once discovery confirms the closure. Outstanding decisions and saved work can still appear separately.

As Home refreshes, the service checks discussions one PR at a time, sharing the work across windows. It usually rechecks open discussions after three minutes, stack membership after fifteen and closed discussions with outstanding work after thirty. A failed check can retry after a minute. A temporary outage leaves previously verified items marked stale. A confirmed loss of access hides the affected details. Refreshing Home never sends feedback to GitHub.

## Saving a reminder

The service stores an absolute due time privately. A reminder applies to one version of one reason. An edited reply can return the thread to the active list immediately. If the reason clears, its reminder disappears. Expiry returns the item only while the reason still applies. Snoozed decisions remain open for sign-off.

Clients send the displayed version, the last choice ID and a fresh operation ID for every change, including cancellation. Retry an uncertain save with that same operation ID. A conflicting save needs a refresh before another choice. The service checks the underlying GitHub target again before accepting a reminder on a discussion.

The paired `/api/pulls` endpoint accepts `PullQuery.inbox`. Read all pages from one revision. Restart at the first page if a cursor becomes stale. Ordinary pushes can change the remaining work without producing an alert.

## Device alerts

A GitHub reply can outlive the discussion cache. A stale row retains its opaque alert ID so the app can keep an existing reminder and ask the mini to check the reply on tap. Wait for fresh data before scheduling a new alert. Open a destination only after `PullQuery.verifyAlert` confirms the same item and version.

Each installation asks permission separately. The app establishes a quiet baseline, schedules at most 60 upcoming alerts and checks their opaque destinations again on tap. Ordinary pushes stay quiet. The alert text contains no review details. The mini sends no remote notifications. A closed app learns about new activity on its next successful refresh. A device that has yet to learn of a cancellation can still show an old reminder.

Removing access clears local Home results, including diagnostics. The device keeps the owner's unsent plan text for manual recovery until discarded or reset. It cannot send that text to a replacement checkout automatically.
