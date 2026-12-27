"""Exercise simulator ownership using claims and a single captured inventory."""

import os
from pathlib import Path
import stat
import tempfile
import unittest
from unittest.mock import patch

from Tools.Environments.simulator_registry import (
    Claim,
    Conflict,
    Device,
    Owner,
    Registry,
    claimed_device,
    reconcile,
)


OWNER = Owner(Path("/tmp/Work space"), "iPhone 17", "27.2")
A = Claim(OWNER, "11111111-1111-4111-8111-111111111111")
B = "22222222-2222-4222-8222-222222222222"


def device(udid, *, name=OWNER.name, runtime=OWNER.runtime, available=True):
    return Device(udid, name, runtime, available, "Shutdown")


class OwnershipTests(unittest.TestCase):
    def test_rejects_registry_metadata_or_runtime_drift(self):
        for row in (
            device(A.udid, runtime=OWNER.runtime + "-iPhone19-4"),
            device(A.udid, name="Other"),
        ):
            for deleting in (True, False):
                with self.assertRaises(Conflict):
                    reconcile(OWNER, A, [row], deleting=deleting)
        for wrong in (
            Owner(Path("/tmp/Other"), OWNER.device, OWNER.version),
            Owner(OWNER.checkout, "iPhone 17 Pro", OWNER.version),
            Owner(OWNER.checkout, OWNER.device, "27.2-iPhone19-4"),
        ):
            with self.assertRaises(Conflict):
                reconcile(wrong, A, [device(A.udid)], deleting=True)

    def test_near_match_name_never_counts_as_owned_or_claimable(self):
        devices = [device(B, name=OWNER.name + "-copy")]
        for claim in (A, None):
            for deleting in (True, False):
                self.assertIsNone(reconcile(OWNER, claim, devices, deleting=deleting))

    def test_no_destructive_operation_can_expose_a_twin_for_adoption(self):
        owned = device(A.udid)
        for available in (True, False):
            twin = device(B, available=available)
            for devices in ([twin], [twin, owned]):
                with self.subTest(devices=devices), self.assertRaises(Conflict):
                    reconcile(OWNER, A, devices, deleting=True)
            with self.assertRaises(Conflict):
                reconcile(OWNER, A, [twin], deleting=False)
            with self.assertRaises(Conflict):
                reconcile(OWNER, None, [twin, owned], deleting=False)
            self.assertEqual(reconcile(OWNER, A, [twin, owned], deleting=False), owned)
        other = device(B, runtime=OWNER.runtime + "-iPhone19-4")
        self.assertEqual(reconcile(OWNER, A, [other, owned], deleting=True), owned)

    def test_unavailable_and_unclaimed_have_distinct_permissions(self):
        unavailable = device(A.udid, available=False)
        self.assertEqual(claimed_device(A, [unavailable]), unavailable)
        self.assertEqual(reconcile(OWNER, A, [unavailable], deleting=True), unavailable)
        for claim in (None, A):
            with self.assertRaises(Conflict):
                reconcile(OWNER, claim, [unavailable], deleting=False)
        unclaimed = device(B)
        with self.assertRaises(Conflict):
            reconcile(OWNER, None, [unclaimed], deleting=True)
        self.assertEqual(reconcile(OWNER, None, [unclaimed], deleting=False), unclaimed)


class RegistryTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.directory = Path(temp.name) / "simulators"
        self.registry = Registry(self.directory)
        self.registry.record(A, None)
        self.path = self.directory / OWNER.name

    def test_record_is_private_atomic_and_preserves_existing_wire_format(self):
        self.assertEqual(
            self.path.read_text(),
            f"checkout=/tmp/Work space\nudid={A.udid}\ndevice=iPhone 17\nos=27.2\n",
        )
        self.assertEqual(stat.S_IMODE(self.path.stat().st_mode), 0o600)
        self.assertEqual(stat.S_IMODE(self.directory.stat().st_mode), 0o700)
        with (
            patch.object(os, "replace", side_effect=OSError("disk full")),
            self.assertRaisesRegex(OSError, "disk full"),
        ):
            self.registry.record(Claim(OWNER, B), A)
        self.assertEqual(list(self.directory.iterdir()), [self.path])
        self.assertEqual(self.registry.read(OWNER.name), A)

    def test_malformed_or_linked_claims_never_authorize_removal(self):
        original = self.path.read_text()
        for data in (
            original.split("os=")[0],
            original + "os=27.2\n",
            original.replace(A.udid, "all"),
            original.replace("Work space", "Other"),
        ):
            self.path.write_text(data)
            with self.assertRaises(ValueError):
                self.registry.read(OWNER.name)
        self.path.write_text(original)
        other = self.directory / "other"
        self.path.rename(other)
        self.path.symlink_to(other)
        with self.assertRaises(OSError):
            self.registry.read(OWNER.name)
        self.assertEqual(other.read_text(), original)

    def test_forget_surfaces_removal_failures_and_preserves_a_changed_claim(self):
        with (
            patch.object(Path, "unlink", side_effect=PermissionError("denied")),
            self.assertRaises(PermissionError),
        ):
            self.registry.forget(A)
        self.registry.record(Claim(OWNER, B), A)
        with self.assertRaises(Conflict):
            self.registry.forget(A)
        self.assertEqual(self.registry.read(OWNER.name), Claim(OWNER, B))
