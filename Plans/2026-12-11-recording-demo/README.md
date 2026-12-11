# A recording indicator you can trust

This sample plan accompanies the standing Mr Review demo. Someone turns automatic recording on, then turns it off before the permission request returns. They need to know whether the recorder is running when they put their phone away.

## Review focus

- [The last permission reply](01-recording-indicator.md#the-last-permission-reply) What should the indicator show once the two requests settle?

  > After both requests settle, the indicator and recorder must both be Off.

## Review the example

[Phase 01](01-recording-indicator.md) walks through the two taps and the late reply. The [model](../../Where/Specifications/TrackingReconciliation/README.md) calls the displayed state `published` and the recorder state `ingestorActive`. Open the model folder in the PR to inspect those values on an actual recorded run.

## Review history

[Named revisions and change notes](review/versions/) preserve the example used in each review.

The first revision covered the Off tap. The second specifies the settled result after the old permission reply and adds the broken and expected outcomes to the figure. Compare the two revisions in the reader.
