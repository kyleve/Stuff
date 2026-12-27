import json
import os
import shutil

from Tools.Agents.Tests.Support.checkout import AgentCheckout, skill, write


class InstallationTests(AgentCheckout):
    def test_an_invalid_later_pin_blocks_the_first_fetch_and_migration(self):
        _, first = self.upstream("first")
        skill(self.skills, "local")
        shutil.copytree(self.skills, self.links)
        for pin, message in (
            ({"exclude": ["SKILL.md"]}, "cannot exclude"),
            ({"exclude": "docs"}, "must be an array"),
            ({"ref": "-h"}, "revision"),
            ({"repo": "owner/../other"}, "owner/repository"),
        ):
            with self.subTest(pin=pin):
                self.pins(first=first, second={**first, **pin})
                self.command("--install", error=message)
                self.assertFalse((self.skills / "first").exists())
                self.assertFalse((self.links / "local").is_symlink())
        write(self.manifest, "[]")
        self.command(error="must contain an object")
        self.pins(**{"bad/name": first})
        self.command(error="invalid skill name")

    def test_install_repairs_at_pin_prunes_exclusions_and_skips_a_valid_tree(self):
        directory, pin = self.upstream("one")
        source = directory / "one"
        skill(source, ".hidden")
        (source / "extras").symlink_to("../outside")
        asset = write(source / "assets/image", b"\xff\0")
        asset.chmod(0o755)
        pin.update(ref=self.commit(directory), exclude=[".hidden", "extras"])
        self.pins(one=pin)
        skill(directory, "one", "unrequested change")
        self.commit(directory)
        skill(self.skills, "one")
        skill(self.skills / "one", ".nested")
        self.command("--install")
        installed = self.skills / "one"
        self.assertEqual(
            sorted(p.name for p in installed.iterdir()), ["SKILL.md", "assets"]
        )
        self.assertEqual((installed / "assets/image").read_bytes(), b"\xff\0")
        self.assertTrue(os.access(installed / "assets/image", os.X_OK))
        self.assertTrue((installed / "SKILL.md").read_text().endswith("upstream"))
        self.assertEqual(json.loads(self.manifest.read_text())["one"], pin)
        write(installed / ".hidden/leftover", "packaging")
        self.command("--check", error="excluded packaging remains")
        self.command("--install")
        self.assertFalse((installed / ".hidden").exists())
        directory.rename(self.base / "offline")
        self.assertEqual(self.command("--install").stdout, "")

    def test_unchanged_update_repairs_an_invalid_skill_and_preserves_new_document(self):
        directory, pin = self.upstream("one")
        write(directory / "one/CLAUDE.md", "Upstream instructions")
        pin["ref"] = self.commit(directory)
        self.pins(one=pin)
        write(self.skills / "one/SKILL.md", b"\xff")
        write(
            self.skills / "one/CLAUDE.md",
            "<!-- Generated from AGENTS.md — do not edit directly -->\n",
        )
        self.command("--update")
        self.assertEqual(
            (self.links / "one/CLAUDE.md").read_text(), "Upstream instructions"
        )
        self.command("--check")
        self.assertIn("already at", self.command("--update").stdout)

    def test_partial_update_keeps_first_pin_installed_and_second_retryable(self):
        first, pin1 = self.upstream("first")
        second, pin2 = self.upstream("second")
        self.pins(first=pin1, second=pin2)
        for name, directory in (("first", first), ("second", second)):
            skill(self.skills, name, "before")
            skill(directory, name, "after")
            self.commit(directory)
        shutil.copytree(self.skills, self.links)
        offline = second.rename(self.base / "offline")
        result = self.command("--update", error="Failed to fetch owner/second@HEAD")
        self.assertIn("Updated first", result.stdout)
        self.assertIn("after", (self.links / "first/SKILL.md").read_text())
        self.assertIn("before", (self.links / "second/SKILL.md").read_text())
        recorded = json.loads(self.manifest.read_text())
        self.assertEqual(
            recorded["first"]["ref"], self.git("rev-parse", "HEAD", cwd=first)
        )
        self.assertEqual(recorded["second"], pin2)
        offline.rename(second)
        self.assertIn("first already at", self.command("--update").stdout)
        self.assertIn("after", (self.links / "second/SKILL.md").read_text())
        self.assertEqual(
            os.readlink(self.links / "second"), "../../.agents/skills/second"
        )

    def test_first_install_is_already_linked_if_second_fetch_fails(self):
        _, one = self.upstream("one")
        self.pins(one=one, two={"repo": "owner/two", "ref": "123", "path": "two"})
        result = self.command("--install", error="Failed to fetch owner/two@123")
        self.assertIn("Installed one", result.stdout)
        self.assertIn("upstream", (self.links / "one/SKILL.md").read_text())
        self.assertFalse((self.skills / "two").exists())

    def test_manifest_cannot_claim_a_local_file_or_a_tracked_skill(self):
        _, pin = self.upstream("one")
        self.pins(one=pin)
        notes = write(self.skills / "one", "local notes")
        self.command("--install", error="expected an unlinked skill directory")
        self.assertEqual(notes.read_text(), "local notes")
        notes.unlink()
        owned = skill(self.skills, "one", "mine")
        self.git("add", ".agents/skills/one")
        self.command("--check", error="refusing to replace a tracked skill")
        self.command("--update", error="refusing to replace a tracked skill")
        self.assertTrue(owned.read_text().endswith("mine"))
        owned.unlink()
        self.command("--install", error="refusing to replace a tracked skill")
        self.assertFalse(owned.exists())

    def test_invalid_owned_assets_stop_before_publication_but_invalid_pins_can_be_repaired(
        self,
    ):
        _, pin = self.upstream("one")
        self.pins(one=pin, two={**pin, "repo": "owner/two"})
        skill(self.skills, "local")
        asset = self.skills / "local/asset"
        asset.symlink_to("SKILL.md")
        self.command("--install", error="skill package contains a symlink")
        self.assertFalse(self.links.exists())
        self.assertFalse((self.skills / "one").exists())
        asset.unlink()
        write(
            self.skills / "one/SKILL.md",
            "---\nname: one\ndescription: ok\noption: !!bool invalid\n---\n",
        )
        skill(self.skills, "two")
        (self.skills / "two/unsafe").symlink_to("SKILL.md")
        self.command("--install", error="Failed to fetch owner/two")
        self.assertIn("upstream", (self.links / "one/SKILL.md").read_text())
        self.assertFalse(os.path.lexists(self.links / "two"))

    def test_add_cannot_replace_owned_skill_explicitly_or_by_inference(self):
        self.upstream("owned")
        entry = skill(self.skills, "owned", "mine")
        for args in (
            ("git@github.com:owner/owned.git", "owned"),
            ("https://github.com/owner/owned/",),
        ):
            self.command("--add", *args, error="refusing to replace a repo-owned skill")
        self.assertTrue(entry.read_text().endswith("mine"))
        self.assertFalse(self.manifest.exists())

    def test_ambiguous_add_requires_a_name_and_stages_only_its_metadata(self):
        directory, _ = self.upstream("one")
        skill(directory, "two")
        sha = self.commit(directory)
        self.git("add", "AGENTS.md")
        url = "https://github.com/owner/one.git"
        self.command("--add", url, error="Multiple skills")
        self.command("--git-add", "--add", url, "two")
        self.assertEqual(
            self.git("diff", "--cached", "--name-only").splitlines(),
            [".agents/external-skills.json", ".agents/skills/.gitignore", "AGENTS.md"],
        )
        self.assertEqual(
            json.loads(self.manifest.read_text()),
            {"two": {"repo": "owner/one", "path": "two", "ref": sha}},
        )
        self.assertIn("/two/", (self.skills / ".gitignore").read_text())
        self.assertTrue((self.links / "two/SKILL.md").exists())

    def test_locked_index_reports_how_to_stage_and_later_sync_preserves_unstaged_edits(
        self,
    ):
        self.upstream("one")
        lock = write(self.root / ".git/index.lock", "")
        self.command(
            "--add",
            "git@github.com:owner/one.git",
            "--git-add",
            error="git add -A -- .agents/external-skills.json .agents/skills/.gitignore",
        )
        self.assertTrue((self.links / "one/SKILL.md").exists())
        lock.unlink()
        self.command("--git-add")
        self.assertEqual(self.git("diff", "--cached", "--name-only"), "")

    def test_selected_parent_and_nested_entry_cannot_escape_into_other_packages(self):
        directory, pin = self.upstream("one")
        (directory / "alias").symlink_to(".")
        skill(directory / "one", "nested")
        pin["ref"] = self.commit(directory)
        entry = write(self.skills / "one/SKILL.md", "old")
        self.pins(one={**pin, "path": "alias/one"})
        self.command("--install", error="expected an unlinked skill directory")
        self.pins(one=pin)
        result = self.command("--install", error="exactly one root SKILL.md")
        self.assertIn(f"Cannot install one from owner/one@{pin['ref']}", result.stderr)
        shutil.rmtree(directory / "one/nested")
        (directory / "one/asset").symlink_to("SKILL.md")
        self.commit(directory)
        self.command("--update", error="skill package contains a symlink")
        self.assertEqual(json.loads(self.manifest.read_text())["one"], pin)
        self.assertEqual(entry.read_text(), "old")
