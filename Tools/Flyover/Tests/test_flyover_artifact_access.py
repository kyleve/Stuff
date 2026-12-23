import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

from Tools.Flyover.Tests.Support.flyover_test_support import create_flyover_artifact
from Tools.Flyover.Sources.flyover_manifest import validate_artifact
from Tools.Flyover.Sources import flyover_artifact_access
from Tools.repository import repository_root


class FlyoverArtifactAccessTests(unittest.TestCase):
    fixture = staticmethod(create_flyover_artifact)

    def test_replacement_fifo_is_rejected_without_waiting_for_a_writer(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = self.fixture(Path(temporary))
            artifact = validate_artifact(root)
            relative = "images/screen-0001/variant-0001/phone-light.png"
            image = root / relative
            with flyover_artifact_access.open_artifact_root(artifact) as descriptor:
                image.unlink()
                os.mkfifo(image)
                # Isolate a blocking regression so the suite can terminate it.
                result = subprocess.run(
                    [
                        sys.executable,
                        "-c",
                        """
import sys
from Tools.Flyover.Sources.flyover_artifact_access import open_file_beneath
try:
    with open_file_beneath(int(sys.argv[1]), sys.argv[2]):
        raise AssertionError("preview accepted a FIFO")
except OSError:
    pass
""",
                        str(descriptor),
                        relative,
                    ],
                    cwd=repository_root(__file__),
                    pass_fds=(descriptor,),
                    capture_output=True,
                    text=True,
                    timeout=5,
                )
                self.assertEqual(result.returncode, 0, result.stderr)

    def test_opening_an_allowlisted_file_does_not_follow_a_replacement_symlink(self):
        with tempfile.TemporaryDirectory() as temporary:
            temporary_root = Path(temporary)
            root = self.fixture(temporary_root / "atlas")
            artifact = validate_artifact(root)
            image = root / "images/screen-0001/variant-0001/phone-light.png"
            outside = temporary_root / "outside"
            outside.write_bytes(b"SECRET")

            with flyover_artifact_access.open_artifact_root(artifact) as descriptor:
                image.unlink()
                image.symlink_to(outside)
                with self.assertRaises(OSError):
                    flyover_artifact_access.open_file_beneath(
                        descriptor,
                        "images/screen-0001/variant-0001/phone-light.png",
                    )

    def test_server_root_descriptor_stays_on_the_validated_directory(self):
        with tempfile.TemporaryDirectory() as temporary:
            temporary_root = Path(temporary)
            root = self.fixture(temporary_root / "atlas")
            artifact = validate_artifact(root)
            moved = temporary_root / "validated-atlas"

            with flyover_artifact_access.open_artifact_root(artifact) as descriptor:
                root.rename(moved)
                root.mkdir()
                (root / "manifest.json").write_bytes(b"SECRET")
                with flyover_artifact_access.open_file_beneath(
                    descriptor,
                    "manifest.json",
                ) as manifest_file:
                    self.assertIn(b'"schemaVersion": 1', manifest_file.read())
