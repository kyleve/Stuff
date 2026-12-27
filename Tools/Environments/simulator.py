"""Resolve and boot one simulator per checkout. Print its UDID on stdout."""

import argparse
from contextlib import nullcontext
import os
from pathlib import Path
import signal
import stat
import subprocess
import sys

from . import simctl
from .simulator_registry import (
    Claim,
    Conflict,
    Owner,
    PREFIX,
    Registry,
    claimed_device,
    lock,
    matching,
    reconcile,
)


def _arguments():
    parser = argparse.ArgumentParser(
        prog="./simulator", description=__doc__, allow_abbrev=False
    )
    parser.add_argument(
        "--device",
        metavar="NAME",
        default="iPhone 17",
        help="model or shared device name (default: iPhone 17)",
    )
    parser.add_argument(
        "--os", metavar="VERSION", default="27.2", help="iOS version (default: 27.2)"
    )
    parser.add_argument(
        "--no-boot", action="store_true", help="resolve without booting"
    )
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument(
        "--shared",
        action="store_true",
        help="use an existing available device by name on an isolated worker, without claiming or creating",
    )
    modes.add_argument(
        "--list", action="store_true", help="list claims and unowned devices"
    )
    modes.add_argument(
        "--prune",
        action="store_true",
        help="remove claims and devices only when their checkout is gone",
    )
    modes.add_argument(
        "--delete", action="store_true", help="remove this checkout's claimed device"
    )
    modes.add_argument(
        "--recreate",
        action="store_true",
        help="replace this checkout's device with a fresh one",
    )
    parser.add_argument(
        "--dry-run", action="store_true", help="preview --prune without changes"
    )
    options = parser.parse_args()
    if options.dry_run and not options.prune:
        parser.error("--dry-run only applies to --prune")
    return options


def _shared(owner):
    choices = [
        d
        for d in matching(simctl.devices(), owner.device, owner.runtime)
        if d.available
    ]
    if not choices:
        raise ValueError(f"No available {owner.device!r} on iOS {owner.version}.")
    if len(choices) > 1:
        print(
            f"warning: several {owner.device!r} devices on iOS {owner.version}. Using {choices[0].udid}.",
            file=sys.stderr,
        )
    return choices[0].udid


def _delete(registry, claim, fd):
    registry.require_current(claim.owner, claim)
    simctl.delete(claim, fd)
    # A twin may appear during deletion, even if simctl returned success.
    # Keep the old claim until we can prove the name is free too.
    if reconcile(claim.owner, claim, simctl.devices(), deleting=True):
        raise Conflict(
            f"Simulator {claim.udid} still exists after deletion. Keeping its claim."
        )


def _remove(registry, claim, device, fd, *, pruning=False):
    if device is not None:
        _delete(registry, claim, fd)
    else:
        print(f"==> Forgetting missing {claim.udid}", file=sys.stderr)
    if pruning and not _missing(claim.owner.checkout):
        raise Conflict(f"Checkout {claim.owner.checkout} returned. Keeping the claim.")
    try:
        registry.forget(claim)
    except OSError as error:
        raise OSError(
            f"Simulator {claim.udid} is gone but its claim could not be removed: {error}"
        ) from error


def _new_device(registry, owner, claim, device, fd):
    # Check creation prerequisites before destroying a working simulator.
    type_id = simctl.device_type(owner)
    devices = simctl.devices()
    if reconcile(owner, claim, devices, deleting=True) != device:
        raise Conflict(f"Simulator inventory changed for {owner.name}. Retry.")
    if device is not None:
        _delete(registry, claim, fd)
    registry.require_current(owner, claim)
    # Keep any prior claim until its replacement is durable. Otherwise a
    # failed write could make the next call adopt an unowned namesake.
    udid = simctl.create(owner, type_id, fd)
    if any(d.udid == udid for d in devices) or (claim and udid == claim.udid):
        raise Conflict(
            f"simctl create did not return a new device ({udid}). Inspect {owner.name}."
        )
    try:
        new = Claim(owner, udid)
        if not reconcile(owner, new, simctl.devices(), deleting=False):
            raise Conflict(f"Created device {udid} is missing from simctl.")
        registry.record(new, claim)
    except BaseException:
        # simctl may fail or be interrupted before we can save the new ID.
        # Report what needs inspection and preserve the original failure.
        previous = (
            f" Check the prior claim {claim.udid} before retrying." if claim else ""
        )
        print(
            f"Created {owner.name} ({udid}) but could not confirm its ownership record.{previous}",
            file=sys.stderr,
        )
        raise
    return udid


def _private(registry, owner, options):
    with lock(owner) as fd:
        claim = registry.read(owner.name)
        device = reconcile(
            owner, claim, simctl.devices(), deleting=options.delete or options.recreate
        )
        if options.delete:
            if claim:
                _remove(registry, claim, device, fd)
            return None
        if options.recreate or device is None:
            return _new_device(registry, owner, claim, device, fd)
        if not claim:
            registry.record(Claim(owner, device.udid), None)
        return device.udid


def _missing(checkout):
    # A missing volume, linked checkout or permission error does not establish
    # that the checkout was removed. Require an accessible physical parent.
    try:
        checkout.lstat()
    except FileNotFoundError:
        parent = checkout.parent
        return (
            parent.resolve(strict=True) == parent
            and stat.S_ISDIR(parent.stat().st_mode)
            and os.access(parent, os.R_OK | os.X_OK)
        )
    return False


def _prune(registry, claim, dry_run):
    owner = claim.owner
    # A preview must not even create a lock file. Real removal re-reads both
    # the claim and the inventory while holding this owner's lock.
    with nullcontext() if dry_run else lock(owner) as fd:
        try:
            registry.require_current(owner, claim)
            if not _missing(owner.checkout):
                return
            device = reconcile(owner, claim, simctl.devices(), deleting=True)
            registry.require_current(owner, claim)
            if not _missing(owner.checkout):
                raise Conflict(f"Checkout {owner.checkout} reappeared.")
        except (Conflict, FileNotFoundError, PermissionError) as error:
            print(f"Skipping {owner.name}: {error}", file=sys.stderr)
            return
        if dry_run:
            verb = "delete" if device else "forget"
            print(f"==> Would {verb} {owner.name} ({claim.udid})", file=sys.stderr)
        else:
            _remove(registry, claim, device, fd, pruning=True)


def _claims(registry):
    for name in registry.names():
        try:
            claim = registry.read(name)
        except (ValueError, OSError) as error:
            print(f"Skipping {name}: {error}", file=sys.stderr)
        else:
            if claim:
                yield claim


def _inventory(registry, options):
    claims = list(_claims(registry))
    devices = simctl.devices()
    owned = set()
    if options.list:
        print(f"{'STATE':<10}  {'UDID':<36}  {'DEVICE':<22}  CHECKOUT")
    for claim in claims:
        owner = claim.owner
        try:
            current = claimed_device(claim, devices)
            if current:
                owned.add(claim.udid)
            missing = _missing(owner.checkout)
        except (Conflict, FileNotFoundError, PermissionError) as error:
            print(f"Skipping {owner.name}: {error}", file=sys.stderr)
            continue
        if options.list:
            state = current.state if current else "gone"
            label = f"{owner.device} / iOS {owner.version}"
            note = " (missing)" if missing else ""
            print(f"{state:<10}  {claim.udid:<36}  {label:<22}  {owner.checkout}{note}")
        elif missing:
            _prune(registry, claim, options.dry_run)
    for d in devices:
        if d.name.startswith(PREFIX) and d.udid not in owned:
            if options.list:
                print(f"{d.state:<10}  {d.udid:<36}  {d.name:<22}  unowned")
            else:
                print(f"Unowned: {d.name} ({d.udid}). Left alone.", file=sys.stderr)


def main():
    options = _arguments()
    # The launcher selects its physical directory. A copied tree need not
    # contain Git metadata, and the caller may be in another checkout.
    owner = Owner(Path.cwd(), options.device, options.os)
    if options.shared:
        udid = _shared(owner)
    else:
        registry = Registry(
            Path.home() / "Library/Application Support/Stuff/simulators"
        )
        if options.list or options.prune:
            _inventory(registry, options)
            return
        udid = _private(registry, owner, options)
    if udid:
        if not options.no_boot:
            simctl.boot(udid)
        print(udid)


if __name__ == "__main__":

    def terminate(number, _frame):
        raise SystemExit(128 + number)

    signal.signal(signal.SIGTERM, terminate)
    try:
        main()
    except (ValueError, OSError) as error:
        sys.exit(f"simulator: {error}")
    except subprocess.CalledProcessError as error:
        sys.exit(error.returncode if error.returncode >= 0 else 128 - error.returncode)
    except KeyboardInterrupt:
        sys.exit(130)
