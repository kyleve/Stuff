# 05b · Can we shrink Flyover without changing the screenshots?

- Status: ready
- Depends on: [05 · Per-app capture](05-flyover-and-pages.md#outcome)
- Shared context: [Overview](README.md)

## Summary

CI transfers a roughly 425 MB ZIP for one Where capture, while visitors fetch individual images whose transparent edges and raw PNG links need to survive any compression.

1. **Compare two lossless options on one recording.** Measure optimized PNGs, then try lossless WebP for the thumbnails. Keep full screenshots available as PNG.
2. **Recommend whether either option is worth shipping.** Count the extra Mac time and new dependencies alongside bytes saved. The trial changes no production format.

## Which savings can we actually use?

![One Where export. The ZIP shrank from 425 MB to 351 MB with Xcode PNG compression and to 314 MB with WebP thumbnails as well. The 198 MB all-WebP estimate loses the raw PNG link.](illustrations/flyover-images.svg)

[December 26 estimates](experiments.md#would-jpeg-shrink-flyover) use 452 screenshots and 1,800 thumbnails. JPEG discarded transparency in 256 images. Converting every file to WebP would replace the [PNG opened by the inspector](../../Web/Flyover/src/scripts/inspector.ts).

Xcode saved **74 MB**. Compression and comparison took 55.6 seconds locally. WebP thumbnails saved another **37 MB**. We lack a comparable timing for that option. The 314 MB ZIP measures potential savings. Today’s reader rejects it.

## Experiment design

[Q-40](README.md#questions-and-resolutions) asks which option, if any, merits a production proposal. Use one clean Where capture, both phone profiles, one machine and two candidates. Limit the trial to a single pass per option and one corrective rerun. No hosted run, new checkout dependency or publishing.

1. **Freeze the inputs.** Follow the [local worker rehearsal](05-flyover-and-pages.md#acceptance-and-verification) once in a clean temporary checkout, including `./ide --no-open`. Record the source, ZIP digest, tool versions and image inventory. Unpack with [the current reader](../../Tools/Flyover/flyover_bundle.py). Time an unchanged repack and render as the baseline. Use fresh copies for each candidate.
2. **Recompress PNGs before packing.** Try the [Xcode settings](experiments.md#would-jpeg-shrink-flyover). Keep the original if the candidate grows or changes dimensions, sRGB metadata or decoded RGBA. For both PNG runs, place a new `capture.json` beside each `capture.zip` with its tag, title, byte count and `sha256:` digest. Run the [offline renderer](../../Web/Flyover/README.md#build-one-published-viewer-offline) with locked web dependencies and a fresh output.
3. **Change only the thumbnails.** From the same originals, substitute lossless WebP for primary and smaller thumbnails alongside step 2’s full PNGs. Match the original inventory and `ZIP_DEFLATED` compression in a separate trial ZIP. In a copy of the PNG site, [keep each file stem and replace its digest](../../Tools/Flyover/flyover_render.py) with the hash of the new bytes. Update the [thumbnail paths](../../Tools/Flyover/flyover_images.py) in each `manifest.json` for the trial ZIP and the served site separately. Use [the same WebP settings](experiments.md#would-jpeg-shrink-flyover) as the first estimate.

The [production reader](../../Tools/Flyover/flyover_manifest.py) must still reject WebP. Identify the encoder and validation support a real archive would require. A disposable Node prototype can estimate savings. Encoding only on Pages saves no ZIP bytes.

## Acceptance and verification

- Compare ZIP and served image bytes separately. Time full PNGs separately so both candidates include their cost. Report setup, encoding, verification, packing and rendering times. Label prototype estimates and missing stages. Keep the [Mac recorder](../../Tools/Flyover/flyover_ci.py) independent of Node and the viewer.
- Compare every path and dimension to the declared inventory. Match visible sRGB samples and all alpha values to the originals. Report RGB changes behind fully transparent pixels separately. [The exporter](../../Apple/Shared/Flyover/Sources/FlyoverWebThumbnail.swift) caps thumbnails at 1,024 pixels. Outside the measured set, pair a synthetic 16,384-pixel-tall screenshot with a normal thumbnail. Only the thumbnail should reach the WebP encoder.
- Serve each tree at `/Stuff/flyover/where/` on loopback. Check both themes in Chromium and WebKit. Compare the same widget edges and fine text at the same scale. Follow a thumbnail through a deep link to **Open raw PNG**. Break a thumbnail and require detection. Recheck the original digest.
- Report savings versus the unchanged baseline and versus PNG alone. Reject a candidate that breaks image fidelity, raw access or capture isolation. Recommend keeping the original PNGs, recompressing PNGs or adding WebP thumbnails. Evidence against both changes completes the trial. If a comparison cannot be made, record the missing proof and leave the trial incomplete.

## Decisions and revisions

December 26. The owner chose a short lossless comparison after [Q-39](README.md#questions-and-resolutions). [05](05-flyover-and-pages.md#outcome) ships PNG. [US-02–04, R-06–07, R-10, R-12](README.md#requirements) and [X-01–03](README.md#not-required-and-explicitly-avoided) apply. No change to recording, archive validation, local export or the deployment queue.

## Refinement trigger and resume point

[Review complete](README.md#reviewing-the-image-trial). Await the owner’s execution request. Record measurements and limitations in [the experiments](experiments.md#would-jpeg-shrink-flyover). Remove temporary captures, scripts, viewers and tooling after success or interruption. Leave any format change for a separate decision. [05.1](05.1-installer-and-editor.md) can proceed independently.
