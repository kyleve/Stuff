"""Exercise the real export and test wrappers with a simulated native capture."""

import json
import subprocess
import tempfile
import unittest
import zipfile

from Tools.Flyover.Sources.flyover_apps import load_app
from Tools.Flyover.Tests.Support.flyover_bundle_support import SHA
from Tools.Flyover.Tests.Support.flyover_test_support import create_flyover_artifact
from Tools.Testing.Tests.test_xcode_command_contracts import XcodeCommandFixture
from Tools.repository import repository_root


class FlyoverCaptureTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="flyover-capture-")
        self.addCleanup(temporary.cleanup)
        self.fixture = fixture = XcodeCommandFixture(temporary.name)
        fixture._copy("flyover")
        fixture._copy(".github/flyover-apps.json")
        repository = repository_root(__file__)
        for source in (repository / "Tools/Flyover/Sources").glob("*.py"):
            fixture._copy(str(source.relative_to(repository)))
        fixture._copy("Tools/Flyover/Tests/Support/flyover_capture.py")
        fixture._copy("Tools/Flyover/Tests/Support/flyover_test_support.py")
        self.identifier = load_app("where").test_identifier
        (fixture.root / "Tests/Project.swift").write_text(
            'unitTests(name: "WhereUISnapshotTests", sources: .paths(["//Apple/Apps/Where/UI/SnapshotTests/**"])),\n'
        )
        fixture._write_executable(
            fixture.bin / "swift",
            '#!/bin/bash\necho "swift $*" >>"$TOOL_LOG"\n',
        )
        shell = fixture.root / "Apple/Shared/Flyover/Tools/Tests/flyover_test.sh"
        shell.parent.mkdir(parents=True)
        fixture._write_executable(
            shell,
            """#!/bin/bash
echo "Flyover shell" >>"$TOOL_LOG"
mise exec -- npm run test:unit --workspace stuff-flyover-site
""",
        )
        builder = fixture.bin / "build web shell"
        fixture._write_executable(
            builder,
            '#!/bin/bash\ncp -R "$WEB_SHELL"/{index.html,web-assets.json,assets} "$1/"\n',
        )
        capture = fixture.bin / "capture"
        fixture._write_executable(
            capture,
            "#!/bin/bash\nexec python3 -m Tools.Flyover.Tests.Support.flyover_capture\n",
        )
        self.environment = {
            "FAKE_GIT_SHA": SHA,
            "FLYOVER_WEB_BUILD_RUNNER": str(builder),
            "WEB_SHELL": str(create_flyover_artifact(fixture.root / "web shell")),
            "XCODE_TEST_COMMAND": str(capture),
        }

    def assert_capture(self, result, profiles):
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        commands = self.fixture.command_log()
        self.assertEqual(commands.count("xcodebuild test-without-building "), 1)
        self.assertEqual(commands.count("-only-testing:"), 1)
        self.assertIn(f"-only-testing:{self.identifier}", commands)
        self.assertIn("-scheme StuffSnapshotTests", commands)
        lines = commands.splitlines()
        self.assertIn("TEST_RUNNER_FLYOVER_EXPORT_PROFILES=" + profiles, lines)
        self.assertIn("TEST_RUNNER_FLYOVER_EXPORT_COMMIT=" + SHA, lines)
        self.assertIn("TEST_RUNNER_FLYOVER_EXPORT_DIRTY=false", lines)
        self.assertRegex(
            commands, r"TEST_RUNNER_FLYOVER_EXPORT_DIRECTORY=.*/\.flyover-staging\."
        )
        for command in (
            "swift run bumper",
            "Flyover shell",
            "test:unit",
            "generate_attribution_test.rb",
        ):
            self.assertNotIn(command, commands)

    def test_local_export_runs_only_the_capture(self):
        output = self.fixture.outside / "local atlas"
        result = self.fixture.run(
            "flyover",
            "export",
            "--output",
            str(output),
            "--profile",
            "phone-light",
            **self.environment,
        )
        self.assert_capture(result, "phone-light")
        manifest = json.loads((output / "manifest.json").read_text())
        self.assertEqual(manifest["build"]["commit"], SHA)

    def test_daily_worker_packages_only_the_capture(self):
        output = self.fixture.outside / "daily.zip"
        result = subprocess.run(
            [
                "python3",
                "-m",
                "Tools.Flyover.Sources.flyover_ci",
                "--output",
                str(output),
            ],
            cwd=self.fixture.root,
            env=self.fixture.environment(
                {**self.environment, "FLYOVER_SOURCE_SHA": SHA}
            ),
            capture_output=True,
            text=True,
        )
        self.assert_capture(result, "phone-light,phone-dark")
        with zipfile.ZipFile(output) as bundle:
            self.assertEqual(json.loads(bundle.read("publication.json"))["commit"], SHA)
            manifest = json.loads(bundle.read("where/manifest.json"))
            self.assertEqual(manifest["build"]["commit"], SHA)

    def test_ordinary_only_keeps_architecture_and_host_checks(self):
        result = self.fixture.run(
            "test",
            "--only",
            self.identifier,
            FLYOVER_EXPORT_DIRECTORY=str(self.fixture.outside / "local atlas"),
            FLYOVER_EXPORT_PROFILES="phone-light",
        )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        commands = self.fixture.command_log()
        self.assertIn(f"-only-testing:{self.identifier}", commands)
        self.assertEqual(commands.count("swift run bumper"), 3)
        self.assertEqual(commands.count("Flyover shell"), 1)
        self.assertEqual(commands.count("test:unit"), 1)
        self.assertEqual(commands.count("generate_attribution_test.rb"), 1)

    def test_failed_or_invalid_capture_preserves_the_previous_atlas(self):
        output = create_flyover_artifact(self.fixture.outside / "previous")
        previous = (output / "manifest.json").read_bytes()
        for status, overrides in (
            (
                19,
                {
                    "TEST_STATUS": "19",
                    "XCODE_OUTPUT": "failed",
                    "XCRUN_RESULT": "failed",
                },
            ),
            (1, {"TEST_RUNNER_FLYOVER_INVALID_MANIFEST": "missing-application"}),
        ):
            with self.subTest(overrides=overrides):
                result = self.fixture.run(
                    "flyover",
                    "export",
                    "--output",
                    str(output),
                    **self.environment,
                    **overrides,
                )
                self.assertEqual(
                    result.returncode, status, result.stdout + result.stderr
                )
                if status == 1:
                    self.assertIn(
                        "manifest.application is not an object", result.stderr
                    )
                self.assertEqual((output / "manifest.json").read_bytes(), previous)
                self.assertEqual(list(output.parent.iterdir()), [output])
