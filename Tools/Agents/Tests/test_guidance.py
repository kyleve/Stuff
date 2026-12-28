import os
import shutil
import subprocess

from Tools.Agents.Tests.Support.checkout import AgentCheckout, skill, write


class GuidanceTests(AgentCheckout):
    def test_utf8_chain_budget_with_override_precedence_and_blank_fallback(self):
        root = write(self.root / "AGENTS.md", "é" * 4096)
        write(self.root / "Feature/AGENTS.md", "x" * 10000)
        child = write(self.root / "Feature/Child/AGENTS.md", "x" * 10476)
        self.assertIn("28672/28672 bytes", self.command("--check").stdout)
        write(child, child.read_text() + "é")
        self.command("--check", error="instruction chain is 28674 bytes")
        override = write(self.root / "Feature/AGENTS.override.md", "short")
        self.assertIn("18679/28672 bytes", self.command("--check").stdout)
        write(override, " \n")
        write(root, root.read_text() + "x")
        result = self.command("--check", error="root instruction is 8193 bytes")
        self.assertIn("chain is 28675 bytes", result.stderr)

    def test_owned_skill_budget_duplicates_and_nested_entries(self):
        entry = skill(self.skills, "local")
        write(entry, entry.read_bytes().ljust(12288, b"x"))
        self.command("--check")
        write(entry, entry.read_bytes() + b"x")
        write(self.skills / "other/SKILL.md", entry.read_bytes())
        write(self.skills / "local/.hidden/SKILL.md", b"")
        result = self.command("--check", error="skill entry point is 12289 bytes")
        self.assertIn("exactly one root SKILL.md", result.stderr)
        self.assertIn("name must match directory", result.stderr)
        self.assertIn("duplicate skill name", result.stderr)

    def test_links_resolve_from_both_locations_before_any_skills_are_linked(self):
        write(self.root / ".agents/references/a guide.md", "# Introduction\n")
        skill(self.skills, "other", "# Other\n")
        skill(
            self.skills, "local", "[guide](../../references/a%20guide.md#introduction)"
        )
        self.command("--check", error="from Claude skill path")
        skill(
            self.skills,
            "local",
            """[guide](../../../.agents/references/a%20guide.md#introduction)
[nearby](../other/SKILL.md#other)
[template](assets/report.md)
""",
        )
        write(self.skills / "local/assets/report.md", "[placeholder](missing.md)")
        write(self.root / "node_modules/x/AGENTS.md", "[ignored](missing.md)")
        write(self.root / "AGENTS.md", "# Root\n[empty]() [here](#root)\n")
        self.pins(optional={"repo": "a/b", "path": "optional", "ref": "pinned"})
        result = self.command("--check")
        self.assertIn(
            "External skills absent (layout checks skipped): optional", result.stdout
        )
        self.assertIn("Claude skill links absent (allowed): 2", result.stdout)
        self.assertFalse(self.links.exists())
        self.assertFalse((self.skills / ".gitignore").exists())
        write(
            self.root / "AGENTS.md", "[bad](#absent)\n[escape](../out)\n[missing](none)"
        )
        result = self.command("--check", error="missing anchor")
        self.assertIn("escapes repository", result.stderr)
        self.assertIn("missing local link none", result.stderr)

    def test_inventory_catches_hidden_new_and_linked_instructions_but_allows_deletion(
        self,
    ):
        deleted = write(self.root / "Old/AGENTS.md", "x" * 30000)
        self.git("add", "Old")
        deleted.unlink()
        self.command("--check")
        write(self.root / ".agents/AGENTS.md", b"\xff")
        (self.root / "AGENTS.override.md").symlink_to("AGENTS.md")
        result = self.command("--check", error="invalid UTF-8")
        self.assertIn("not a symlink", result.stderr)

    def test_check_never_changes_home_index_links_or_checkout_even_on_failure(self):
        def snapshot():
            return {
                path.relative_to(self.base): (
                    path.lstat().st_mtime_ns,
                    path.lstat().st_mode,
                )
                for path in self.base.rglob("*")
            }

        entry = skill(self.skills, "local")
        self.git("add", "AGENTS.md")
        self.links.mkdir(parents=True)
        (self.links / "local").symlink_to("../../.agents/skills/local")
        for error in (None, "invalid frontmatter"):
            if error:
                write(entry, "---\nname: [\n---\n")
            before = snapshot()
            self.command("--check", error=error)
            self.assertEqual(snapshot(), before)

    def test_invalid_installed_skill_is_reported_without_refresh(self):
        self.pins(example={"repo": "a/b", "path": "example", "ref": "pinned"})
        entry = write(self.skills / "example/SKILL.md", "invalid")
        result = self.command("--check", error="missing YAML frontmatter")
        self.assertIn("checks failed", result.stdout)
        self.assertEqual(entry.read_text(), "invalid")
        self.assertFalse(self.links.exists())

    def test_relative_launcher_uses_its_checkout_even_with_cdpath_and_no_system_python(
        self,
    ):
        other = self.base / "other"
        skill(other / "checkout/.agents/skills", "other")
        skill(self.skills, "local")
        bin_dir = self.base / "bin"
        bin_dir.mkdir()
        (bin_dir / "git").symlink_to(shutil.which("git"))
        result = subprocess.run(
            ["checkout/sync-agents", "--git-add"],
            cwd=self.base,
            capture_output=True,
            text=True,
            env={**self.env, "CDPATH": str(other), "PATH": str(bin_dir)},
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertTrue((self.links / "local/SKILL.md").is_file())
        self.assertFalse((other / "checkout/.claude").exists())

    def test_usage_and_link_only_sync_need_no_prepared_environment(self):
        self.venv.rename(self.base / "unavailable")
        skill(self.skills, "local")
        for args in (
            ("--install",),
            ("--update",),
            ("--add", "https://github.com/a/b"),
            ("--git-add",),
        ):
            self.command("--check", *args, error="--check cannot be combined")
        self.command("--add", "bogus", error="Could not parse GitHub repo")
        self.command("--typo", "--install", error="unknown option '--typo'")
        self.command(
            "--add",
            "--git-add",
            "https://github.com/a/b",
            error="requires a GitHub URL",
        )
        self.command(
            "--add", "https://github.com/a/b", "../bad", error="invalid skill name"
        )
        self.command(
            "--add",
            "https://github.com/a/b",
            "--git-add",
            "example",
            error="unknown option 'example'",
        )
        self.command("--update", "--install", error="choose only one")
        self.command("--help")
        self.assertFalse(self.links.exists())
        self.command("--git-add")
        self.assertEqual(
            os.readlink(self.links / "local"), "../../.agents/skills/local"
        )

    def test_missing_or_stale_reader_fails_before_migration_or_fetch(self):
        self.pins(example={"repo": "a/b", "path": "example", "ref": "pinned"})
        skill(self.skills, "local")
        shutil.copytree(self.skills, self.links)
        self.env["PYTHONPATH"] = str(self.base / "ambient")
        write(self.base / "ambient/yaml.py", "raise AssertionError('ambient parser')\n")
        lock = self.root / "Tools/Python/uv.lock"
        original = lock.read_bytes()
        write(lock, "package = []")
        self.command("--update", error="./setup")
        write(lock, original)
        package = next(self.venv.glob("lib/python*/site-packages/yaml"))
        module = package / "__init__.py"
        write(module, module.read_bytes() + b"\ndel AliasEvent\n")
        self.command("--install", error="./setup")
        self.assertFalse((self.links / "local").is_symlink())
        package.rename(self.base / "missing")
        for option in ("--install", "--add", "--check"):
            args = ["https://github.com/a/b"] if option == "--add" else []
            self.command(option, *args, error="./setup")
        self.assertFalse((self.links / "local").is_symlink())
        self.assertFalse((self.skills / ".gitignore").exists())
        self.command()
        self.assertTrue((self.links / "local").is_symlink())
