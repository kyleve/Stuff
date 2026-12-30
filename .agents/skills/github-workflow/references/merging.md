# GitHub workflow: merging

## Merging main and other branches

When bringing `main` or another branch into yours — because CI failed, before
a long review, or to pick up a dependency:

- **Resolve git-reported conflicts** — the `<<<<` / `>>>>` markers. Do not leave
  conflict markers or half-resolved hunks.
- **Check for logical conflicts too.** Changes on both sides can compose cleanly
  in git but still clash in behavior: a renamed symbol your branch still
  references, a relocated test helper, an updated signature your call sites don't
  match, a new invariant your code violates, duplicate registrations. Re-read
  the merged result and run the relevant suites after merging.
- **Identify the revision the failing provider tested before changing branch history.**
  [CircleCI](../../../../.circleci/continue.yml) checks the pinned merge and both ordered parents before a bottom PR checkout.
  Compare the tested merge, configuration revision, toolchain and failing suite with the local run.
  For [stacks](../../../../Tools/README.md#stacked-pull-requests), the first parent can be the preceding merge.
  On promotion, require fresh **PR validation** against the proposed merge. Push again if no new result arrives.
  If the failure is an integration conflict, bring in the current base through the applicable branch or stack workflow.
