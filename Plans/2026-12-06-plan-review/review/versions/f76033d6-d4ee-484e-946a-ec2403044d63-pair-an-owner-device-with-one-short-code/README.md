# Pair an owner device with one short code

- Revision f76033d6-d4ee-484e-946a-ec2403044d63
- Recorded 2026-12-07T17:38:36Z by Codex
- Parents [3cb5400c-09f3-4d6a-99c2-89f1fa232cb4](../3cb5400c-09f3-4d6a-99c2-89f1fa232cb4-review-on-the-laptop-before-building-pr-review/README.md)
- [Captured inputs and reading order](inventory.json)

## Why

The owner wants to pair a laptop once and use every review on the mini. Every installation can act as the owner. A lost laptop can lose access independently.

- README.md closes Q-07, records execution authorization and explains why the earlier restricted pairings end here.
- 05-tailscale.md walks through a single-use code, trusted HTTPS, renewal, revocation and installed checks. The separate private socket protects credentials if a proxy survives a service restart. The setup still needs verification on the installed Macs.
- SYNC.md and 04e-inbox.md distinguish retiring a selection for everyone from revoking one device. 05a-phone.md tests that distinction during an interruption because the phone can hold stale content offline.


## Changed sources

- [04e-inbox.md](../f76033d6-d4ee-484e-946a-ec2403044d63-pair-an-owner-device-with-one-short-code/files/04e-inbox.md.source)
- [05-tailscale.md](../f76033d6-d4ee-484e-946a-ec2403044d63-pair-an-owner-device-with-one-short-code/files/05-tailscale.md.source)
- [05a-phone.md](../f76033d6-d4ee-484e-946a-ec2403044d63-pair-an-owner-device-with-one-short-code/files/05a-phone.md.source)
- [README.md](../f76033d6-d4ee-484e-946a-ec2403044d63-pair-an-owner-device-with-one-short-code/files/README.md.source)
- [SYNC.md](../f76033d6-d4ee-484e-946a-ec2403044d63-pair-an-owner-device-with-one-short-code/files/SYNC.md.source)
