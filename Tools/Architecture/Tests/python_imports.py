"""Exercise the locked lint command in miniature Git checkouts."""

import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest

from Tools.repository import repository_root


CHECKER = "Tools/Architecture/python_imports.py"
REGIONKIT = "Apple.Apps.Where.RegionKit.Tools"
SIGNING_COMMANDS = ("signing_command", "signing_lane", "signing_state")
SIGNING = ("circleci_archive", "signing_profiles", "signing_project", *SIGNING_COMMANDS)
PUBLICATION = (
    "installer_setup",
    "installer_setup_credentials",
    "installer_setup_pr",
    "installer_distribution",
    "publication",
    "github_releases",
    "installer_update_feed",
    "catalog_writer",
    "github_catalog",
    "git_history",
)
SHARED_SUITES = (
    "Tools/Tests/test_circleci_pipeline.py",
    "Tools/Flyover/Tests/test_flyover_distribution.py",
)


class PythonImportTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="import rules ")
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        # Even in another working directory, Git can still use the caller's
        # index. Keep both the mutations and the lint inventory in this repo.
        self.env = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}
        self.env["COLUMNS"] = "160"  # Keep long package names on one line.
        self.git("init", "-q")
        checkout = repository_root(__file__)
        for path in (
            "package.json",
            ".importlinter",
            "Tools/repository.py",
            CHECKER,
            CHECKER + ".lock",
        ):
            target = self.root / path
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(checkout / path, target)
        # Import Linter must find the named endpoints even in a clean miniature repo.
        for module in (
            "installer_update_site",
            "github_api",
            "circleci_distribution",
            *SIGNING,
            *PUBLICATION,
        ):
            self.write_installer_module(module)
        for path in SHARED_SUITES:
            self.write(path)
        self.write("Tools/SubwayMosaic/site.py")
        for module in (
            "render",
            "pages",
            "releases",
            "distribution",
            "retention",
            "preview",
            "site",
            "cli",
            "apps",
            "export",
            "publication",
        ):
            self.write(f"Tools/Flyover/flyover_{module}.py")
        self.write("Tools/Flyover/record.py")
        self.write("Tools/Apple/xcode.py")
        self.write("Tools/Web/astro_site.py")
        self.write("Tools/Web/site_files.py")
        self.write("Tools/Pages/assembly.py", "import Tools.Web.site_files")
        self.write(
            "Tools/Pages/stage.py",
            "import Tools.InstallerKit.installer_update_site\n"
            "import Tools.SubwayMosaic.site\n"
            "import Tools.Flyover.flyover_render\n"
            "import Tools.Pages.assembly\n",
        )
        self.write(
            "Apple/Shared/CreditKit/Tools/attribution/__init__.py",
            "from ._report import check_report",
        )
        self.write(
            "Apple/Shared/CreditKit/Tools/attribution/_report.py",
            "def check_report(): pass",
        )
        self.write(
            "Apple/Shared/CreditKit/Tools/command.py",
            "from .attribution import check_report",
        )
        self.write(
            "Apple/Apps/Where/Tools/backup/__init__.py",
            "from ._migration import convert",
        )
        self.write("Apple/Apps/Where/Tools/backup/_migration.py", "def convert(): pass")
        self.write(
            "Apple/Apps/Where/Tools/upgrade_backup.py", "from .backup import convert"
        )
        self.write("Apple/Apps/Where/Tools/audiences.py")
        for command in ("install", "icons"):
            self.write(
                f"Apple/Apps/Where/Tools/{command}.py",
                "from .audiences import read_audiences",
            )
        self.write("Tools/InstallerKit/ipa/__init__.py")
        self.write("Tools/InstallerKit/ipa/_reader.py")

        for module in (
            "__init__",
            "command",
            "installer",
            "release_format",
            "tiny_wkb",
            "bundle.__init__",
            "bundle._catalog",
            "gis.__init__",
            "gis.europe",
            "gis.north_america",
            "gis.statcan_topology",
            "Tests.__init__",
        ):
            self.write_region_module(module)

    def write_region_module(self, name, source=""):
        path = f"{REGIONKIT}.{name}".replace(".", "/") + ".py"
        return self.write(path, source)

    def git(self, *args):
        subprocess.run(["git", *args], cwd=self.root, env=self.env, check=True)

    def write(self, path, source=""):
        target = self.root / path
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(source)
        return target

    def write_installer_module(self, name, *dependencies):
        return self.write(
            f"Tools/InstallerKit/{name}.py",
            "".join(f"import Tools.InstallerKit.{dep}\n" for dep in dependencies),
        )

    def lint(self, *, failure=None):
        result = subprocess.run(
            ["npm", "run", "--silent", "lint:imports"],
            cwd=self.root,
            env=self.env,
            text=True,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
        )
        if failure is None:
            self.assertEqual(result.returncode, 0, result.stdout)
        else:
            self.assertNotEqual(result.returncode, 0, result.stdout)
            self.assertIn(failure, result.stdout)
        return result.stdout

    def test_launchers_and_installer_helpers_must_keep_one_direction_at_any_depth(self):
        for depth in (0, 12):
            with self.subTest(depth=depth):
                package = "Tools" + ".sub" * depth
                base = package.replace(".", "/")
                self.write(f"{base}/InstallerKit/Examples/site.py")
                launcher = self.write(f"{base}/Tests/Fixtures/launcher.py")
                helper = self.write(f"{base}/InstallerKit/Tests/helper.py")
                forward = f"import {package}.InstallerKit.Examples.site"
                launcher.write_text(forward)
                self.lint()

                # The imports go through different files. Only the packages cycle.
                helper.write_text(f"import {package}.Tests.Fixtures.launcher")
                report = self.lint(failure=f"No cycles are allowed in {package}.")
                self.assertIn(".InstallerKit", report)
                self.assertIn(".Tests", report)

                launcher.write_text("")
                self.lint()

    def test_implementation_cannot_import_its_own_public_reexport(self):
        self.write("Tools/Reader/__init__.py", "from ._ipa import read")
        implementation = self.write("Tools/Reader/_ipa.py", "def read(): pass")
        self.lint()
        implementation.write_text("from Tools.Reader import read")
        report = self.lint(failure="Python module cycle:")
        self.assertIn("Tools.Reader._ipa", report)
        implementation.write_text("def read(): pass")
        self.lint()

    def test_callers_use_the_public_ipa_import_even_in_dormant_code_and_tests(self):
        self.write("Tools/InstallerKit/ipa/_parts.py")
        self.write("Tools/InstallerKit/ipa/_reader.py", "from . import _parts")
        self.write(
            "Tools/InstallerKit/ipa/__init__.py", "from ._reader import open_for_run"
        )
        callers = {
            "Tools/InstallerKit/circleci_distribution.py": "",
            "Tools/InstallerKit/Tests/test_new.py": "",
            "Tools/Other/helper.py": "def unused():\n    ",
        }
        for path, prefix in callers.items():
            self.write(path, prefix + "from Tools.InstallerKit.ipa import open_for_run")
        self.lint()
        for path, prefix in callers.items():
            self.write(
                path, prefix + "from Tools.InstallerKit.ipa._reader import open_for_run"
            )
        report = self.lint(failure="Callers must use the public IPA reader BROKEN")
        self.assertIn("Tools.InstallerKit.ipa._reader", report)
        for path in callers:
            self.assertIn(path.removesuffix(".py").replace("/", "."), report)

    def test_ipa_reader_imports_only_itself_and_the_standard_library(self):
        self.write("Tools/InstallerKit/Catalog/src/installer_catalog/catalog.py")
        for source, dependency in (
            ("__init__", "installer_catalog"),
            ("_reader", "Tools.InstallerKit.Catalog.src.installer_catalog.catalog"),
            ("_reader", "Tools.repository"),
            ("_new", "unexpected_dependency"),
        ):
            with self.subTest(source=source, dependency=dependency):
                module = self.write(
                    f"Tools/InstallerKit/ipa/{source}.py", f"import {dependency}"
                )
                owner = "Tools.InstallerKit.ipa" + (
                    "" if source == "__init__" else "." + source
                )
                self.lint(failure=f"{owner} -> {dependency}")
                module.write_text("import plistlib")
        self.lint()

    def test_apple_product_imports_stay_behind_their_public_interfaces(self):
        api = "Apple.Shared.CreditKit.Tools.attribution"
        caller = self.write(
            "Apple/Shared/CreditKit/Tools/Tests/test_config.py",
            f"from {api} import check_report",
        )
        self.lint()
        caller.write_text(f"from {api}._report import check_report")
        self.lint(failure="Use the public attribution API BROKEN")
        caller.write_text(
            "from Apple.Shared.CreditKit.Tools.command import check_report"
        )
        self.lint(
            failure="Launch Apple product commands through their public scripts BROKEN"
        )
        caller.write_text("")
        self.write("Tools/Tests/test_report.py", f"from {api} import check_report")
        self.lint(failure="Repository tools must not import Apple products BROKEN")

    def test_where_callers_use_the_backup_package(self):
        caller = self.write(
            "Apple/Apps/Where/Tools/Tests/check.py", "from ..backup import convert"
        )
        self.lint()
        caller.write_text("from ..backup._migration import convert")
        self.lint(failure="Use the public Where backup API BROKEN")
        caller.write_text("from ..upgrade_backup import convert")
        self.lint(
            failure="Launch Apple product commands through their public scripts BROKEN"
        )

    def test_where_callers_use_the_project_reader_directly(self):
        caller = self.write(
            "Apple/Apps/Where/Tools/Tests/example.py",
            "from ..audiences import read_audiences",
        )
        self.lint()
        for command in ("install", "icons"):
            with self.subTest(command=command):
                caller.write_text(f"from ..{command} import read_audiences")
                self.lint(
                    failure="Launch Apple product commands through their public scripts BROKEN"
                )

    def test_new_app_participates_in_both_cycle_checks(self):
        owner = "Apple/Apps/Fourth/Tools"
        self.write(f"{owner}/first/command.py", "from ..second import reader")
        self.write(f"{owner}/first/reader.py")
        reader = self.write(f"{owner}/second/reader.py", "import Tools.repository")
        self.lint()
        reader.write_text("from ..first import command")
        self.assertIn(
            "Apple.Apps.Fourth.Tools", self.lint(failure="Python module cycle:")
        )
        reader.write_text("from ..first import reader")
        self.lint(failure="No cycles are allowed in Apple.Apps.Fourth.Tools.")

    def test_regionkit_sources_cannot_disappear_or_import_their_public_reexport(self):
        path = self.write_region_module("Tests.Commands.test_build")
        self.lint(failure=f"missing from import graph:\n{path.relative_to(self.root)}")
        self.write_region_module("Tests.Commands.__init__")
        self.write_region_module("bundle.__init__", "from ._catalog import build")
        helper = self.write_region_module("bundle._catalog", "from .. import tiny_wkb")
        self.lint()
        helper.write_text("from ..bundle import build")
        self.lint(failure="Python module cycle:")

    def test_regionkit_sibling_packages_cannot_cycle_through_different_files(self):
        for package in ("first", "second"):
            self.write_region_module(f"bundle.{package}.__init__")
            self.write_region_module(f"bundle.{package}.reader")
        self.write_region_module("bundle.first.writer", "from ..second import reader")
        self.lint()
        self.write_region_module("bundle.second.writer", "from ..first import reader")
        self.lint(failure=f"No cycles are allowed in {REGIONKIT}.bundle.")

    def test_regionkit_callers_use_the_public_bundle_including_tests(self):
        test = self.write_region_module(
            "Tests.test_new", f"from {REGIONKIT}.bundle import build"
        )
        self.lint()
        test.write_text(f"from {REGIONKIT}.bundle._catalog import build")
        self.lint(failure="Callers must use the public RegionKit bundle BROKEN")

    def test_regionkit_owners_keep_offline_operations_independent_of_conversion(self):
        self.write_region_module("bundle.__init__", "from . import _new")
        self.write_region_module(
            "gis.europe", "def fetch():\n    import pyarrow.parquet"
        )
        for name, source in (
            ("bundle._new", "from .. import installer"),
            ("bundle._new", "from ..gis import europe"),
            ("bundle._new", "import shapely"),
            ("installer", "from .gis import north_america"),
            ("installer", "import release_format"),
            ("command", "import numpy"),
            ("tiny_wkb", "from . import release_format"),
            ("gis.north_america", "import pyarrow"),
            ("gis.geometry", "from ..Tests import fixtures"),
        ):
            with self.subTest(name=name, source=source):
                module = self.write_region_module(name, source)
                self.lint(failure=f"Disallowed RegionKit import: {REGIONKIT}.{name} ->")
                module.write_text("import pathlib")
        self.lint()
        self.write_region_module("unassigned")
        self.lint(failure=f"Unassigned RegionKit module: {REGIONKIT}.unassigned")

    def test_europe_cannot_reach_north_america_through_shared_gis_code(self):
        marker = self.write_region_module("gis.__init__", "from . import north_america")
        self.lint(failure="Keep the RegionKit GIS initializer free of imports")
        marker.write_text("")
        self.write_region_module("gis.europe", "from . import geometry")
        self.write_region_module("gis.geometry", "from . import north_america")
        self.lint(
            failure="European conversion must work without North American sources BROKEN"
        )

    def test_the_regionkit_command_is_only_an_import_for_tests(self):
        self.write_region_module("Tests.test_entry", f"from {REGIONKIT} import command")
        self.lint()
        self.write("Tools/helper.py", f"import {REGIONKIT}.command")
        self.lint(failure="Only RegionKit tests may import the executable BROKEN")

    def test_signing_and_download_cannot_reach_setup_or_publication_through_a_helper(
        self,
    ):
        callers = (
            "circleci_archive",
            "circleci_distribution",
            "signing_project",
            "signing_lane",
            "signing_state",
        )
        for command in callers:
            self.write_installer_module(command, "archive_request")
        self.write_installer_module("archive_request", "ipa")
        self.lint()
        self.write_installer_module("archive_request", *PUBLICATION)
        report = self.lint(
            failure="Signing and download must not load setup or publication tools BROKEN"
        )
        for name in (*callers, "archive_request", *PUBLICATION):
            self.assertIn(f"Tools.InstallerKit.{name}", report)

    def test_project_check_cannot_reach_back_into_signing_commands(self):
        self.write_installer_module(
            "signing_command", "installer_setup", "signing_lane"
        )
        self.write_installer_module("installer_setup", "signing_lane")
        self.write_installer_module("signing_project", "project_helper")
        self.write_installer_module("project_helper", "signing_profiles")
        self.lint()
        self.write_installer_module("project_helper", *SIGNING_COMMANDS)
        report = self.lint(
            failure="The project checker called by Fastlane must not load the signing commands BROKEN"
        )
        for name in ("signing_project", "project_helper", *SIGNING_COMMANDS):
            self.assertIn(f"Tools.InstallerKit.{name}", report)

    def test_download_cannot_reach_signing_tools(self):
        self.write_installer_module("circleci_archive", "signing_profiles")
        self.write_installer_module("circleci_distribution", "archive_request")
        self.write_installer_module("archive_request", "ipa")
        self.lint()
        self.write_installer_module("archive_request", *SIGNING)
        report = self.lint(failure="Download must not load signing tools BROKEN")
        for name in ("circleci_distribution", "archive_request", *SIGNING):
            self.assertIn(f"Tools.InstallerKit.{name}", report)

    def test_preview_cannot_load_the_exporter_through_a_helper(self):
        self.write(
            "Tools/Flyover/flyover_preview.py", "import Tools.Flyover.flyover_site"
        )
        self.write("Tools/Flyover/flyover_site.py", "import Tools.Web.astro_site")
        self.lint()
        self.write(
            "Tools/Web/astro_site.py",
            "def serve():\n    import Tools.Flyover.flyover_export",
        )
        report = self.lint(
            failure="Flyover previews must work without recording and publication BROKEN"
        )
        self.assertIn("Tools.Web.astro_site", report)
        self.assertIn("Tools.Flyover.flyover_export", report)

    def test_only_local_catalog_preparation_can_reach_the_site_build(self):
        self.write_installer_module("installer_update_site", "installer_site_data")
        self.write_installer_module("catalog_snapshot")
        data = self.write_installer_module("installer_site_data", "catalog_snapshot")
        self.lint()
        self.write("Tools/Pages/stage.py", "import Tools.Pages.input")
        self.write("Tools/Pages/input.py", "import Tools.Flyover.flyover_releases")
        data.write_text(
            "def unused():\n"
            "    import Tools.InstallerKit.github_catalog\n"
            "    import Tools.InstallerKit.installer_update_feed\n"
            "    import Tools.InstallerKit.installer_distribution\n"
        )
        report = self.lint(
            failure="Offline Pages builds must not load GitHub clients or publication commands BROKEN"
        )
        self.assertIn("Tools.Pages.stage", report)
        self.assertIn("Tools.Flyover.flyover_releases", report)
        for name in (
            "installer_update_site",
            "installer_site_data",
            "github_catalog",
            "installer_update_feed",
            "installer_distribution",
        ):
            self.assertIn(f"Tools.InstallerKit.{name}", report)

    def test_assembler_can_read_files_without_loading_a_builder(self):
        self.lint()
        dependencies = (
            "Tools.InstallerKit.installer_update_site",
            "Tools.SubwayMosaic.site",
            "Tools.Flyover.flyover_render",
            "Tools.Web.astro_site",
        )
        self.write(
            "Tools/Web/site_files.py",
            "".join(f"import {name}\n" for name in dependencies),
        )
        report = self.lint(
            failure="The Pages assembler must run without product or build code BROKEN"
        )
        for module in ("Tools.Pages.assembly", "Tools.Web.site_files", *dependencies):
            self.assertIn(module, report)

    def test_builders_cannot_load_one_another_through_a_helper(self):
        for source, target in (
            ("InstallerKit.installer_update_site", "SubwayMosaic.site"),
            ("SubwayMosaic.site", "InstallerKit.installer_update_site"),
            ("Flyover.flyover_render", "InstallerKit.installer_update_site"),
        ):
            with self.subTest(source=source):
                launcher = self.write(
                    f"Tools/{source.replace('.', '/')}.py", "import Tools.Web.helper"
                )
                self.write("Tools/Web/helper.py", f"import Tools.{target}")
                report = self.lint(
                    failure="InstallerKit, Flyover and Station Type must build independently BROKEN"
                )
                self.assertIn(f"Tools.{source}", report)
                self.assertIn(f"Tools.{target}", report)
                launcher.write_text("")

    def test_shared_suites_cannot_reach_installerkit_through_a_fixture(self):
        for path in SHARED_SUITES:
            self.write(path, "import Tools.Testing.fixture")
        fixture = self.write("Tools/Testing/fixture.py")
        self.lint()
        fixture.write_text("import Tools.InstallerKit.circleci_archive")
        report = self.lint(
            failure="Shared pipeline tests must run without InstallerKit BROKEN"
        )
        self.assertIn("Tools.Testing.fixture", report)
        for path in SHARED_SUITES:
            self.assertIn(path.removesuffix(".py").replace("/", "."), report)

    def test_self_import(self):
        module = self.write("Tools/loop.py", "import Tools.loop")
        self.lint(failure="Tools.loop -> Tools.loop")
        module.write_text("")
        self.lint()

    def test_cycle_report_follows_imports(self):
        self.write("Tools/a.py", "import Tools.b")
        self.write("Tools/b.py", "import Tools.c")
        third = self.write("Tools/c.py", "import Tools.a")
        report = self.lint(failure="Python module cycle:")
        self.assertIn(
            report.split("Python module cycle: ")[1].splitlines()[0],
            (
                "Tools.a -> Tools.b -> Tools.c -> Tools.a",
                "Tools.b -> Tools.c -> Tools.a -> Tools.b",
                "Tools.c -> Tools.a -> Tools.b -> Tools.c",
            ),
        )
        third.write_text("")
        self.lint()

    def test_regular_package_can_hide_tracked_and_untracked_sources(self):
        marker = self.write("Tools/Owner/__init__.py")
        path = "Tools/Owner/Tests/hidden.py"
        self.write(path)
        self.lint(failure=f"missing from import graph:\n{path}")
        self.git("add", path)
        self.lint(failure=f"missing from import graph:\n{path}")
        marker.unlink()
        self.lint()

    def test_namespace_cannot_stand_in_for_a_skipped_dotted_filename(self):
        self.write("Tools/Owner/Tests/helper.py")
        dotted = self.write("Tools/Owner.Tests.py")
        self.lint(failure="Ambiguous Python module path: Tools/Owner.Tests.py")
        dotted.rename(self.root / "Tools/owner_tests.py")
        self.lint()

    def test_missing_tracked_source_requires_staging_the_deletion(self):
        path = "Tools/old.py"
        source = self.write(path)
        self.git("add", path)
        source.unlink()
        self.lint(failure=f"Missing or linked Python source: {path}")
        self.git("add", "-u", path)
        self.lint()

    def test_module_and_package_with_the_same_name(self):
        self.write("Tools/reader.py")
        marker = self.write("Tools/reader/__init__.py")
        report = self.lint(failure="Duplicate module Tools.reader")
        self.assertIn("Tools/reader.py", report)
        self.assertIn("Tools/reader/__init__.py", report)
        marker.unlink()
        self.lint()

    def test_empty_inventory(self):
        ignore = self.write(".gitignore", "*.py")
        self.lint(failure="No Python sources found under Tools")
        ignore.unlink()
        self.lint()

    def test_lint_rejects_missing_and_outdated_locks_without_writing_them(self):
        lock = self.root / (CHECKER + ".lock")
        original = lock.read_bytes()
        lock.unlink()
        self.lint(failure="Unable to find lockfile")
        self.assertFalse(lock.exists())
        lock.write_bytes(original)

        script = self.root / CHECKER
        source = script.read_text()
        script.write_text(
            re.sub(r"(?m)^# dependencies = .*$", "# dependencies = []", source)
        )
        self.lint(failure="needs to be updated")
        self.assertEqual(lock.read_bytes(), original)
        script.write_text(source)
        self.lint()
