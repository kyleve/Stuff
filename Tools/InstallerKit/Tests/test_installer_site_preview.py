from contextlib import nullcontext, redirect_stderr, redirect_stdout
import io
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import Mock, patch

from Tools import process_group
from Tools.InstallerKit.catalog_project import tool_paths
from Tools.InstallerKit.installer_site_preview import main
from Tools.InstallerKit.Examples.installer_update_fixtures import site_scenarios
from Tools.repository import repository_root
from Tools.Web.site_files import read_tree


class InstallerSitePreviewTests(unittest.TestCase):
    def test_help_and_invalid_fixture_do_not_require_node_or_mise(self):
        command = [sys.executable, "-m", "Tools.InstallerKit.installer_site_preview"]
        for arguments, expected in (
            (["--help"], 0),
            (["dev", "--fixture", "unknown"], 2),
        ):
            with tempfile.TemporaryDirectory() as temporary:
                result = subprocess.run(
                    [*command, *arguments],
                    cwd=temporary,
                    env={
                        "PATH": "/usr/bin:/bin",
                        "PYTHONPATH": str(repository_root(__file__)),
                    },
                    capture_output=True,
                    text=True,
                )
            self.assertEqual(result.returncode, expected)
            self.assertNotIn("Traceback", result.stderr)

    def test_public_preview_command_finds_mise_with_minimal_path_and_propagates_server_exit(
        self,
    ):
        command = [sys.executable, "-m", "Tools.InstallerKit.installer_site_preview"]
        with tempfile.TemporaryDirectory(prefix="preview ü ") as temporary:
            root = Path(temporary)
            fake = root / "mise data/bin/mise"
            fake.parent.mkdir(parents=True)
            log = root / "preview.json"
            python, uv = tool_paths()
            fake.write_text(
                f"#!{sys.executable}\n"
                + f"log = {str(log)!r}\ntools = {{'python': {python!r}, 'uv': {uv!r}}}\n"
                + """import json, os, sys
from pathlib import Path
assert 'GH_TOKEN' not in os.environ
if sys.argv[1] == "which":
    print(tools[sys.argv[2]])
    sys.exit(0)
source = Path(os.environ["INSTALLER_SITE_DATA"])
data = json.loads(source.read_text())
Path(log).write_text(json.dumps({
    "data": data, "arguments": sys.argv[1:], "workspace": str(source.parent),
    "path": os.environ["STUFF_PREVIEW_PATH"],
    "public": (Path(os.environ["INSTALLER_SITE_PUBLIC"]) / "updates.json").is_file()
}))
sys.exit(17)
"""
            )
            fake.chmod(0o755)
            result = subprocess.run(
                [*command, "dev", "--fixture", "empty", "--port", "4444"],
                cwd=root,
                env={
                    **os.environ,
                    "PATH": "/usr/bin:/bin",
                    "MISE_DATA_DIR": str(fake.parent.parent),
                    "GH_TOKEN": "must-stay-in-fetch",
                    "PYTHONPATH": str(repository_root(__file__)),
                },
                capture_output=True,
                text=True,
            )
            self.assertEqual(result.returncode, 17, result.stderr)
            value = json.loads(log.read_text())
            self.assertEqual(value["arguments"][:4], ["exec", "node", "--", "node"])
            self.assertEqual(value["data"]["apps"], [])
            self.assertTrue(value["public"])
            self.assertIn("dev", value["arguments"])
            self.assertIn("--ignore-lock", value["arguments"])
            self.assertIn("4444", value["arguments"])
            self.assertEqual(value["path"], "/Stuff/apps/")
            self.assertNotIn("http://localhost:", result.stdout)
            self.assertFalse(Path(value["workspace"]).exists())

    def test_dev_and_preview_serve_the_same_feed_and_exact_active_manifests(self):
        served = {}

        def inspect(command, *, cwd, env):
            self.assertNotIn("GH_TOKEN", env)
            if "dev" in command:
                mode, root = "dev", Path(env["INSTALLER_SITE_PUBLIC"])
            else:
                mode, root = "preview", Path(command[command.index("--outDir") + 1])
                self.assertTrue((root / "apps/index.html").is_file())
            served[mode] = {
                name: data
                for name, data in read_tree(root).items()
                if name == "updates.json" or name.startswith(("manifests/", "assets/"))
            }
            return nullcontext(Mock(wait=Mock(return_value=0)))

        with (
            patch.dict(os.environ, GH_TOKEN="test-token"),
            patch.object(process_group, "child", side_effect=inspect),
            redirect_stdout(io.StringIO()),
        ):
            for mode in ("dev", "preview"):
                self.assertEqual(main([mode, "--fixture", "retired"]), 0)
            self.assertEqual(served["dev"], served["preview"])
            self.assertEqual(
                json.loads(served["dev"]["updates.json"]), site_scenarios()["retired"]
            )
        # Both apps have PR 42. Only Lantern retired it.
        manifests = {
            f"manifests/{channel}/{build}.plist"
            for channel in ("lantern/main", "example/main", "example/pr-42")
            for build in ("1-1", "2-1")
        }
        images = {name for name in served["dev"] if name.startswith("assets/lantern/")}
        self.assertEqual(len(images), 2)
        self.assertEqual(set(served["dev"]), {"updates.json", *manifests, *images})

    def test_production_preview_builds_before_serving_and_stops_on_build_failure(self):
        with (
            tempfile.TemporaryDirectory() as build_root,
            patch(
                "Tools.InstallerKit.installer_site_preview.ASTRO_ROOT", Path(build_root)
            ),
            patch(
                "Tools.InstallerKit.installer_site_preview.render_site",
                side_effect=ValueError("template failed"),
            ) as build,
            patch.object(process_group, "child") as serve,
            redirect_stderr(io.StringIO()) as stderr,
        ):
            self.assertEqual(main(["preview"]), 1)
            self.assertEqual(list((Path(build_root) / ".build").iterdir()), [])
        build.assert_called_once()
        serve.assert_not_called()
        self.assertIn("template failed", stderr.getvalue())

    def test_uncertain_shutdown_keeps_catalog_and_public_inputs(self):
        with tempfile.TemporaryDirectory() as temporary:
            with (
                patch(
                    "Tools.InstallerKit.installer_site_preview.ASTRO_ROOT",
                    Path(temporary),
                ),
                patch.object(
                    process_group, "child", side_effect=process_group.UnconfirmedStop(1)
                ) as run,
                redirect_stdout(io.StringIO()),
                redirect_stderr(io.StringIO()) as diagnostic,
                self.assertRaises(process_group.UnconfirmedStop),
            ):
                main(["dev"])
            env = run.call_args.kwargs["env"]
            workspace = Path(env["INSTALLER_SITE_CACHE"]).parent
            self.assertIn(str(workspace), diagnostic.getvalue())
            catalog = Path(env["INSTALLER_SITE_DATA"])
            public = Path(env["INSTALLER_SITE_PUBLIC"])
            self.assertTrue(catalog.is_file())
            self.assertTrue((public / "updates.json").is_file())
            self.assertTrue((public / "manifests/lantern/main/1-1.plist").is_file())
