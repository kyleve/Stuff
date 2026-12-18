# Reproduce file-switch hangs on Mac

The probe uses the visible file tree to locate each destination, including any folder rows before it. A collapsed or missing destination fails the run.

From a logged-in Apple silicon Mac, generate the workspace with `./ide --no-open`, then start the probe.

```sh
python3 -m Apple.Apps.MrReview.Tools.NavigationProbe.run
```

This opens a temporary Catalyst window with a synthetic 750-file PR and 300 changed lines per file. It uses the real diff, pinned navigator, progress bar and Review menu. It requires the native list and selects a row. If selection alone does not trigger navigation, the probe reports that and invokes the same jump as the row button. It does not synthesize a mouse click. The probe has its own bundle identity, in-memory library and disabled pairing. The installed reader and service remain untouched.

The output reports wall time, total process CPU time and the longest delay between main-thread callbacks during opening, four file jumps and the second following each arrival. A missed file, a two-second gap, or a process that never finishes fails the run. A healthy callback can run while a slow request is pending. Keeping these checks separate distinguishes an unresponsive window from a slow destination.

The default builds optimized Debug frameworks in a temporary directory. Use `--products PATH/TO/Debug-maccatalyst` to reuse frameworks you have just built for that revision. Use `--files` and `--lines` to try other PR sizes. Compare the same sizes and compiler settings on the same Mac. Timing depends on system load. This local check does not measure network latency, access a real PR, or reproduce every laptop configuration.

Use `--routes` for a separate navigation check. Its default fixture has 48 lines per file. It scrolls the native diff from the first file through six neighboring files and back, verifies a source line appears in every file, then checks exact-line links near the beginning and end of the PR and returns to the first link using Back. It checks each linked line again after one second to detect drift as neighboring patches load. Finally it jumps into an unloaded neighborhood and scrolls forward and back through another six files. It drives the mounted scroll view directly and does not simulate trackpad input.
