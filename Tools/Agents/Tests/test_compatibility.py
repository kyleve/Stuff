import os
import shutil
from unittest.mock import patch

from Tools.Agents import compatibility
from Tools.Agents.Tests.Support.checkout import AgentCheckout, skill, write


GENERATED = "<!-- Generated from AGENTS.md — do not edit directly -->\n# Old\n"


class LinkTests(AgentCheckout):
    def test_migrate_copies_and_marked_documents_preserving_manual_instructions(self):
        skill(self.skills, "example")
        asset = write(self.skills / "example/blob", b"\xff\0")
        asset.chmod(0o755)
        shutil.copytree(self.skills, self.links)
        old = write(self.root / ".hidden/CLAUDE.md", GENERATED)
        manual = write(self.root / "CLAUDE.md", "# Mine\n")
        linked = self.root / "CLAUDE.local.md"
        linked.symlink_to(manual)
        nested = write(self.root / "Feature/.claude/CLAUDE.md", GENERATED)
        ignored = [
            write(self.root / name / "CLAUDE.md", GENERATED)
            for name in (".venv", "vendor", "node_modules")
        ]
        result = self.command("--check", error="legacy generated instructions")
        self.assertIn("expected a link to an installed canonical skill", result.stderr)
        self.assertIn(
            "Feature/.claude/CLAUDE.md: preserved local Claude instructions",
            result.stderr,
        )
        self.assertTrue(old.exists())
        self.assertFalse((self.links / "example").is_symlink())
        result = self.command()
        self.assertIn("preserved local Claude instructions", result.stderr)
        self.assertEqual(
            os.readlink(self.links / "example"), "../../.agents/skills/example"
        )
        write(asset, b"new bytes")
        self.assertEqual((self.links / "example/blob").read_bytes(), b"new bytes")
        self.assertFalse(old.exists())
        self.assertTrue(linked.is_symlink())
        self.assertEqual(manual.read_text(), "# Mine\n")
        for path in [nested, *ignored]:
            self.assertEqual(path.read_text(), GENERATED)

    def test_only_our_relative_links_can_be_removed(self):
        skill(self.skills, "example")
        self.command()
        shutil.rmtree(self.skills / "example")
        self.command("--check", error="expected a link")
        self.command()
        self.assertEqual(list(self.links.iterdir()), [])
        foreign = self.links / "unrelated"
        foreign.symlink_to("missing")
        self.command(error="unrecognized or changed local content")
        self.command("--check", error="unrecognized or changed local content")
        self.assertEqual(os.readlink(foreign), "missing")

    def test_local_content_or_mode_edits_stop_before_install_and_cleanup(self):
        old = write(self.root / "CLAUDE.md", GENERATED)
        skill(self.skills, "example")
        asset = write(self.skills / "example/asset", b"\xff\0")
        asset.chmod(0o755)
        shutil.copytree(self.skills, self.links)
        local = self.links / "example/asset"
        local.chmod(0o644)
        self.command(
            "--add",
            "https://github.com/a/b",
            error="unrecognized or changed local content",
        )
        local.chmod(0o755)
        write(local, b"\xfe\0")
        self.command("--install", error="unrecognized or changed local content")
        self.assertEqual(old.read_text(), GENERATED)
        self.assertEqual(local.read_bytes(), b"\xfe\0")
        self.assertEqual(asset.read_bytes(), b"\xff\0")

    def test_linked_parents_metadata_or_assets_cannot_redirect_changes(self):
        outside = self.base / "outside"
        outside.mkdir()
        generated = write(self.root / "CLAUDE.md", GENERATED)
        for name in (
            ".claude",
            ".claude/skills",
            ".agents",
            ".agents/skills",
            ".agents/external-skills.json",
            ".agents/skills/.gitignore",
        ):
            with self.subTest(name=name):
                link = self.root / name
                link.parent.mkdir(parents=True, exist_ok=True)
                link.symlink_to(outside)
                self.command("--install", error="not a symlink")
                link.unlink()
        pipe = self.skills / "pipe"
        os.mkfifo(pipe)
        self.command("--check", error="special file")
        pipe.unlink()
        skill(self.skills, "example")
        (self.skills / "example/asset").symlink_to(outside)
        self.command("--check", error="skill package contains a symlink")
        self.command(error="skill package contains a symlink")
        self.assertEqual(list(outside.iterdir()), [])
        self.assertEqual(generated.read_text(), GENERATED)

    def test_link_failure_restores_generated_files_and_copies(self):
        skill(self.skills, "example")
        shutil.copytree(self.skills, self.links)
        generated = write(self.root / "CLAUDE.md", GENERATED)
        rename = os.rename

        def interrupt(source, target):
            if target == self.links and source.name == "skills":
                raise OSError("links busy")
            rename(source, target)

        links = compatibility.inspect_links(self.root)
        with (
            patch("os.rename", interrupt),
            self.assertRaisesRegex(OSError, "links busy"),
        ):
            compatibility.publish(self.root, links, [generated])
        self.assertEqual(generated.read_text(), GENERATED)
        self.assertFalse((self.links / "example").is_symlink())
        self.assertEqual(
            (self.links / "example/SKILL.md").read_bytes(),
            (self.skills / "example/SKILL.md").read_bytes(),
        )
