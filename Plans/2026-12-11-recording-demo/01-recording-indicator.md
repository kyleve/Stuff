# 01 — Show the final recording state

- **Status** draft
- **Context** [Recording indicator demo](README.md)

## What can finish after Off?

After both requests settle, the indicator and recorder must both be Off.

Start with the recorder Off. Tap On, then Off. The model records two ways the first tap can still have work in flight after the second. In the broken run, the recorder starts and stops, then the old start publishes On. In the corrected run, the first tap is still waiting for permission when Off takes effect. When the grant arrives, discard it before it can start the recorder.

## Review focus

- [Two runs after the same taps](illustrations/permission-reply.svg) Which step in each run determines whether the indicator agrees with the recorder?

## Two runs after the same taps

![Both runs begin with On then Off. In the broken run the old start publishes On after the recorder stops. In the corrected run the old permission grant is discarded. Both recorders end Off, but only the corrected indicator reads Off.](illustrations/permission-reply.svg)

The figure summarizes the recorded executions. In the broken run, compare the last two states. In the corrected run, look for command 1 in `rejectedCommands` when permission returns.

## Try this in review

Open **Watch a recorded run** in the model folder. Step through the broken case, then the successful witness. Compare `published` and `ingestorActive` in each final state. Leave a plan comment on the requirement above or a figure comment on the differing indicator.
