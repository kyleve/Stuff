# 02 — Move originals safely to the Mac

- **Status** outline
- **Depends on** [01 — Local capture](01-capture.md)
- **Shared context** [Daylight](README.md) · [Archive decisions](README.md#archive-and-access)

## Summary

At roughly 9 GB of ProRAW per full-resolution day, a dedicated phone needs a reliable way to free space without losing its only copy.

1. **Open the actual DNGs on the Mac.** The private archive also keeps the camera-rendered stills, timing and gaps, plus the phone’s movie.
2. **Keep shooting offline while space permits.** At 48 MP, a week can take [about 64 GB for DNGs alone](README.md#camera-and-movie). Retain unconfirmed files, warn before new captures must stop and retry transfer after reconnection.
3. **Clear verified originals promptly.** Camera keeps recent small previews. The Mac may now hold the only original. Its backup needs separate attention.

## One private service

Pair Camera once with a small Mac service over the tailnet. Camera initiates connections. Use a private HTTPS endpoint for its HTTP API and a separate, revocable Camera credential. Scope it to upload, receipt lookup and its own health and live control channel. It cannot approve or publish. Keep pairing administration on the Mac. Run independently of Mr Review, including app identity, data directory, socket and Serve route.

Use a proposed Swift helper under `Apple/Apps/Daylight/`. Keep the shared wire values small, versioned and separate from the camera implementation. The eventual Viewer initiates its own connections to this same service. Reject an unknown peer, incompatible version, wrong role or replaced archive. A failure to pair must leave local capture usable.

Propose date and event folders the owner can open directly. Archive the unmodified DNG, a rendered companion, a manifest of scheduled and actual times and gaps, and a movie when available. Keep committed files immutable. Edit a working copy or use sidecars so an editor cannot invalidate an in-flight receipt. A late movie can finish independently. Put partial transfers outside the visible archive. Surface incomplete events and any missing files. Do not make an absent file look like a new capture request.

## What a receipt means

Suppose the Mac receives frame 24 and restarts before the reply reaches Camera. Camera must be able to ask about that same file and safely finish, even if frame 25 is now uploading.

- Look up a resource by archive, camera installation, event, slot or event-wide output, kind and revision. Bind that key to one expected byte count and digest. Reject a retry with different content for that key. A corrected movie gets a new revision. Stream in bounded chunks and reuse verified work.
- The Mac verifies the stored bytes and commits them under an identity it can recover after restart. Only then can it acknowledge that item. Recheck a previous commit before reissuing its receipt. An offline volume, partial file, mismatch or uncertain outcome earns no receipt.
- Camera checks that the key, length and digest in the receipt all match its saved record. Persist that receipt before releasing exactly those bytes as soon as readers finish. Once the companion is safe locally, movie assembly can use it and release its hold on the verified DNG. Keep movie inputs until they are no longer needed for recovery. Transfer and release the movie independently. Bound the small preview cache. A failed cleanup retries locally without a second archive entry. On recovery after device restore or re-pairing, confirm old receipts against the matching archive before authorizing cleanup.

[The bounded handoff check](ArchiveHandoff/README.md) found losses for both early and mismatched receipts. The permanent Mac archive is the owner’s responsibility after handoff. A single archive is vulnerable to later disk failure or manual deletion. Never propagate Mac deletions back through an outstanding transfer as proof of success.

## Evidence for refinement

After [01’s mounted trial](01-capture.md#the-mounted-trial), use its actual file sizes, write rate and rendering needs to choose transfer units, cache limits and outage capacity. Before marking 02 ready, resolve [Q-17](README.md#q-17). Inspect the installed Tailscale client, existing routes, signing and target volume. Specify a private route, pairing steps and a recoverable commit procedure for that filesystem. Identify where the real handoff could violate the model’s assumptions.

**After implementation**, use disposable media for a paired trial and check the following.

- Restart after temporary verification, swap replies for A and B, lose a reply after commit and restart Camera between receipt and deletion. Hold a movie reader open during cleanup.
- Send conflicting bytes for one key and an old receipt after a new revision. Neither can authorize deletion of the new bytes. Fill the destination and disconnect during an upload. Compare every recovered byte with its source, open DNGs in an editor and verify a single committed resource per key.
- Exercise restart at login, an unauthorized peer and off-tailnet access. Verify that any existing Mr Review service still works.

## Requirements and limits

[US-02 and US-03](README.md#user-stories) · [R-04, R-05 and R-06](README.md#requirements) · [Scope limits](README.md#scope-limits). This private archive requires neither social consent nor a public URL. No Photos library, cloud relay or automatic Mac purge.

## Decisions and revisions

The owner chose Mac archiving and prompt on-phone cleanup on 2026-12-26 ([Q-05 and Q-10](README.md#archive-and-access)). The receipt design follows the two observed model failures. Its real storage guarantees remain to be tested.

## Resume point

No implementation. Refine after 01 with [Q-17](README.md#q-17) and rerun the [handoff check](ArchiveHandoff/README.md#repeat-the-check) against the chosen protocol.
