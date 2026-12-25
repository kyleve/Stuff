# Mr Review

[API](API/README.md) defines the values shared by the reader and service. [Portable](Portable/README.md) reads plans and checks named revisions without the service. Run `mise exec -- ruby Apple/Apps/MrReview/Tools/host_tests.rb` for both Swift packages. Run `mise exec -- python3 -m Tools.CI.ci_review_history --staged` to check a proposed change to the [plan archive](../../../Plans/2026-12-06-plan-review/README.md).

This branch contains the shared packages. Links to the service and reader in the plan refer to [the service PR](https://github.com/kyleve/Stuff/pull/742) and [the reader PR](https://github.com/kyleve/Stuff/pull/714).
