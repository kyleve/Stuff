import json
import plistlib
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import sparkle_tools as tools


class SparkleToolsTests(unittest.TestCase):
    def test_requires_the_locked_artifact_and_all_signing_tools(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        directory = temp.name
        with patch.object(tools, "tuist_directory", return_value=Path(directory)):
            root = Path(directory)
            pin = {"identity": "sparkle", "state": {"version": "1.2.3"}}
            (root / "Package.resolved").write_text(json.dumps({"pins": [pin]}))
            with self.assertRaisesRegex(ValueError, "ide --install"):
                tools.ensure_tools()
            sdk = root / ".build/artifacts/sparkle/Sparkle"
            info = (
                sdk
                / "Sparkle.xcframework/macos-arm64/Sparkle.framework/Resources/Info.plist"
            )
            info.parent.mkdir(parents=True)
            (sdk / "LICENSE").touch()
            (sdk / "bin").mkdir()
            for name in ("generate_keys", "generate_appcast", "sign_update"):
                (sdk / "bin" / name).touch(mode=0o700)
            info.write_bytes(plistlib.dumps({"CFBundleShortVersionString": "1.2.2"}))
            with self.assertRaisesRegex(ValueError, "1.2.3"):
                tools.ensure_tools()
            info.write_bytes(plistlib.dumps({"CFBundleShortVersionString": "1.2.3"}))
            self.assertEqual(tools.ensure_tools(), sdk)
            (sdk / "bin/sign_update").unlink()
            with self.assertRaisesRegex(ValueError, "ide --install"):
                tools.ensure_tools()
