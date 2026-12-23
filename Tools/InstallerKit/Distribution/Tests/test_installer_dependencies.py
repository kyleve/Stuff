"""Signed app selection uses trusted manifests and both ends of the release history."""

from contextlib import ExitStack, redirect_stderr
import io
import json
import os
from pathlib import Path
import sys
import subprocess
import tempfile
import unittest
from unittest.mock import patch

from Tools.Tests.Support.git_repository import GitRepository
from Tools.Tests.Support.native_manifests import APP, CONFIG, OUTPUT, STAMP, manifests
from Tools.InstallerKit.Distribution.Sources import installer_dependencies as selection
from Tools.InstallerKit.Distribution.Sources import (
    installer_distribution as distribution,
)
from Tools.InstallerKit.Registry.Sources.installer_apps import load_apps
from Tools.InstallerKit.Distribution.Sources.installer_update_feed import (
    GitHubUpdateFeed,
)
from Tools.InstallerKit.Website.Fixtures.installer_update_fixtures import (
    FEED_URL,
    REPO,
    catalog,
)
from Tools.repository import repository_root


class ArchiveDependenciesTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        temp = tempfile.TemporaryDirectory(prefix="installer graph ü ")
        cls.addClassCleanup(temp.cleanup)
        cls.root = Path(temp.name)
        cls.repo = repo = GitRepository(cls.root)

        def target(name):
            return {
                "name": name,
                "environment_key": f"TUIST_{name.upper()}_ADHOC_APP_PROFILE",
            }

        apps = []
        for name, extensions in (("One", ["Widget"]), ("Two", []), ("Unmerged", [])):
            apps.append(
                {
                    "id": name.lower(),
                    "name": name,
                    "bundleIdentifier": "com.example." + name,
                    "sourceDirectory": f"Apple/Apps/{name}/Sources",
                    "optionalSource": name == "Unmerged",
                    "signing": {
                        "host": target(name),
                        "extensions": [target(extension) for extension in extensions],
                    },
                }
            )
        repo.write(".github/installer-apps.json", json.dumps(apps))
        repo.write("Package.swift", "// trusted main")
        repo.write(
            "Apps/Project.swift",
            """
            .target(name: "One", sources: .paths(["//Apple/Apps/One/Sources/**"]))
            .target(name: "Widget", sources: .paths(["//Widget/Sources/**"]),
                    resources: [.glob(pattern: "//Web/Flyover/src/Images/**")],
                    dependencies: [.external(name: "Feature")])
            .target(name: "Two", sources: .paths(["//Apple/Apps/Two/Sources/**"]),
                    dependencies: [.external(name: "Core")])
        """,
        )
        repo.write(
            "Tests/Project.swift",
            "\n".join(
                f'.target(name: "Unit{i}Tests", sources: .paths(["//Unit{i}/Tests/**"]))'
                for i in range(15)
            ),
        )
        repo.write("Plans/Guide.md", "Guide")
        cls.regular = repo.commit()
        (cls.root / "Plans/Guide.md").chmod(0o755)
        repo.write("Apple/Apps/One/Sources/Old.swift", "old source")
        cls.released = repo.commit()
        (cls.root / "Apple/Apps/One/Sources/Old.swift").rename(
            cls.root / "Plans/Old.swift"
        )
        cls.before = repo.commit()
        cls.diverged = repo.git(
            "commit-tree", "HEAD^{tree}", "-p", "HEAD", "-m", "another tip"
        )
        repo.write("Web/SubwayMosaic/src/editor.ts", "Web only")
        cls.head = repo.commit()

    def setUp(self):
        self.plan = selection.ArchiveDependencies(self.root, self.head)
        self.package = {
            "dependencies": [
                {
                    "sourceControl": [
                        {"identity": "remote", "location": {"remote": ["url"]}}
                    ]
                }
            ],
            "products": [
                {"name": "Feature", "targets": ["FeatureImplementation"]},
                {"name": "Core", "targets": ["Core"]},
            ],
            "targets": [
                {"name": "Core", "path": "Shared/Core"},
                {
                    "name": "FeatureImplementation",
                    "path": "Shared/Feature",
                    "dependencies": [
                        {"target": ["Core"]},
                        {"product": ["Library", "Remote"]},
                    ],
                },
            ],
        }
        stack = ExitStack()
        self.addCleanup(stack.close)
        self.read = stack.enter_context(
            patch.object(selection, "read_package", return_value=self.package)
        )
        self.errors = stack.enter_context(redirect_stderr(io.StringIO()))

    def test_move_out_of_one_app_before_web_push_requires_the_unpublished_build(self):
        self.assertFalse(self.plan.unaffected("one", self.before, self.released))
        self.assertTrue(self.plan.unaffected("two", self.before, self.released))
        self.assertTrue(self.plan.unaffected("one", self.before, self.before))
        self.assertFalse(self.plan.unaffected("one", self.released, self.before))
        self.read.assert_called_once_with(self.root.resolve(), timeout=45)

    def test_archive_planning_works_without_local_or_hosted_test_routing(self):
        # A previous test may have imported the selectors already. Start a clean
        # interpreter and block routing before importing the real archive planner.
        probe = """
import json
from pathlib import Path
import sys
from unittest.mock import patch

sys.modules.update({
    "Tools.Testing.Sources.test_selection": None,
    "Tools.Testing.Selection": None,
    "Tools.CI.Sources.ci_routing": None,
    "Tools.CI.Sources.ci_changes": None,
})
from Tools.InstallerKit.Distribution.Sources import installer_dependencies

root, head, before, released = sys.argv[1:]
with patch.object(installer_dependencies, "read_package", return_value=json.load(sys.stdin)):
    plan = installer_dependencies.ArchiveDependencies(Path(root), head)
    print(json.dumps([plan.unaffected(app, before, released) for app in ("one", "two")]))
"""
        result = subprocess.run(
            [
                sys.executable,
                "-B",
                "-c",
                probe,
                self.root,
                self.head,
                self.before,
                self.released,
            ],
            input=json.dumps(self.package),
            text=True,
            capture_output=True,
            cwd=repository_root(__file__),
            env={"PATH": os.environ["PATH"]},
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(json.loads(result.stdout), [False, True])

    def test_private_website_case_does_not_publish_or_hide_an_earlier_app_edit(self):
        repo = self.repo.copy_for(self)
        repo.write(
            "Tools/InstallerKit/Website/Tests/test_installer_update_site.py",
            "# new assertion",
        )
        plan = selection.ArchiveDependencies(repo.root, repo.commit())
        for app in ("one", "two"):
            self.assertTrue(plan.unaffected(app, self.head, self.head))
        self.assertFalse(plan.unaffected("one", self.head, self.released))
        self.assertTrue(plan.unaffected("two", self.head, self.released))

    def test_release_gate_passes_only_the_unpublished_app_to_the_matrix(self):
        apps = load_apps(self.root / selection.APPS)
        source = [apps["one"], apps["two"]]
        feed = {"schemaVersion": 3, "apps": []}
        for app in source:
            entry = catalog(app.id, app.name, app.bundle_identifier)["apps"][0]
            entry["channels"][0]["releases"][0]["sha"] = self.released
            feed["apps"].append(entry)
        event = {"before": self.before, "after": self.head, "forced": False}
        with (
            patch.dict(os.environ, GH_TOKEN="fixture", INSTALLER_FEED_URL=FEED_URL),
            patch.object(distribution, "repository_root", return_value=self.root),
            patch.object(GitHubUpdateFeed, "load", return_value=(feed, "version")),
        ):
            selected = distribution.affected_apps(source, event, REPO, self.head)
        self.assertEqual(selected, [apps["one"]])
        self.read.assert_called_once()

    def test_invalid_history_empty_range_and_executable_mode_prevent_skips(self):
        for base in ("origin/main", "b" * 40, self.head, self.diverged, self.regular):
            with self.subTest(base=base):
                self.assertFalse(self.plan.unaffected("two", self.before, base))
        self.read.assert_not_called()

    def test_wrong_checkout_or_dirty_manifest_is_never_evaluated(self):
        stale = selection.ArchiveDependencies(self.root, self.before)
        self.assertFalse(stale.unaffected("two", self.released, self.released))
        repo = self.repo.copy_for(self)
        repo.write("Package.swift", "// local edit")
        dirty = selection.ArchiveDependencies(repo.root, self.head)
        self.assertFalse(dirty.unaffected("two", self.before, self.before))
        self.read.assert_not_called()

    def test_archive_ignores_local_package_checkouts_but_rejects_dirty_attribution(
        self,
    ):
        repo = self.repo.copy_for(self)
        repo.write(".gitignore", ".build/\n")
        config = "Apple/Apps/One/attribution-sources.json"
        repo.write(config, json.dumps({"output": "Apple/Apps/One/Report.json"}))
        base = repo.commit()
        repo.write("Web/SubwayMosaic/src/editor.ts", "new")
        head = repo.commit()
        repo.write(".build/checkouts/Local/attribution-sources.json", "not a report")
        repo.git("init", ".build/checkouts/Local")
        repo.write("Untracked/attribution-sources.json", "not a report")
        self.assertTrue(
            selection.ArchiveDependencies(repo.root, head).unaffected("one", base, base)
        )
        repo.write(config, json.dumps({"output": "Apple/Apps/One/Changed.json"}))
        self.assertFalse(
            selection.ArchiveDependencies(repo.root, head).unaffected("one", base, base)
        )

    def test_linked_manifest_in_a_clean_checkout_is_never_evaluated(self):
        repo = self.repo.copy_for(self)
        manifest = repo.root / "Package.swift"
        manifest.rename(repo.root / "redirected.swift")
        manifest.symlink_to("redirected.swift")
        before = repo.commit()
        repo.write("README.md", "another change")
        plan = selection.ArchiveDependencies(repo.root, repo.commit())
        self.assertFalse(plan.unaffected("two", before, before))
        self.read.assert_not_called()

    def test_only_a_pinned_direct_tuist_dependency_can_end_an_app_edge(self):
        repo = self.repo.copy_for(self)
        project = repo.root / "Apps/Project.swift"
        project.write_text(
            project.read_text().replace('name: "Feature"', 'name: "Updater"')
        )
        repo.write("Tuist/Package.swift", "// declared external")
        url = "https://example.com/Updater.git"
        pin = dict(
            identity="updater",
            location=url,
            kind="remoteSourceControl",
            state={"revision": "a" * 40},
        )
        repo.write("Tuist/Package.resolved", json.dumps({"pins": [pin]}))
        base = repo.commit()
        repo.write("Web/SubwayMosaic/src/editor.ts", "changed")
        head = repo.commit()
        local = {"fileSystem": [{"path": str(repo.root.resolve())}]}
        direct = {
            "sourceControl": [
                {"identity": "updater", "location": {"remote": [{"urlString": url}]}}
            ]
        }
        for others, expected in [
            ([direct], True),
            ([], False),
            ([direct, {"fileSystem": [{"path": "/unmodeled"}]}], False),
        ]:
            manifest = dict(products=[], targets=[], dependencies=[local, *others])
            self.read.side_effect = [self.package, manifest]
            plan = selection.ArchiveDependencies(repo.root, head)
            self.assertEqual(plan.unaffected("one", base, base), expected)
        self.read.reset_mock()
        repo.write("Tuist/Package.swift", "// uncommitted change")
        self.assertFalse(
            selection.ArchiveDependencies(repo.root, head).unaffected("one", base, base)
        )
        self.read.assert_not_called()

    def test_unknown_registration_target_or_dependency_keeps_archive(self):
        self.package["dependencies"] = []
        for app in ("missing", "unmerged", "one"):
            with self.subTest(app=app):
                self.assertFalse(self.plan.unaffected(app, self.before, self.before))
        self.assertTrue(self.plan.unaffected("two", self.before, self.before))

    def test_graph_failure_keeps_build_without_printing_process_output(self):
        self.read.side_effect = subprocess.CalledProcessError(1, "private command")
        self.assertFalse(self.plan.unaffected("one", self.before, self.before))
        self.assertIn("Keeping the archive", self.errors.getvalue())
        self.assertNotIn("private", self.errors.getvalue())

    def test_stuck_manifest_keeps_all_archives_without_retrying_for_each_app(self):
        self.read.side_effect = subprocess.TimeoutExpired("private command", 45)
        for app in ("one", "two"):
            self.assertFalse(self.plan.unaffected(app, self.before, self.before))
        self.read.assert_called_once()
        self.assertNotIn("private", self.errors.getvalue())

    def test_every_signed_target_and_transitive_dependency_precedes_web_shortcuts(self):
        for path, skipped in (
            ("Widget/Sources/App.swift", {"two"}),
            ("Web/Flyover/src/Images/icon.png", {"two"}),
            ("Shared/Feature/Style.swift", {"two"}),
            ("Shared/Core/Library.swift", set()),
            ("Apple/Apps/Two/Sources/App.swift", {"one"}),
            ("Web/Flyover/src/main.ts", {"one", "two"}),
            ("Web/InstallerKit/src/help.md", {"one", "two"}),
            ("Tools/Reports/Sources/ci_cost.py", {"one", "two"}),
            ("Tools/InstallerKit/Tests/test_installer_update_site.py", {"one", "two"}),
            (
                "Tools/InstallerKit/Website/Tests/test_installer_update_site.py",
                {"one", "two"},
            ),
            ("Tools/InstallerKit/Website/Tests/unknown.json", set()),
            ("Unit1/Tests/Suite.swift", {"one", "two"}),
            ("Apps/Project.swift", set()),
            ("Package.resolved", set()),
            (".github/installer-apps.json", set()),
            ("Web/SubwayMosaic/src/.ciconfig", set()),
            ("Tools/InstallerKit/Distribution/Sources/stamp-installer-info.sh", set()),
            ("Tools/InstallerKit/Catalog/Sources/installer_catalog.py", set()),
            ("Tools/InstallerKit/Catalog/Sources/installer_installation.py", set()),
            (
                "Tools/InstallerKit/Website/Sources/installer_site_data.py",
                {"one", "two"},
            ),
            ("Unknown/Directory.swift", set()),
        ):
            diff = ({path: True}, {"merge_base": self.before}, "")
            with (
                self.subTest(path=path),
                patch.object(selection, "git_changes", return_value=diff),
            ):
                self.assertEqual(
                    skipped,
                    {
                        app
                        for app in ("one", "two")
                        if self.plan.unaffected(app, self.before, self.before)
                    },
                )


class NativeGraphTests(unittest.TestCase):
    def test_one_trusted_graph_serves_every_archive_and_both_comparisons(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        root = Path(temporary.name)
        repo = GitRepository(root)
        apps = [
            {
                "id": name.lower(),
                "name": name,
                "bundleIdentifier": f"com.stuff.{name.lower()}",
                "signing": {
                    "host": {
                        "name": name,
                        "environment_key": f"TUIST_{name.upper()}_PROFILE",
                    }
                },
            }
            for name in ("Fourth", "MrReview")
        ]
        package, tests = manifests()
        package["dependencies"] = []
        repo.write(".github/installer-apps.json", json.dumps(apps))
        repo.write("Package.swift", "// trusted checkout")
        repo.write("Tests/Project.swift", tests)
        repo.write("Apps/Project.swift", APP)
        repo.write(CONFIG, json.dumps({"output": OUTPUT}))
        repo.write(STAMP, "#!/bin/bash")
        (root / STAMP).chmod(0o755)

        released = repo.commit()
        for index, (path, skipped) in enumerate(
            (
                (STAMP, {"mrreview"}),
                (CONFIG, {"mrreview"}),
                ("Apple/Apps/Fourth/Viewer/Sources/Tool.swift", {"mrreview", "fourth"}),
                ("Shared/Core/Sources/Core.swift", set()),
                ("Apple/Apps/Fourth/App/Scripts/new.sh", set()),
            )
        ):
            with self.subTest(path=path):
                if path == CONFIG:
                    repo.write(path, json.dumps({"output": OUTPUT, "sources": []}))
                else:
                    repo.write(path, "new")
                # The first push never shipped. Looking only at the second
                # push would treat the pending app change as already released.
                before = repo.commit()
                repo.write("Web/SubwayMosaic/src/editor.ts", str(index))
                head = repo.commit()
                archives = selection.ArchiveDependencies(root, head)
                with patch.object(
                    selection, "read_package", return_value=package
                ) as read:
                    self.assertEqual(
                        skipped,
                        {
                            app["id"]
                            for app in apps
                            if archives.unaffected(app["id"], before, released)
                        },
                    )
                    read.assert_called_once_with(root.resolve(), timeout=45)
                released = head
