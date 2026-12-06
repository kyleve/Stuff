# MrReviewAPI

The app, command and Mac service compile the same value types. The root package includes the sources for Apple clients. The standalone package also builds on Linux so document validation stays independent of the app.

Stamp one `ReviewBuild.id` for each coordinated set of artifacts. Change it when producing the next set, including local builds that change the contract. Never derive it from the plan checkout at runtime.

`ReviewDestination` parses navigation only. Check the paired service, current grants, exact review and page before opening content. Report drift for a live digest. Reject unsupported options until their feature exists. `ReviewPairing` contains a secret and belongs in protected local storage.

Run `swift test --package-path MrReview/API` for route checks.
