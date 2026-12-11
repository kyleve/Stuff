# A recording indicator you can trust

Someone turns automatic recording on and quickly turns it off. They need to know whether the recorder is running when they put their phone away. This demo uses synthetic recording events. The gallery shows the paused recorder in a read-only snapshot.

## Review focus

- [What can finish after Off?](01-recording-indicator.md#what-can-finish-after-off) What should the indicator show once the two requests settle?

  > After both requests settle, the indicator and recorder must both be Off.

## Review the example

[Phase 01](01-recording-indicator.md) follows the same two taps through two recorded executions. The older design can publish On after the recorder stops. The corrected design can discard a permission grant that arrives after Off. The model calls the displayed state `published` and the recorder state `ingestorActive`. In the PR file list, open the TrackingReconciliation folder and choose **Watch a recorded run** to inspect both states.

## Review history

Open the plan’s revision selector to read the change note for each named revision and compare any two versions.

The first revision covered the Off tap. The second specified the settled result after a late permission reply. The third follows each recording to show which part of the On request finished late. Compare the first and latest revisions in the reader.
