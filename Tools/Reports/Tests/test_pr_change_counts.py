"""Exercise the PR count command against real, isolated Git histories."""

import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

from Tools.Reports.pr_change_counts import framework_name, tool_name
from Tools.repository import repository_root


class FrameworkNameTests(unittest.TestCase):
    def test_module_and_site_sources_share_labels_with_their_tests(self):
        for root, name, paths in (
            (
                "Apple/Apps/Where/Where",
                "Where",
                ("Sources/WhereApp.swift", "Tests/WhereTests.swift"),
            ),
            (
                "Apple/Apps/Where/App",
                "Where",
                ("Sources/WhereApp.swift", "Tests/WhereTests.swift"),
            ),
            (
                "Apple/Apps/Example/App",
                "Example",
                ("Sources/Example.swift", "Tests/ExampleTests.swift"),
            ),
            (
                "Apple/Apps/Where/WhereUI",
                "WhereUI",
                ("Sources/View.swift", "SnapshotTests/View.swift"),
            ),
            ("Apple/Apps/Bad|Name/App", "Other", ("Tests/Example.swift",)),
            (
                "Shared/Periscope/PeriscopeUI",
                "PeriscopeUI",
                ("Sources/View.swift", "Tests/View.swift", "SnapshotTests/View.swift"),
            ),
            (
                "Web/SubwayMosaic",
                "SubwayMosaic",
                ("src/index.astro", "tests/browser/test.spec.ts"),
            ),
            (
                "Shared/Flyover/Web",
                "Flyover Web",
                ("src/page.astro", "tests/ui.spec.ts"),
            ),
            (
                "Web/Flyover",
                "Flyover Web",
                ("src/page.astro", "tests/ui.spec.ts"),
            ),
            (
                "Tools/InstallerKit/Site",
                "InstallerKit Site",
                ("src/site.ts", "tests/site.test.ts"),
            ),
            (
                "Web/InstallerKit",
                "InstallerKit Site",
                ("src/site.ts", "tests/site.test.ts"),
            ),
        ):
            for path in paths:
                with self.subTest(root=root, path=path):
                    self.assertEqual(
                        framework_name(os.fsencode(f"{root}/{path}")), name
                    )


class ToolNameTests(unittest.TestCase):
    def test_labels_come_from_the_diff_path(self):
        for path, label in (
            ("Tools/Reports/pr_change_counts.py", "Reports"),
            ("Tools/file_transaction.py", "file_transaction"),
            ("pr-change-counts", "pr-change-counts"),
            ("Apple/Apps/Where/RegionKit/Tools/source/data.json", "RegionKit"),
            (
                "Apple/Shared/Periscope/Prototypes/Benchmark/Sources/Main.swift",
                "Benchmark",
            ),
            (".circleci/selection.py", ".circleci"),
            ("Tools/Bad|Name\nRow/file.py", "Other"),
            ("bad|command", "Other"),
        ):
            with self.subTest(path=path):
                self.assertEqual(tool_name(os.fsencode(path)), label)


class PRChangeCountsTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="pr counts ü ")
        self.addCleanup(temporary.cleanup)
        self.outside = Path(temporary.name)
        self.checkout = self.outside / "checkout ü"
        (self.checkout / "Tools/Reports").mkdir(parents=True)
        self.environment = {
            **os.environ,
            "GIT_CONFIG_GLOBAL": os.devnull,
            "GIT_CONFIG_NOSYSTEM": "1",
            # A later fixture commit stages every file left by the previous run.
            "PYTHONDONTWRITEBYTECODE": "1",
        }
        for name in (
            "pr-change-counts",
            "Tools/Reports/pr_change_counts.py",
            "Tools/repository.py",
        ):
            shutil.copy2(repository_root(__file__) / name, self.checkout / name)
        self.git("init", "-q", "-b", "main")
        self.git("config", "user.name", "PR Count Test")
        self.git("config", "user.email", "test@example.test")

    def git(self, *args):
        return subprocess.check_output(
            ["git", *args], cwd=self.checkout, env=self.environment, text=True
        ).strip()

    def write(self, name, contents):
        path = self.checkout / name
        path.parent.mkdir(parents=True, exist_ok=True)
        if isinstance(contents, str):
            path.write_text(contents, encoding="utf-8")
        else:
            path.write_bytes(contents)

    def commit(self):
        self.git("add", "--all")
        self.git("commit", "-qm", "Fixture commit")
        return self.git("rev-parse", "HEAD")

    def run_command(self, *args, environment=None):
        return subprocess.run(
            [self.checkout / "pr-change-counts", *args],
            cwd=self.outside,
            env=self.environment if environment is None else environment,
            text=True,
            capture_output=True,
            timeout=15,
        )

    def test_merge_base_categories_and_snapshot_moves(self):
        snapshots = "App/SnapshotTests/__Snapshots__/Example"
        self.write(".gitattributes", "**/__Snapshots__/**/*.png diff=lfs\n")
        self.write("App/Sources/Test.swift", "keep\nold\n")
        self.write("remove.md", "remove this\nand this\nand this too\n")
        self.write(f"{snapshots}/changed.png", b"\0before")
        self.write(f"{snapshots}/removed.png", b"\0delete")
        self.write(f"{snapshots}/renamed.png", b"\0rename")
        self.write(f"{snapshots}/move-out.png", b"\0move out")
        self.write("App/Resources/move-in.png", b"\0move in")
        base = self.commit()
        self.write("base-branch-only.md", "changes on main\n")
        self.git("update-ref", "refs/remotes/origin/main", self.commit())
        self.git("switch", "-qc", "topic", base)

        self.write("App/Sources/Test.swift", "keep\nnew\nextra\n")
        self.write("App/Tests/Fixtures/values.json", "{}\n")
        self.write("App/Resources/values.json", "{}\n")
        self.write("App/Resources/other.png", b"\0other asset")
        self.write(".github/workflows/check.yml", "name: Check\n")
        self.write("Tools/example.py", "enabled = True\n")
        self.write("other.unknown", "other change\n")
        self.write("guide\twith spaces\nand ü.MARKDOWN", "new documentation\n")
        self.write(f"{snapshots}/changed.png", b"\0after")
        self.write(
            f"{snapshots}/added.png",
            f"version https://git-lfs.github.com/spec/v1\noid sha256:{'a' * 64}\nsize 10\n",
        )
        (self.checkout / "remove.md").unlink()
        (self.checkout / f"{snapshots}/removed.png").unlink()
        self.git("mv", f"{snapshots}/renamed.png", f"{snapshots}/renamed ü.png")
        self.git("mv", f"{snapshots}/move-out.png", "App/Resources/moved-out.png")
        self.git("mv", "App/Resources/move-in.png", f"{snapshots}/moved-in.png")
        head = self.commit()

        expected = (
            "| Markdown | 2 | 1 | 3 | -2 | 0 |\n"
            "| App code | 1 | 2 | 1 | +1 | 0 |\n"
            "| Resources | 2 | 1 | 0 | +1 | 1 |\n"
            "| Tests | 1 | 1 | 0 | +1 | 0 |\n"
            "| Configuration | 1 | 1 | 0 | +1 | 0 |\n"
            "| Tooling | 1 | 1 | 0 | +1 | 0 |\n"
            "| Other | 1 | 1 | 0 | +1 | 0 |\n"
            "| Snapshots added | 2 | 0 | 0 | 0 | 2 |\n"
            "| Snapshots removed | 2 | 0 | 0 | 0 | 2 |\n"
            "| Snapshots changed | 2 | 0 | 0 | 0 | 2 |\n"
            "| **Total** | 15 | 8 | 4 | +4 | 7 |\n"
        )
        self.git("switch", "-q", "main")
        self.assert_report(expected, "--base", "main", "--head", head)
        self.git("switch", "-q", "topic")
        self.write("staged.md", "staged change\n")
        self.git("add", "staged.md")
        self.write("App/Sources/Test.swift", "unstaged change\n")
        self.write(".gitattributes", "")
        self.assert_report(expected)

    def test_framework_rows_partition_app_and_test_counts_independently(self):
        core = "Where/WhereCore"
        ui = "Where/WhereUI"
        self.write(f"{core}/Sources/Deleted.swift", "old\n" * 46)
        self.write(f"{core}/Sources/Moved.swift", "unchanged\n")
        self.write(f"{ui}/Tests/Deleted.swift", "old test\n" * 45)
        base = self.commit()

        self.write(f"{ui}/Sources/Screen.swift", "one\ntwo\nthree\n")
        self.git("mv", f"{core}/Sources/Moved.swift", f"{ui}/Sources/Moved.swift")
        self.git("rm", f"{core}/Sources/Deleted.swift", f"{ui}/Tests/Deleted.swift")
        self.write("Shared/Broadway/BroadwayCore/Sources/Layout.swift", "new\nlayout\n")
        self.write(f"{core}/Tests/Examples.swift", "one\ntwo\nthree\nfour\n")
        self.write(f"{core}/Tests/Fixtures/example.bin", b"\0fixture")
        self.write("Tools/InstallerKit/Fastlane/test/support/actions.rb", "fixture\n")
        self.write(f"{ui}/SnapshotTests/Screen.swift", "first\nsecond\nthird\n")
        self.write(f"{ui}/SnapshotTests/__Snapshots__/Screen.png", b"\0image")
        head = self.commit()
        self.git("switch", "-q", "--detach", base)

        self.assert_report(
            "| Tests | 5 | 8 | 45 | -37 | 1 |\n"
            "| &nbsp;&nbsp;&nbsp;&nbsp;WhereUI | 2 | 3 | 45 | -42 | 0 |\n"
            "| &nbsp;&nbsp;&nbsp;&nbsp;WhereCore | 2 | 4 | 0 | +4 | 1 |\n"
            "| &nbsp;&nbsp;&nbsp;&nbsp;Fastlane | 1 | 1 | 0 | +1 | 0 |\n"
            "| App code | 4 | 5 | 46 | -41 | 0 |\n"
            "| &nbsp;&nbsp;&nbsp;&nbsp;WhereCore | 1 | 0 | 46 | -46 | 0 |\n"
            "| &nbsp;&nbsp;&nbsp;&nbsp;WhereUI | 2 | 3 | 0 | +3 | 0 |\n"
            "| &nbsp;&nbsp;&nbsp;&nbsp;BroadwayCore | 1 | 2 | 0 | +2 | 0 |\n"
            "| Snapshots added | 1 | 0 | 0 | 0 | 1 |\n"
            "| **Total** | 10 | 13 | 91 | -78 | 2 |\n",
            "--base",
            base,
            "--head",
            head,
        )

    def test_only_multi_group_categories_above_fifty_changed_lines_expand(self):
        self.write("Tools/CI/retired.py", "old\n" * 25)
        base = self.commit()
        self.git("rm", "Tools/CI/retired.py")
        self.write("Tools/Reports/new.py", "new\n" * 25)
        self.write("Core/Sources/Model.swift", "model\n" * 51)
        self.write("Core/Tests/Model.swift", "model test\n" * 49)
        self.write("UI/Tests/View.swift", "view test\n")
        self.commit()

        self.assert_report(
            "| App code | 1 | 51 | 0 | +51 | 0 |\n"
            "| Tests | 2 | 50 | 0 | +50 | 0 |\n"
            "| Tooling | 2 | 25 | 25 | 0 | 0 |\n"
            "| **Total** | 5 | 126 | 25 | +101 | 0 |\n",
            "--base",
            base,
        )

        self.write("Tools/Reports/extra.py", "extra\n")
        self.commit()
        self.assert_report(
            "| Tooling | 3 | 26 | 25 | +1 | 0 |\n"
            "| &nbsp;&nbsp;&nbsp;&nbsp;Reports | 2 | 26 | 0 | +26 | 0 |\n"
            "| &nbsp;&nbsp;&nbsp;&nbsp;CI | 1 | 0 | 25 | -25 | 0 |\n"
            "| App code | 1 | 51 | 0 | +51 | 0 |\n"
            "| Tests | 2 | 50 | 0 | +50 | 0 |\n"
            "| **Total** | 6 | 127 | 25 | +102 | 0 |\n",
            "--base",
            base,
        )

    def test_unowned_paths_stay_in_the_table_without_injecting_markdown(self):
        base = self.commit()
        self.write("Workspace.swift", "workspace\n" * 48)
        self.write("Shared/Bad|Name\nRow/Sources/File.swift", "unsafe label\n")
        self.write("Shared/_WhereUI_/Sources/File.swift", "literal underscores\n")
        self.write("Where/WhereUI/Sources/Screen.swift", "screen\n")
        self.write("Where/WhereUI/Tests/Screen.swift", "test\n")
        self.commit()

        self.assert_report(
            "| App code | 4 | 51 | 0 | +51 | 0 |\n"
            "| &nbsp;&nbsp;&nbsp;&nbsp;Other | 2 | 49 | 0 | +49 | 0 |\n"
            "| &nbsp;&nbsp;&nbsp;&nbsp;WhereUI | 1 | 1 | 0 | +1 | 0 |\n"
            "| &nbsp;&nbsp;&nbsp;&nbsp;\\_WhereUI\\_ | 1 | 1 | 0 | +1 | 0 |\n"
            "| Tests | 1 | 1 | 0 | +1 | 0 |\n"
            "| **Total** | 5 | 52 | 0 | +52 | 0 |\n",
            "--base",
            base,
        )

    def test_plan_material_and_saved_revisions_have_separate_rows(self):
        plan = "Plans/Example"
        history = f"{plan}/review/versions"
        self.write(f"{plan}/retired.md", "old plan page\n")
        self.write(f"{history}/old/inventory.json", "old inventory\n")
        self.write(f"{plan}/moved.md", "moving outside the plan\n")
        base = self.commit()

        self.git("mv", f"{plan}/moved.md", "moved.md")
        self.git("rm", f"{plan}/retired.md", f"{history}/old/inventory.json")
        self.write(f"{plan}/README.md", "new plan page\n")
        self.write(f"{plan}/illustrations/diagram.png", b"\0diagram")
        self.write(f"{plan}/review/threads/question.json", "{}\n")
        self.write(f"{history}/new/files/README.md.source", "saved page\n")
        self.write(f"{history}/new/inventory.json", "{}\n")
        self.write(f"{history}/new/changes.md", "why it changed\n")
        self.write("App/Plans/README.md", "outside top-level Plans\n")
        self.commit()

        self.assert_report(
            "| Plan revision history | 4 | 3 | 1 | +2 | 0 |\n"
            "| Plans | 4 | 2 | 1 | +1 | 1 |\n"
            "| Markdown | 2 | 1 | 0 | +1 | 0 |\n"
            "| **Total** | 10 | 6 | 2 | +4 | 1 |\n",
            "--base",
            base,
        )

    def test_tla_models_and_checker_inputs_share_a_row(self):
        model = "App/Specifications/Sync"
        self.write(f"{model}/Old.cfg", "retired case\n")
        self.write("Config/moved.cfg", "same contents\n")
        base = self.commit()

        self.git("mv", "Config/moved.cfg", f"{model}/Moved.cfg")
        self.git("rm", f"{model}/Old.cfg")
        self.write(f"{model}/Sync.tla", "---- MODULE Sync ----\n====\n")
        self.write(f"{model}/Check.cfg", "SPECIFICATION Spec\n")
        self.write(f"{model}/manifest.json", "{}\n")
        self.write(f"{model}/README.md", "Model assumptions\n")
        self.write("Specifications/Where/Sync/manifest.json", "{}\n")
        self.write("Specifications/Where/Sync/Check.cfg", "SPECIFICATION Spec\n")
        self.write("Standalone.tla", "---- MODULE Standalone ----\n====\n")
        self.write("Config/app.cfg", "setting = value\n")
        self.write("Config/manifest.json", "{}\n")
        self.write("Plans/Example/Draft.tla", "draft model\n")
        self.commit()

        self.assert_report(
            "| TLA+ | 8 | 8 | 1 | +7 | 0 |\n"
            "| Plans | 1 | 1 | 0 | +1 | 0 |\n"
            "| Markdown | 1 | 1 | 0 | +1 | 0 |\n"
            "| Configuration | 1 | 1 | 0 | +1 | 0 |\n"
            "| Other | 1 | 1 | 0 | +1 | 0 |\n"
            "| **Total** | 12 | 12 | 1 | +11 | 0 |\n",
            "--base",
            base,
        )

    def test_empty_diff_and_invalid_revision(self):
        self.commit()
        self.assert_report(
            "| **Total** | 0 | 0 | 0 | 0 | 0 |\n",
            "--base",
            "HEAD",
        )
        result = self.run_command("--base=--invalid-ref")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(result.stdout, "")
        self.assertIn("cannot resolve Git ref '--invalid-ref'", result.stderr)

    def test_help_needs_no_git(self):
        bin_directory = self.outside / "bin"
        bin_directory.mkdir()
        (bin_directory / "python3").symlink_to(sys.executable)
        (bin_directory / "dirname").symlink_to(shutil.which("dirname"))
        result = self.run_command(
            "--help", environment={**self.environment, "PATH": str(bin_directory)}
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("--base", result.stdout)
        self.assertEqual(result.stderr, "")

    def assert_report(self, expected, *args):
        result = self.run_command(*args)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stderr, "")
        self.assertEqual(
            result.stdout,
            "| Category | Files | Lines added | Lines deleted | Net lines | Binary files |\n"
            "| --- | ---: | ---: | ---: | ---: | ---: |\n" + expected,
        )
