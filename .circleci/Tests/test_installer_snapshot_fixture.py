import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

from Tools.Tests.Support.checkout import copy_inputs


SCRIPT = Path(".circleci/installer_snapshot_fixture.py")
INSTALLER_CSS = "Web/InstallerKit/src/styles/site.css"


class InstallerSnapshotFixtureCacheTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        subprocess.run(["git", "init", "-q", self.root], check=True)
        subprocess.run(
            ["git", "config", "core.excludesFile", os.devnull],
            cwd=self.root,
            check=True,
        )
        copy_inputs(__file__, self.root)
        registry_path = self.root / ".github/installer-apps.json"
        registry = json.loads(registry_path.read_text())[:1]
        registry[0]["site"].update(icon="art/main.png", darkIcon="art/dark.png")
        registry_path.write_text(json.dumps(registry))
        self.write(
            "Tools/InstallerKit/Website/Fixtures/installer_update_fixtures.py",
            "# shared catalogs",
        )
        self.write("art/main.png", "light")
        self.write("art/dark.png", "dark")
        self.write("Tools/Web/Astro/Sources/astro_site.py", "# renderer")
        self.write(
            "Tools/InstallerKit/Website/Sources/installer_site_data.py", "# renderer"
        )
        self.write(
            "Tools/Testing/NativeGraph/Sources/native_graph.py", "declarations = {}"
        )
        self.write("package.json", '{"workspaces":["Web/InstallerKit"]}')
        self.write(
            "Web/InstallerKit/package.json",
            '{"name":"installer","scripts":{"check":"astro check","test:unit":"node --test tests/*.test.ts"}}',
        )
        self.write("Tests/Project.swift", "// installer fixture script")
        self.write(".gitignore", ".build/\nnode_modules/\n")
        self.write(
            "Tools/Tests/Fixtures/installer_update_site_snapshots.py",
            f"""import json, os, sys
from pathlib import Path
output = Path(sys.argv[sys.argv.index('--output') + 1])
html = Path('art/main.png').read_text()
stylesheet = Path({INSTALLER_CSS!r})
if stylesheet.is_file():
    html += '<style>' + stylesheet.read_text() + '</style>'
output.write_text(json.dumps([dict(name='Example', html=html)]))
if os.environ.get('FAIL_GENERATOR'):
    raise SystemExit(13)
""",
        )
        mise = self.write(
            "bin/mise",
            '#!/bin/sh\n[ "$*" = "exec -- npm ci" ] || exit 2\n'
            '[ -z "$FORBID_INSTALL" ] || exit 10\n'
            "echo install >> .build/install.log\n",
        )
        mise.chmod(0o755)
        subprocess.run(["git", "add", "."], cwd=self.root, check=True)
        self.cache = self.root / ".build/installer-site-fixture"
        self.output = self.cache / "InstallerSiteSnapshots.json"
        self.receipt = self.cache / "receipt.json"

    def write(self, name, content):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content)
        return path

    def command(self, name, *, root=None, check=True, **environment):
        root = root or self.root
        return subprocess.run(
            [sys.executable, str(SCRIPT), name],
            cwd=root,
            env={
                **os.environ,
                "PATH": str(root / "bin") + os.pathsep + os.environ["PATH"],
                **environment,
            },
            capture_output=True,
            text=True,
            check=check,
        )

    def test_key_tracks_registered_artwork_workspace_and_generator_inputs(self):
        before = self.command("key").stdout.strip()
        self.assertRegex(before, r"^[0-9a-f]{64}$")
        self.write("Unrelated.swift", "unrelated")
        case = self.write("Tools/InstallerKit/Tests/test_site.py", "assert True")
        subprocess.run(["git", "add", case], cwd=self.root, check=True)
        self.write(
            "Web/InstallerKit/.build/render/package.json", "ignored Astro output"
        )
        self.assertEqual(self.command("key").stdout.strip(), before)
        case.write_text("assert False")
        self.assertEqual(self.command("key").stdout.strip(), before)
        for name in (
            "Tools/InstallerKit/Website/Fixtures/installer_update_fixtures.py",
            "art/main.png",
            "art/dark.png",
            "Tools/Web/Astro/Sources/astro_site.py",
            "Tools/InstallerKit/Website/Sources/installer_site_data.py",
            "Tests/Project.swift",
        ):
            with self.subTest(name=name):
                self.write(name, "changed")
                after = self.command("key").stdout.strip()
                self.assertNotEqual(after, before)
                before = after
        manifest = self.write("NewApp/Web/package.json", "{}")
        subprocess.run(["git", "add", manifest], cwd=self.root, check=True)
        self.assertNotEqual(self.command("key").stdout.strip(), before)

    def test_nested_private_case_reuses_html_but_missing_renderer_cannot(self):
        self.assertIn("fixture miss", self.command("prepare").stdout)
        original = self.output.read_bytes(), self.receipt.read_bytes()
        case = self.write(
            "Tools/InstallerKit/Website/Tests/test_site.py", "assert True"
        )
        subprocess.run(["git", "add", case], cwd=self.root, check=True)
        self.assertIn("fixture hit", self.command("prepare", FORBID_INSTALL="1").stdout)
        case.write_text("assert False")
        self.assertIn("fixture hit", self.command("prepare", FORBID_INSTALL="1").stdout)
        (
            self.root / "Tools/InstallerKit/Website/Sources/installer_site_data.py"
        ).unlink()
        missing = self.command("prepare", check=False, FORBID_INSTALL="1")
        self.assertNotEqual(missing.returncode, 0)
        self.assertIn("installer_site_data.py", missing.stderr)
        self.assertEqual(
            (self.output.read_bytes(), self.receipt.read_bytes()), original
        )

    def test_guidance_affects_the_key_only_when_read_by_the_renderer(self):
        original = self.command("key").stdout
        guide = self.write("Web/InstallerKit/AGENTS.md", "guide")
        subprocess.run(["git", "add", guide], cwd=self.root, check=True)
        self.assertEqual(self.command("key").stdout, original)

        reader = self.write(
            "Web/InstallerKit/src/guide.ts", "import '../AGENTS.md?raw'"
        )
        subprocess.run(["git", "add", reader], cwd=self.root, check=True)
        imported = self.command("key").stdout
        self.write("Web/InstallerKit/AGENTS.md", "updated")
        self.assertNotEqual(self.command("key").stdout, imported)

    def test_imported_and_uncertain_web_inputs_invalidate_the_fixture(self):
        def stage(path, text):
            subprocess.run(
                ["git", "add", self.write(path, text)], cwd=self.root, check=True
            )

        theme = "Web/Fourth/src/theme.css"
        stage(theme, "body { color: red }")
        for importer in (
            "",
            '@import "../../Fourth/src/theme.css";',
            "@import var(--theme);",
        ):
            with self.subTest(importer=importer):
                stage("Web/InstallerKit/src/site.css", importer)
                stage(theme, "body { color: red }")
                before = self.command("key").stdout
                stage(theme, "body { color: blue }")
                self.assertEqual(self.command("key").stdout != before, bool(importer))

    def test_only_installer_styles_regenerate_the_cached_html(self):
        editor_css = "Web/SubwayMosaic/src/editor/studio.css"

        def commit(message):
            # The builder keys tracked inputs. An untracked stylesheet would
            # make the editor check pass even if its entire workspace leaked in.
            subprocess.run(
                ["git", "add", INSTALLER_CSS, editor_css], cwd=self.root, check=True
            )
            subprocess.run(
                [
                    "git",
                    "-c",
                    "core.hooksPath=/dev/null",
                    "-c",
                    "commit.gpgsign=false",
                    "-c",
                    "user.name=Fixture",
                    "-c",
                    "user.email=fixture@example.test",
                    "commit",
                    "-qm",
                    message,
                ],
                cwd=self.root,
                check=True,
            )

        self.write(INSTALLER_CSS, "body { color: red; }")
        self.write(editor_css, "body { color: red; }")
        commit("Track both stylesheets")
        original = self.command("key").stdout.strip()
        self.assertIn("fixture miss", self.command("prepare").stdout)
        self.assertIn(
            "<style>body { color: red; }</style>",
            json.loads(self.output.read_text())[0]["html"],
        )

        case = self.write("Web/InstallerKit/tests/site-data.test.ts", "test edit")
        subprocess.run(["git", "add", case], cwd=self.root, check=True)
        first = self.output.read_bytes()
        self.assertEqual(self.command("key").stdout.strip(), original)
        self.assertIn("fixture hit", self.command("prepare").stdout)
        self.assertEqual(self.output.read_bytes(), first)
        self.write(INSTALLER_CSS, "body { color: blue; }")
        commit("Change installer style")
        updated = self.command("key").stdout.strip()
        self.assertNotEqual(updated, original)
        self.assertIn("fixture miss", self.command("prepare").stdout)
        rendered = self.output.read_bytes()
        self.assertIn(
            "<style>body { color: blue; }</style>", json.loads(rendered)[0]["html"]
        )
        receipt = self.receipt.read_bytes()
        self.assertEqual(json.loads(receipt)["input_sha256"], updated)

        self.write(editor_css, "body { color: blue; }")
        commit("Change editor style")
        self.assertEqual(self.command("key").stdout.strip(), updated)
        self.assertIn("fixture hit", self.command("prepare", FORBID_INSTALL="1").stdout)
        self.assertEqual(self.output.read_bytes(), rendered)
        self.assertEqual(self.receipt.read_bytes(), receipt)

    def test_astro_raw_import_makes_a_test_part_of_the_html(self):
        case = self.write("Web/InstallerKit/tests/data.test.ts", "before")
        page = self.write(
            "Web/InstallerKit/src/index.astro",
            "---\nimport text from '../tests/data.test.ts?raw';\n---\n<pre>{text}</pre>",
        )
        subprocess.run(["git", "add", page, case], cwd=self.root, check=True)
        original = self.command("key").stdout
        case.write_text("after")
        self.assertNotEqual(self.command("key").stdout, original)

    def test_fixture_rebuilds_when_the_renderer_reads_a_test(self):
        case = self.write("Web/InstallerKit/tests/title.test.ts", "before")
        generator = (
            self.root / "Tools/Tests/Fixtures/installer_update_site_snapshots.py"
        )
        generator.write_text(
            generator.read_text().replace(
                "art/main.png", case.relative_to(self.root).as_posix()
            )
        )
        subprocess.run(["git", "add", generator, case], cwd=self.root, check=True)
        self.assertIn("fixture miss", self.command("prepare").stdout)
        case.write_text("after")
        self.assertIn("fixture miss", self.command("prepare").stdout)
        self.assertEqual(json.loads(self.output.read_text())[0]["html"], "after")

    def test_hit_across_checkouts_with_different_untracked_bytecode(self):
        bytecode = Path("Tools/InstallerKit/Website/Sources/__pycache__/render.pyc")
        key = self.command("key").stdout
        self.write(bytecode, "first checkout")
        self.assertIn("fixture miss", self.command("prepare").stdout)
        with tempfile.TemporaryDirectory() as temporary:
            checkout = Path(temporary) / "relocated"
            shutil.copytree(self.root, checkout)
            (checkout / bytecode).write_bytes(b"second checkout")
            self.assertEqual(self.command("key", root=checkout).stdout, key)
            prepared = self.command("prepare", root=checkout, FORBID_INSTALL="1")
            self.assertIn("fixture hit", prepared.stdout)

    def test_hit_without_node_and_recovery_from_invalid_restores(self):
        self.assertIn("fixture miss", self.command("prepare").stdout)
        content = self.output.read_bytes()
        self.assertEqual(
            json.loads(self.receipt.read_text()),
            {
                "input_sha256": self.command("key").stdout.strip(),
                "output_sha256": hashlib.sha256(content).hexdigest(),
                "bytes": len(content),
            },
        )
        self.assertIn("fixture hit", self.command("prepare", FORBID_INSTALL="1").stdout)
        self.output.write_bytes(b"corrupt")
        self.assertIn("fixture miss", self.command("prepare").stdout)
        self.assertEqual(self.output.read_bytes(), content)
        self.receipt.write_text("[]")
        self.assertIn("fixture miss", self.command("prepare").stdout)
        self.receipt.write_bytes(b"invalid receipt")
        self.assertIn("fixture miss", self.command("prepare").stdout)
        self.output.unlink()
        self.assertIn("fixture miss", self.command("prepare").stdout)
        self.assertEqual(self.output.read_bytes(), content)

    def test_failed_generation_keeps_previous_pair_and_retry_uses_current_source(self):
        self.command("prepare")
        previous = self.receipt.read_bytes(), self.output.read_bytes()
        self.write("art/main.png", "new artwork")
        failed = self.command("prepare", check=False, FAIL_GENERATOR="1")
        self.assertNotEqual(failed.returncode, 0)
        self.assertIn("exit status 13", failed.stderr)
        self.assertEqual(
            (self.receipt.read_bytes(), self.output.read_bytes()), previous
        )
        self.assertIn("fixture miss", self.command("prepare").stdout)
        self.assertEqual(json.loads(self.output.read_text())[0]["html"], "new artwork")
