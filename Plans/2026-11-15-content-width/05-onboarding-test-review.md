# 05 — Onboarding test review

- Status: complete
- Depends on: [04 — Accessibility coverage](04-accessibility-coverage.md)
- Shared context: [Requirements, exclusions and delivery](README.md)
- Issue: [STU-331](https://linear.app/kve/issue/STU-331/center-main-screen-content-with-inherited-width-policies)

## Summary

The onboarding scroll test depended on the internal UIKit hierarchy of a SwiftUI pager.

1. **Keep the introduction scrollable above the fixed footer.**
2. **Remove the test that relied on UIKit’s internal view hierarchy.** Images alone cannot prove the last line is reachable in landscape.

## What the landscape test measured

In landscape at the largest accessibility text size (AX5), the last line
of an onboarding page could sit behind the page indicator or fixed footer.
[Step 02](02-screen-roots.md) let each intro page scroll vertically. A
hosted regression test reproduced the problem. With the viewport set to
1,194 × 834 points, it scrolled to the bottom and checked that the first page's
description ended above both controls. It also checked that the Continue
button stayed in place.

## Review decision

The check depended on finding particular UIKit scroll views and a page
control inside SwiftUI's pager. A change to that hierarchy could break
the test even if a reader could still reach the text. Following the
[review comment](https://github.com/kyleve/Stuff/pull/506#discussion_r4587492517),
the user asked us to remove it on November 16, 2026
([Q-12](README.md#questions-and-decisions)).

Commit `8404606dae1d18c4adf2fb2e1721a4d66a30fea6` deleted the 77-line
[OnboardingViewTests](https://github.com/kyleve/Stuff/blob/805dce3af8bed6ab03c6d5618c59368173d8f242/Where/WhereUI/Tests/OnboardingViewTests.swift)
file. The scrolling fix stayed. So did the AX5
images and accessibility annotations on both phone and iPad. Those
images show how the page renders at capture time. **They cannot establish
that scrolling to the end in landscape reveals the last line.**

## Verification and publication

Review against `805dce3af` confirmed that the test deletion was the only
code change. No source or project registration still named the suite.
Production views, image definitions, shared helpers and references stayed
unchanged. The team reviewed the deletion directly without a separate
agent review.

The following command regenerated the project and rebuilt the remaining
unit and image bundles. Both Flyover catalog tests and all 11 onboarding
captures passed. The 11 reference hashes stayed the same. The earlier
full unit count belongs to [step 03](03-main-integration.md).

```sh
./test --only WhereUITests/WhereFlyoverCatalogTests \
  --only WhereUISnapshotTests/OnboardingViewSnapshotTests \
  --record never --review --timings
```

Swift formatting, symbol lint, architecture and default host checks passed.
The team corrected the PR description, onboarding caption and STU-331,
then [replied on the thread](https://github.com/kyleve/Stuff/pull/506#discussion_r4587588902).
The feedback check at `2026-11-16T15:19:40+00:00` found no new human
comments on `8404606da`. [PR #506](https://github.com/kyleve/Stuff/pull/506)
merged with the same source and tests.

## Resume point

The review request is complete. Later, the
[onboarding redesign](https://github.com/kyleve/Stuff/pull/418) changed
the pages. At `e7f6b738b`,
[OnboardingIntroPage](../../Where/WhereUI/Sources/Onboarding/OnboardingIntroPage.swift)
still scrolls each page.
[OnboardingIntroPages](../../Where/WhereUI/Sources/Onboarding/OnboardingIntroPages.swift)
reserves space for the indicator and places the footer in a bottom
safe-area inset. The [footer](../../Where/WhereUI/Sources/Onboarding/OnboardingFooter.swift)
centers its actions independently.

The [intro page suite](../../Where/WhereUI/SnapshotTests/OnboardingIntroPageSnapshotTests.swift)
now also captures each illustration's full scrolling content at iPhone AX5.
That lets a reviewer see content outside the initial viewport. The original
landscape interaction assertion remains absent. The 11 captures above
describe the suite at merge.
