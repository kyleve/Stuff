"""Drive the real Where command with private catalogs, a resizer and a Tuist dump."""

from copy import deepcopy
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

from Apple.Apps.Where.Tools.Tests.where_project import project
from Tools.repository import repository_root
from Tools.Testing.png_fixture import png_fixture


class IconCommandTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="icons ü ")
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name).resolve()
        self.repo = self.root / "checkout"
        self.bin = self.root / "bin"
        self.bin.mkdir()
        (self.bin / "python3").symlink_to(sys.executable)
        (self.bin / "dirname").symlink_to(shutil.which("dirname"))
        (self.bin / "Apple.py").write_text("raise AssertionError('wrong checkout')")
        self.env = dict(
            os.environ,
            PATH=str(self.bin),
            HOME=str(self.root),
            TMPDIR=str(self.root),
            PYTHONPATH=str(self.bin),
        )
        original = repository_root(__file__)
        for path in (
            "icons",
            "Apple/Apps/Where/Tools/icons.py",
            "Apple/Apps/Where/Tools/audiences.py",
            "Tools/repository.py",
            "Tools/file_transaction.py",
            "Tools/identifiers.py",
            "Tools/json_objects.py",
            "Tools/Icons/catalog.py",
            "Tools/png.py",
            "Tools/process_group.py",
        ):
            (self.repo / path).parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(original / path, self.repo / path)
        (self.repo / ".git").touch()
        where = self.repo / "Apple/Apps/Where"
        self.app = where / "App/Resources/AppIcon.xcassets"
        self.preview = where / "WhereUI/Sources/Resources/AppIconPreviews.xcassets"
        self.manifest = self.preview.parent / "AppIcons.json"
        self.app.mkdir(parents=True)
        self.preview.mkdir(parents=True)
        self.manifest.write_text('{"icons": [], "version": 3}')
        self.light = "night sky.png"
        for value, name in enumerate([self.light, "dark.png", "tinted.png"]):
            (self.repo / name).write_bytes(png_fixture(1024, 1024, value))
        (self.repo / "small").write_bytes(png_fixture(840, 840))
        self.tool(
            "sips",
            """
assert sys.argv[1:3] == ["-Z", "840"] and sys.argv[4] == "--out"
assert "Tinted" not in sys.argv[3]
if "Dark" in sys.argv[3] and os.environ.get("FAIL_DARK"):
    sys.exit(39)
Path(sys.argv[5]).write_bytes(Path("small").read_bytes())
""",
        )

    def tool(self, name, code):
        command = self.bin / name
        command.write_text(
            "#!/usr/bin/env python3\nimport os,sys\nfrom pathlib import Path\n" + code
        )
        command.chmod(0o755)

    def invoke(self, *args, expected=0, **env):
        result = subprocess.run(
            [self.repo / "icons", *args],
            cwd=self.root,
            env={**self.env, **env},
            text=True,
            capture_output=True,
            timeout=15,
        )
        self.assertEqual(result.returncode, expected, result.stderr)
        return result.stderr if expected else result.stdout

    def test_add_list_and_refresh_need_neither_a_project_nor_tuist(self):
        text = self.invoke(
            "--add", self.light, "--dark", "dark.png", "--tinted", "tinted.png"
        )
        self.assertIn("./xcode --no-open", text)
        self.assertEqual(
            self.invoke("--list").split(), ["nightsky", "NightSky", "AppIconNightSky"]
        )
        data = json.loads(self.manifest.read_bytes())
        self.assertEqual(data["version"], 3)
        (app,) = self.app.iterdir()
        (preview,) = self.preview.iterdir()
        for directory, names in (
            (
                app,
                [
                    "AppIconNightSky.png",
                    "AppIconNightSky-Dark.png",
                    "AppIconNightSky-Tinted.png",
                ],
            ),
            (preview, ["AppIconNightSky.png", "AppIconNightSky-Dark.png"]),
        ):
            images = json.loads((directory / "Contents.json").read_bytes())["images"]
            self.assertEqual([i["filename"] for i in images], names)
            self.assertEqual(
                sorted(p.name for p in directory.glob("*.png")), sorted(names)
            )
            self.assertNotIn("appearances", images[0])
            for image, variant in zip(images[1:], ("dark", "tinted")):
                self.assertEqual(
                    image["appearances"],
                    [{"appearance": "luminosity", "value": variant}],
                )
        for suffix, source in (
            ("", self.light),
            ("-Dark", "dark.png"),
            ("-Tinted", "tinted.png"),
        ):
            self.assertEqual(
                (app / f"AppIconNightSky{suffix}.png").read_bytes(),
                (self.repo / source).read_bytes(),
            )
        self.assertIn("./xcode --no-open", self.invoke("--refresh-previews"))

    def test_missing_declared_dark_artwork_preserves_the_previous_preview(self):
        self.invoke("--add", self.light, "--dark", "dark.png")
        (app,) = self.app.iterdir()
        (preview,) = self.preview.iterdir()
        dark = "AppIconNightSky-Dark.png"
        previous = (preview / dark).read_bytes()
        (app / dark).unlink()
        error = self.invoke("--refresh-previews", expected=1)
        self.assertIn(dark, error)
        self.assertEqual((preview / dark).read_bytes(), previous)

    def test_failed_dark_resize_keeps_the_old_catalog_and_child_status(self):
        original = self.manifest.read_bytes()
        self.invoke(
            "--add", self.light, "--dark", "dark.png", expected=39, FAIL_DARK="1"
        )
        self.assertFalse(list(self.app.iterdir()))
        self.assertFalse(list(self.preview.iterdir()))
        self.assertEqual(self.manifest.read_bytes(), original)
        self.assertFalse(list(self.manifest.parent.glob(".icons-stage-*")))

    def test_even_a_removal_preview_protects_every_evaluated_audience(self):
        self.invoke("--add", self.light, "--name", "Pacific", "--id", "sea")
        self.tool(
            "mise",
            """
assert sys.argv[1:] == ["exec", "--", "tuist", "dump", "--path", "Apps"]
if os.environ.get("FAIL_TUIST"):
    sys.exit(48)
print(Path("dump.json").read_text())
""",
        )
        original = self.manifest.read_bytes()
        data = project()
        configurations = data["targets"][0]["settings"]["configurations"]
        # A future audience must be protected before the installer learns its name.
        extra = deepcopy(configurations[0])
        extra["name"] = {"rawValue": "Dogfood"}
        configurations.append(extra)
        scheme = deepcopy(data["schemes"][0])
        scheme["name"] = "Dogfood Where"
        scheme["runAction"]["configuration"] = extra["name"]
        data["schemes"].append(scheme)
        dump = self.repo / "dump.json"
        for index, config in enumerate(configurations):
            changed = deepcopy(data)
            settings = changed["targets"][0]["settings"]["configurations"][index][
                "settings"
            ]
            for key in (
                "WHERE_PRIMARY_APP_ICON_NAME",
                "ASSETCATALOG_COMPILER_APPICON_NAME",
            ):
                settings[key]["string"]["_0"] = "AppIconPacific"
            dump.write_text(json.dumps(changed))
            with self.subTest(config=config["name"]):
                self.assertIn(
                    "primary", self.invoke("--remove", "sea", "--dry-run", expected=1)
                )
                self.assertEqual(self.manifest.read_bytes(), original)
        self.assertIn("primary", self.invoke("--remove", "sea", expected=1))
        dump.write_text(json.dumps(data))
        self.invoke("--remove", "sea", expected=48, FAIL_TUIST="1")
        self.assertIn("Would remove", self.invoke("--remove", "sea", "--dry-run"))
        self.assertEqual(self.manifest.read_bytes(), original)
        self.assertIn("./xcode --no-open", self.invoke("--remove", "sea"))
        self.assertEqual(
            json.loads(self.manifest.read_bytes()), {"version": 3, "icons": []}
        )
        self.assertFalse(list(self.app.iterdir()))
        self.assertFalse(list(self.preview.iterdir()))
