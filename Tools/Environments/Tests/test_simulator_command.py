"""Run the real simulator launcher against an isolated registry and a fake xcrun."""

from contextlib import contextmanager
import fcntl
import hashlib
import json
import os
from pathlib import Path
import select
import shutil
import subprocess
import sys
import tempfile
import unittest

from Tools.repository import repository_root


A = "11111111-1111-4111-8111-111111111111"
B = "22222222-2222-4222-8222-222222222222"
C = "33333333-3333-4333-8333-333333333333"
RUNTIME = "com.apple.CoreSimulator.SimRuntime.iOS-27-2"
MODEL = "iPhone 17"


# Pause after reading an inventory or inside a mutation. The calling test
# decides when that command can finish, without guessing at simctl timings.
XCRUN = r"""#!/usr/bin/env python3
import json,os,sys
from pathlib import Path
root=Path(os.environ["FIXTURE"])
inventory=root/"devices"
runtime=os.environ["RUNTIME"]
failure=os.environ.get("FAIL")
args=sys.argv[1:]
assert args[0]=="simctl"
with (root/"commands").open("a") as stream:
    print(json.dumps(args),file=stream)

def barrier(operation):
    if operation==os.environ.get("PAUSE") and not (root/"paused").exists():
        (root/"paused").touch()
        print("paused",file=sys.stderr,flush=True)
        assert input()=="resume"

if args[1]=="list":
    assert args[-1]=="--json"
    if args[2]=="devices":
        snapshot=inventory.read_text()
        if failure=="post-create" and os.environ["NEW"] in snapshot:
            sys.exit(42)
        barrier("inventory")
        print(snapshot)
    elif args[2]=="devicetypes":
        rows=[{"name":"iPhone 17","identifier":"type-id"}]
        print(json.dumps({"devicetypes":rows if failure!="type" else []}))
    elif args[2]=="runtimes":
        print(json.dumps({"runtimes":[{"identifier":runtime,"isAvailable":failure!="runtime"}]}))
    else:
        sys.exit(70)
elif args[1]=="create":
    assert args[3:]==["type-id",runtime]
    barrier("create")
    udid=os.environ["NEW"]
    if failure=="create":
        print(udid)
        sys.exit(23)
    if failure=="empty":
        sys.exit(0)
    obj=json.loads(inventory.read_text())
    obj["devices"].setdefault(runtime,[]).append({"udid":udid,"name":args[2],"isAvailable":True,"state":"Shutdown"})
    inventory.write_text(json.dumps(obj))
    if failure=="record":
        path=Path(os.environ["REGISTRY"])
        path.parent.mkdir(parents=True,exist_ok=True)
        path.write_text("competing file")
    print(udid)
elif args[1]=="delete":
    if failure=="delete":
        sys.exit(53)
    barrier("delete")
    obj=json.loads(inventory.read_text())
    for rows in obj["devices"].values():
        rows[:]=[row for row in rows if row["udid"]!=args[2]]
    inventory.write_text(json.dumps(obj))
    print("deletion diagnostic")
elif args[1]=="bootstatus":
    assert args[-1]=="-b"
    barrier("boot")
    print("boot diagnostic")
else:
    sys.exit(71)
"""


def row(name, udid, available=True):
    return {"udid": udid, "name": name, "isAvailable": available, "state": "Shutdown"}


def key(checkout):
    return hashlib.sha256(os.fsencode(checkout)).hexdigest()[:8]


def name(checkout):
    return f"Stuff-{checkout.name}-{key(checkout)}-iPhone-17-27.2"


class SimulatorCommandTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="simulator ü ")
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name).resolve()
        self.checkout = self.root / "checkout"
        self.bin = self.root / "bin"
        self.bin.mkdir()
        (self.bin / "xcrun").write_text(XCRUN)
        (self.bin / "xcrun").chmod(0o755)
        (self.bin / "dirname").symlink_to(shutil.which("dirname"))
        (self.bin / "python3").symlink_to(sys.executable)
        (self.bin / "Tools.py").write_text("raise AssertionError('wrong checkout')")
        repo = repository_root(__file__)
        for path in (
            "simulator",
            "Tools/Environments/simulator.py",
            "Tools/Environments/simulator_registry.py",
            "Tools/Environments/simctl.py",
        ):
            (self.checkout / path).parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(repo / path, self.checkout / path)
        self.registry = self.root / "Library/Application Support/Stuff/simulators"
        self.lock = self.root / f"stuff-simulator-{key(self.checkout)}.lock"
        self.inventory = self.root / "devices"
        self.log = self.root / "commands"
        self.command = self.checkout / "simulator"
        self.env = dict(
            os.environ,
            HOME=str(self.root),
            TMPDIR=str(self.root),
            PATH=str(self.bin),
            PYTHONPATH=str(self.bin),
            FIXTURE=str(self.root),
            NEW=C,
            RUNTIME=RUNTIME,
            REGISTRY=str(self.registry),
            FAIL="",
            PAUSE="",
        )
        self.devices()

    def devices(self, *devices, other=None):
        data = {RUNTIME: list(devices)}
        if other:
            data[RUNTIME + "-iPhone19-4"] = [other]
        self.inventory.write_text(json.dumps({"devices": data}))

    def claim(self, checkout, udid=A):
        self.registry.mkdir(parents=True, exist_ok=True)
        path = self.registry / name(checkout)
        path.write_text(
            f"checkout={checkout}\nudid={udid}\ndevice=iPhone 17\nos=27.2\n"
        )
        return path

    def operations(self, verb):
        return [
            args[2:]
            for args in map(json.loads, self.log.read_text().splitlines())
            if args[1] == verb
        ]

    def invoke(self, *args, expected=0, **env):
        result = subprocess.run(
            [self.command, *args],
            env={**self.env, **env},
            cwd=self.root,
            capture_output=True,
            text=True,
            timeout=15,
        )
        self.assertEqual(result.returncode, expected, result.stderr)
        return result

    @contextmanager
    def paused(self, stage, *args):
        with subprocess.Popen(
            [self.command, *args],
            env=dict(self.env, PAUSE=stage),
            cwd=self.root,
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
        ) as process:
            try:
                output = b""
                while b"paused\n" not in output:
                    self.assertTrue(
                        select.select([process.stderr], [], [], 10)[0], output
                    )
                    block = os.read(process.stderr.fileno(), 4096)
                    self.assertTrue(block, output)
                    output += block
                yield process
            finally:
                if process.poll() is None:
                    process.communicate(b"resume\n", timeout=10)

    def assert_locked(self, checkout):
        path = self.root / f"stuff-simulator-{key(checkout)}.lock"
        with path.open("a") as other, self.assertRaises(BlockingIOError):
            fcntl.flock(other, fcntl.LOCK_EX | fcntl.LOCK_NB)

    def test_concurrent_first_resolution_creates_and_records_exactly_one_device(self):
        self.lock.write_text("abandoned contents are irrelevant")
        with self.paused("create", "--no-boot") as first:
            self.assert_locked(self.checkout)
            second = subprocess.Popen(
                [self.command, "--no-boot"],
                env=self.env,
                cwd=self.root,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
            )
        with second:
            out, err = second.communicate(timeout=10)
        self.assertEqual(first.returncode, 0)
        self.assertEqual(second.returncode, 0, err)
        self.assertEqual(out, (C + "\n").encode())
        self.assertEqual(
            self.operations("create"), [[name(self.checkout), "type-id", RUNTIME]]
        )
        self.assertIn("udid=" + C, (self.registry / name(self.checkout)).read_text())
        self.assertTrue(self.lock.is_file())

    def test_interruption_cannot_unlock_a_running_mutation(self):
        with self.paused("create", "--no-boot") as first:
            first.kill()
            first.wait(timeout=5)
            self.assert_locked(self.checkout)
            first.communicate(b"resume\n", timeout=10)
        self.assertFalse((self.registry / name(self.checkout)).exists())
        # After the last descriptor closes a unique unclaimed device is recoverable.
        self.assertEqual(self.invoke("--no-boot").stdout, C + "\n")
        self.assertEqual(len(self.operations("create")), 1)

    def test_boot_is_outside_the_lock(self):
        self.devices(row(name(self.checkout), A))
        with self.paused("boot") as first:
            self.assertEqual(self.invoke("--no-boot").stdout, A + "\n")
        self.assertEqual(first.returncode, 0)
        self.assertEqual(self.operations("bootstatus"), [[A, "-b"]])

    def test_shared_only_looks_up_one_available_device_and_never_touches_a_claim(self):
        self.devices(row(MODEL, C, False), row(MODEL, A), row(MODEL, B))
        for extra in (["--no-boot"], []):
            result = self.invoke("--shared", "--os", "27.2", *extra)
            self.assertEqual(result.stdout, A + "\n")
            self.assertIn("warning", result.stderr)
        self.devices(row(MODEL, A, False))
        self.invoke("--shared", expected=1)
        self.assertFalse(self.registry.exists())
        self.assertFalse(self.lock.exists())
        self.assertEqual(self.operations("create"), [])
        self.assertEqual(self.operations("bootstatus"), [[A, "-b"]])

    def test_interrupted_creation_never_records_an_owner(self):
        for failure, status in (
            ("type", 1),
            ("runtime", 1),
            ("create", 23),
            ("empty", 1),
        ):
            with self.subTest(failure=failure):
                result = self.invoke("--no-boot", FAIL=failure, expected=status)
                self.assertEqual(result.stdout, "")
                self.assertFalse(self.registry.exists())
        result = self.invoke("--no-boot", FAIL="record", expected=1)
        self.assertIn(C, result.stderr)
        self.assertIn("ownership", result.stderr)
        self.assertEqual(self.registry.read_text(), "competing file")

    def test_post_create_inventory_failure_reports_both_devices_for_recovery(self):
        claim = self.claim(self.checkout, A)
        failure = self.invoke("--no-boot", FAIL="post-create", expected=42)
        self.assertIn(A, failure.stderr)
        self.assertIn(C, failure.stderr)
        self.assertEqual(failure.stdout, "")
        self.assertIn(A, claim.read_text())
        self.invoke("--no-boot", expected=1)
        self.assertEqual(len(self.operations("create")), 1)

    def test_malformed_inventory_never_deletes_the_claim(self):
        claim = self.claim(self.checkout)
        for invalid in (
            "{",
            "{}",
            '{"devices":{"runtime":{}}}',
            json.dumps(
                {"devices": {RUNTIME: [{"name": name(self.checkout), "udid": A}]}}
            ),
        ):
            self.inventory.write_text(invalid)
            self.invoke("--delete", expected=1)
            self.assertTrue(claim.exists())
        self.assertFalse(self.operations("delete"))

    def test_delete_and_recreate_require_an_exact_claim(self):
        self.devices(row(name(self.checkout), A))
        for flag in ("--delete", "--recreate"):
            self.invoke(flag, expected=1)
        self.assertFalse(self.operations("delete"))
        claim = self.claim(self.checkout)
        self.invoke("--recreate", FAIL="runtime", expected=1)
        self.assertFalse(self.operations("delete"))
        self.invoke("--delete", FAIL="delete", expected=53)
        self.assertIn(A, claim.read_text())
        self.assertEqual(self.invoke("--recreate", "--no-boot").stdout, C + "\n")
        self.assertIn(C, claim.read_text())
        self.assertEqual(self.invoke("--delete").stdout, "")
        self.assertEqual(self.operations("delete"), [[A], [A], [C]])
        self.assertFalse(claim.exists())

    def test_prune_dry_run_and_delete_use_the_exact_registered_target(self):
        removed = self.root / "removed"
        claim = self.claim(removed)
        self.devices(row(name(removed), A), other=row(name(removed), B))
        preview = self.invoke("--prune", "--dry-run")
        self.assertIn("Would delete", preview.stderr)
        self.assertTrue(claim.exists())
        self.assertFalse(self.operations("delete"))
        self.assertFalse(list(self.root.glob("*.lock")))
        with self.paused("delete", "--prune") as prune:
            self.assert_locked(removed)
        self.assertEqual(prune.returncode, 0)
        self.assertFalse(claim.exists())
        self.assertEqual(self.operations("delete"), [[A]])
        self.assertIn(B, self.inventory.read_text())

    def test_paused_prune_must_reread_the_claim_under_its_owners_lock(self):
        removed = self.root / "removed"
        claim = self.claim(removed)
        self.devices(row(name(removed), A))
        with self.paused("inventory", "--prune") as prune:
            self.claim(removed, B)
            self.devices(row(name(removed), B))
        self.assertEqual(prune.returncode, 0)
        self.assertIn(B, claim.read_text())
        self.assertFalse(self.operations("delete"))

    def test_twin_arriving_during_delete_cannot_be_adopted_on_retry(self):
        claim = self.claim(self.checkout)
        self.devices(row(name(self.checkout), A))
        with self.paused("delete", "--delete") as deletion:
            self.devices(row(name(self.checkout), A), row(name(self.checkout), B))
        self.assertNotEqual(deletion.returncode, 0)
        self.assertIn(A, claim.read_text())
        self.invoke("--no-boot", expected=1)
        self.invoke("--delete", expected=1)
        self.assertEqual(self.operations("delete"), [[A]])

    def test_listing_reports_an_owned_device_even_if_cleanup_is_blocked(self):
        removed = self.root / "removed"
        claim = self.claim(removed)
        self.devices(row(name(removed), A), row(name(removed), B, False))
        listing = self.invoke("--list").stdout.splitlines()
        self.assertTrue(any(A in s and str(removed) in s for s in listing))
        self.assertTrue(any(B in s and "unowned" in s for s in listing))
        self.invoke("--prune")
        self.assertTrue(claim.exists())
        self.assertFalse(self.operations("delete"))
