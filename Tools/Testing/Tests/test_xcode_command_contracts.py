import json
import os
from pathlib import Path
import platform
import shutil
import signal
import stat
import subprocess
import tempfile
import time
import unittest


from Tools.repository import repository_root


REPOSITORY = repository_root(__file__)
MACRO_COMMAND = (
    r"(?m)^mise exec -- swift test --package-path \.build/periscope-macro-tests/[a-f0-9]+"
    r" --scratch-path \.build/periscope-macro-tests --force-resolved-versions$"
)

# Only ./test and Flyover stream scheme output through the progress reporter.
SCHEME_OUTPUT = ("Apple/test_output.sh", "Testing/test_runner.py")
COMMAND_FILES = {
    "test": (
        "run_tests.py",
        "Apple/artifacts.py",
        "Apple/macros.py",
        "Apple/mr_review.py",
        "Apple/native.py",
        "Testing/periscope_macro_package.py",
        "Testing/run_unittests.py",
        "Testing/snapshot_reports.py",
        *SCHEME_OUTPUT,
    ),
    "profile": (
        "Apple/artifacts.py",
        "Apple/profile.py",
        "Apple/profile_results.py",
        "Testing/snapshot_reports.py",
    ),
    "flaky": ("Apple/artifacts.py", "Apple/flaky.py", "Apple/flaky_results.py"),
    "flyover": (
        "Flyover/flyover_apps.py",
        "Flyover/flyover_artifact_access.py",
        "Flyover/flyover_canvas.py",
        "Flyover/flyover_cli.py",
        "Flyover/flyover_export.py",
        "Flyover/flyover_images.py",
        "Flyover/flyover_manifest.py",
        "Flyover/flyover_png.py",
        "Flyover/flyover_preview.py",
        "Flyover/flyover_publication.py",
        "Flyover/flyover_schema.py",
        "Flyover/flyover_schema_values.py",
        "Flyover/record.py",
        "png.py",
        *SCHEME_OUTPUT,
    ),
}


class XcodeCommandFixture:
    expected_xcode_version = "27.2"

    def __init__(self, temporary: str):
        self.root = Path(temporary) / "repository with spaces ü"
        self.bin = self.root / "fake bin"
        self.outside = self.root / "outside cwd"
        self.home = self.root / "home"
        self.log = self.root / "commands.log"
        self.test_work = self.root / "test work"
        self.profile_work = self.root / "profile work"
        for directory in (self.bin, self.outside, self.home):
            directory.mkdir(parents=True, exist_ok=True)

        for module in (
            "Apple/xcode.py",
            "Testing/grouped_tests.py",
            "Testing/test_targets.py",
            "Testing/xcode_results.py",
            "repository.py",
            "process_group.py",
        ):
            self._copy(f"Tools/{module}")
        self._write_executable(
            self.root / "tla-check",
            '#!/bin/bash\necho "models $#" >>"$TOOL_LOG"\nexit "${MODEL_STATUS:-0}"\n',
        )
        self._write_executable(
            self.bin / "swift",
            '#!/bin/bash\necho "swift $*" >>"$TOOL_LOG"\n',
        )
        flyover = self.root / "Apple/Shared/Flyover/Tools/Tests/flyover_test.sh"
        flyover.parent.mkdir(parents=True)
        self._write_executable(flyover, '#!/bin/bash\necho flyover >>"$TOOL_LOG"\n')
        self._host_suite("Apple/Shared/CreditKit/Tools/Tests/Host", "credit-host")
        self._host_suite("Apple/Apps/Where/Tools/Tests/Host", "backup-host")
        (self.root / ".git").mkdir()
        (self.root / "Package.swift").write_text("let package = Package()\n")
        (self.root / "Package.resolved").write_text(
            '{"pins": [{"identity": "swift-syntax"}]}'
        )
        for directory in ("Sources", "Tests"):
            (self.root / "Apple/Shared/Periscope/PeriscopeMacros" / directory).mkdir(
                parents=True
            )
        self.mr_review = self.root / "Apple/Apps/MrReview"
        (self.mr_review / "API").mkdir(parents=True)
        (self.mr_review / "API/Package.swift").touch()
        (self.mr_review / "Tools").mkdir()
        (self.mr_review / "Tools/host_tests.py").write_text(
            "import os\n"
            "with open(os.environ['TOOL_LOG'], 'a') as log:\n"
            "    print('mr-review-host', file=log)\n"
            "raise SystemExit(int(os.getenv('MR_REVIEW_STATUS', '0')))\n"
        )
        (self.root / ".xcode-version").write_text(self.expected_xcode_version + "\n")
        self._write_executable(
            self.root / "xcode",
            "#!/bin/bash\n"
            'printf "xcode %s\\n" "$*" >>"$TOOL_LOG"\n'
            'exec mise exec -- tuist generate "$@"\n',
        )
        (self.root / "Tests").mkdir()
        (self.root / "Tests/Project.swift").write_text(
            'unitTests(name: "ExampleSnapshotTests", sources: .paths(["//Example/SnapshotTests/**"])),\n'
            'unitTests(name: "MrReviewUISnapshotTests", sources: .paths(["//Apple/Apps/MrReview/UI/SnapshotTests/**"])),\n'
        )
        self._write_executable(
            self.root / "simulator",
            '#!/bin/bash\necho simulator >> "$TOOL_LOG"\nprintf "fixture-udid\\n"\n',
        )
        (self.root / "signal_child.py").write_text(
            """import os
from pathlib import Path
import signal
import sys
import time

def publish(path, value):
    destination = Path(path)
    pending = destination.with_name(destination.name + ".tmp")
    pending.write_text(str(value))
    pending.replace(destination)

def finish(received, _frame):
    publish(sys.argv[2], received)
    raise SystemExit(128 + received)

signal.signal(signal.SIGINT, finish)
signal.signal(signal.SIGTERM, finish)
publish(sys.argv[1], os.getpid())
while True:
    time.sleep(1)
"""
        )
        self._write_fake_tools()

    def launcher(self, command: str) -> Path:
        path = self.root / command
        if not path.exists():
            for module in COMMAND_FILES[command]:
                self._copy(f"Tools/{module}")
            self._copy(command)
        return path

    def run(self, command: str, *arguments: str, **overrides: str):
        environment = self.environment(overrides)
        return subprocess.run(
            [self.launcher(command), *arguments],
            cwd=self.outside,
            env=environment,
            capture_output=True,
            text=True,
        )

    def environment(self, overrides=None):
        environment = {
            "HOME": str(self.home),
            "LC_ALL": "C",
            "PATH": f"{self.bin}:/usr/bin:/bin",
            "PROFILE_WORKDIR": str(self.profile_work),
            "TEST_WORKDIR": str(self.test_work),
            "TMPDIR": str(self.root / "temporary files"),
            "TOOL_LOG": str(self.log),
            "BUILD_STATUS": "0",
            "MISE_STATUS": "0",
            "TEST_STATUS": "0",
            "XCODE_OUTPUT": "passing",
            "FAKE_XCODE_BUILD": "27B52",
            "FAKE_XCODE_VERSION": self.expected_xcode_version,
            "XCRUN_OUTPUT": "valid",
        }
        environment.update(overrides or {})
        Path(environment["TMPDIR"]).mkdir(exist_ok=True)
        return environment

    def command_log(self) -> str:
        return self.log.read_text() if self.log.exists() else ""

    def grouped_modules(self):
        self._write_executable(
            self.bin / "swift",
            """#!/bin/bash
cat >/dev/null
echo '{"CoreTests":["ReadTests","WriteTests"],"UITests":["ViewTests"]}'
""",
        )
        suites = self.root / "Tuist/ProjectDescriptionHelpers/TestSuites.swift"
        suites.parent.mkdir(parents=True, exist_ok=True)
        suites.write_text("""
public let groupedLibraryTestNames: Set<String> = [
    "CoreTests",
    "UITests",
]
""")
        (self.root / "Tests/Project.swift").write_text("""
let targets = [
        unitTests(
            name: "CoreTests",
            productDependency: "Core",
            sources: .paths(["//Core/Tests/**"]),
        ),
        unitTests(
            name: "UITests",
            productDependency: "UI",
            sources: .paths(["//UI/Tests/**"]),
        ),
]
""")
        for module, suites in (
            ("Core", ["ReadTests", "WriteTests"]),
            ("UI", ["ViewTests"]),
        ):
            folder = self.root / module / "Tests"
            folder.mkdir(parents=True)
            for suite in suites:
                (folder / f"{suite}.swift").write_text(
                    f"struct {suite} {{\n    @Test func works() {{}}\n}}\n"
                )

    def test_artifacts(self, scheme: str) -> Path:
        root = self.root / "ci-test-build"
        products = root / "DerivedData" / "Build" / "Products"
        built_products = products / "Debug-iphonesimulator"
        built_products.mkdir(parents=True)
        xctestrun = products / f"{scheme}_fixture.xctestrun"
        xctestrun.write_text("")
        manifest = {
            "architecture": platform.machine(),
            "artifactRoot": str(root.resolve()),
            "builtProducts": str(built_products.relative_to(root)),
            "checkout": str(self.root.resolve()),
            "commit": "fixture-commit",
            "configuration": "Debug",
            "formatVersion": 2,
            "productsRoot": str(products.relative_to(root)),
            "schemes": {scheme: str(xctestrun.relative_to(root))},
            "sdkBuild": "fixture-sdk-build",
            "xcodeBuild": "27B52",
        }
        (root / "manifest.json").write_text(json.dumps(manifest))
        return root

    def _host_suite(self, directory, marker):
        suite = self.root / directory
        suite.mkdir(parents=True)
        (suite / "test_host.py").write_text(
            "import os, unittest\n"
            "class Suite(unittest.TestCase):\n"
            "    def test_runs(self):\n"
            "        with open(os.environ['TOOL_LOG'], 'a') as log:\n"
            f"            print({marker!r}, file=log)\n"
        )

    def _copy(self, relative: str) -> None:
        destination = self.root / relative
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(REPOSITORY / relative, destination)

    def _write_executable(self, path: Path, contents: str) -> None:
        path.write_text(contents)
        path.chmod(path.stat().st_mode | stat.S_IXUSR)

    def _write_fake_tools(self) -> None:
        self._write_executable(
            self.bin / "git",
            """#!/bin/bash
if [ "$*" = "rev-parse HEAD" ]; then
  printf 'fixture-commit\n'
  exit 0
fi
exit 0
""",
        )
        self._write_executable(
            self.bin / "mise",
            """#!/bin/bash
printf 'mise %s\\n' "$*" >>"$TOOL_LOG"
if [ "${MISE_STATUS:-0}" -ne 0 ]; then exit "$MISE_STATUS"; fi
if [[ "$*" == "exec -- swift test "* ]]; then
  echo 'Host macro tests' >&2
  echo 'Executed 0 tests, with 0 failures'
  if [ "${MACRO_TEST_STATUS:-0}" -ne 0 ]; then exit "$MACRO_TEST_STATUS"; fi
  echo "✔ Test run with ${MACRO_TEST_COUNT:-28} tests in 1 suite passed after 0.1 seconds."
fi
exit 0
""",
        )
        self._write_executable(
            self.bin / "xcodebuild",
            """#!/bin/bash
printf 'xcodebuild %s\\n' "$*" >>"$TOOL_LOG"
if [ "$1" = "test-without-building" ]; then
  env | grep -E '^(TEST_RUNNER_|FLYOVER_EXPORT_)' >>"$TOOL_LOG"
fi
if [ "$*" = "-version" ]; then
  printf 'Xcode %s\\nBuild version %s\\n' "${FAKE_XCODE_VERSION:?}" "${FAKE_XCODE_BUILD:?}"
  exit 0
fi
case " $* " in
  *" build-for-testing "*)
    if [ "${BUILD_STATUS:-0}" -ne 0 ]; then exit "$BUILD_STATUS"; fi
    derived_data=""
    scheme=""
    previous=""
    for argument in "$@"; do
      if [ "$previous" = "-derivedDataPath" ]; then derived_data="$argument"; fi
      if [ "$previous" = "-scheme" ]; then scheme="$argument"; fi
      previous="$argument"
    done
    if [ -n "$derived_data" ]; then
      mkdir -p "$derived_data/Build/Products/Debug-iphonesimulator"
      touch "$derived_data/Build/Products/${scheme}_fixture.xctestrun"
    fi
    exit 0
    ;;
esac
result=""
previous=""
for argument in "$@"; do
  if [ "$previous" = "-test-enumeration-output-path" ]; then
    echo '{"values":[{"enabledTests":[{"identifier":"FruitTests/Suite/ripens()"}]}]}' >"$argument"
    exit 0
  fi
  if [ "$previous" = "-only-testing" ]; then
    cat "${argument#@}" >>"$TOOL_LOG" || exit 20
  fi
  if [ "$previous" = "-resultBundlePath" ]; then
    result="$argument"
    mkdir -p "$result"
  fi
  previous="$argument"
done
# The test treats a visible PID file as readiness to interrupt this process.
publish_pid() {
  printf '%s\\n' "$$" >"$XCODE_PID_FILE.tmp"
  /bin/mv "$XCODE_PID_FILE.tmp" "$XCODE_PID_FILE"
}
case "${XCODE_OUTPUT:-passing}" in
  passing)
    printf '◇ Suite ValueTests started\\n'
    printf '◇ Test works() started\\n'
    printf '✔ Test works() passed after 0.001 seconds\\n'
    ;;
  failed)
    printf '◇ Suite ValueTests started\\n'
    printf '◇ Test fails() started\\n'
    printf '✘ Test fails() failed after 0.001 seconds\\n'
    ;;
  zero) printf '** TEST SUCCEEDED **\\n' ;;
  parameterized)
    /usr/bin/python3 -c 'print("\\u200b✔ Test values(_:) with 5 test cases passed after 0.2 seconds.")'
    ;;
  invalid-bytes)
    /usr/bin/printf '\\377split output\\n'
    printf '◇ Test works() started\\n'
    printf '✔ Test works() passed after 0.001 seconds\\n'
    ;;
  pipe-source)
    publish_pid
    exec /usr/bin/yes '◇ Test stillRunning() started'
    ;;
  hang)
    trap 'printf INT >"$XCODE_EXIT_MARKER"; exit 130' INT
    trap 'printf TERM >"$XCODE_EXIT_MARKER"; exit 143' TERM
    publish_pid
    if [ "${SPAWN_GRANDCHILD:-0}" = 1 ]; then
      /usr/bin/python3 "$SIGNAL_CHILD_SCRIPT" \
        "$XCODE_GRANDCHILD_PID_FILE" "$XCODE_GRANDCHILD_EXIT_MARKER" &
    fi
    while :; do
      printf 'xcodebuild still running\\n'
      /bin/sleep 0.02
    done
    ;;
esac
exit "${TEST_STATUS:-0}"
""",
        )
        self._write_executable(
            self.bin / "xcrun",
            """#!/bin/bash
printf 'xcrun %s\\n' "$*" >>"$TOOL_LOG"
if [ "$*" = "--find swift" ]; then
  command -v swift
  exit
fi
if [ "$*" = "--sdk iphonesimulator --show-sdk-build-version" ]; then
  printf 'fixture-sdk-build\\n'
  exit 0
fi
if [ "${XCRUN_OUTPUT:-valid}" = malformed ]; then
  printf '{'
  exit 0
fi
path=""
previous=""
for argument in "$@"; do
  if [ "$previous" = "--path" ]; then path="$argument"; fi
  previous="$argument"
done
if [[ "$path" == *tight* ]]; then
  results='["Passed", "Failed"]'
elif [[ "$XCRUN_OUTPUT" == partial && "$path" == */run_3.xcresult ]]; then
  printf '{'
  exit 0
elif [[ "$XCRUN_OUTPUT" == partial && "$path" == */run_2.xcresult ]]; then
  results='["Passed"]'
elif [[ "$path" == *suite* ]]; then
  results='["Failed"]'
elif [ "${XCRUN_RESULT:-passed}" = failed ]; then
  results='["Failed"]'
else
  results='["Passed"]'
fi
/usr/bin/python3 -c '
import json, sys
results = json.loads(sys.argv[1])
children = [
    {"nodeType": "Test Case", "name": "works()", "nodeIdentifier": "ValueTests/works()", "result": result, "durationInSeconds": 0.01}
    for result in results
]
print(json.dumps({"testNodes": [{"nodeType": "Unit test bundle", "name": "CoreTests", "children": [{"nodeType": "Test Suite", "name": "ValueTests", "children": children}]}]}))
' "$results"
""",
        )


class XcodeCommandContractTests(unittest.TestCase):
    def fixture(self):
        temporary = tempfile.TemporaryDirectory(prefix="stuff-xcode-contract-")
        self.addCleanup(temporary.cleanup)
        return XcodeCommandFixture(temporary.name)

    def test_macro_suite_runs_directly_through_swiftpm(self):
        fixture = self.fixture()

        result = fixture.run("test", "PeriscopeMacrosTests")

        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertRegex(fixture.command_log(), MACRO_COMMAND)
        self.assertEqual(1, fixture.command_log().count("swift test "))
        self.assertNotIn("swift build", fixture.command_log())
        self.assertNotIn("xcrun xctest", fixture.command_log())
        self.assertNotIn("xcodebuild ", fixture.command_log())
        self.assertNotIn("mr-review-host", fixture.command_log())
        self.assertNotIn("npm ", fixture.command_log())
        self.assertNotIn("flyover", fixture.command_log())

    def test_default_runs_all_models_and_native_schemes_without_git_history(self):
        fixture = self.fixture()
        fixture._write_executable(fixture.bin / "git", "#!/bin/bash\nexit 65\n")
        result = fixture.run("test")
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        log = fixture.command_log()
        self.assertEqual(log.splitlines()[0], "models 0")
        self.assertEqual(log.count("models "), 1)
        self.assertNotIn("bumper", log)
        self.assertIn("npm run test:unit --workspace stuff-flyover-site", log)
        self.assertRegex(log, MACRO_COMMAND)
        self.assertEqual(log.splitlines().count("flyover"), 1)
        self.assertIn("mr-review-host", log)
        self.assertIn("backup-host", log)
        self.assertIn("credit-host", log)
        self.assertEqual(log.count("test-without-building "), 2)
        self.assertIn("-scheme Stuff-iOS-FullTests ", log)
        self.assertIn("-scheme StuffSnapshotTests ", log)
        self.assertNotIn("-only-testing", log)

    def test_model_failure_stops_default_before_native_setup(self):
        fixture = self.fixture()
        result = fixture.run("test", "--record", "never", MODEL_STATUS="43")
        self.assertEqual(result.returncode, 43)
        self.assertEqual(fixture.command_log().splitlines(), ["models 0"])

    def test_retired_options_fail_before_setup(self):
        fixture = self.fixture()
        for flag in (
            "--dry-run",
            "--json",
            "--base",
            "--head",
            "--audit-ownership",
            "--explain",
            "--skip-rule-tests",
            "--flyover-record",
            "--architecture-only",
            "--skip-architecture",
        ):
            with self.subTest(flag=flag):
                result = fixture.run("test", flag)
                self.assertNotEqual(result.returncode, 0)
                self.assertIn("unknown option", result.stderr)
                self.assertEqual(fixture.command_log(), "")

    def test_explicit_and_artifact_scopes_select_independent_hosts_without_models(self):
        for args, attribution, backups in (
            (("--all",), True, True),
            (("--everything",), True, True),
            (("--snapshots",), False, False),
            (("CoreTests",), False, False),
            (("--only", "CoreTests/Example"), False, False),
            (("--build-artifacts", "build"), True, False),
            (("--snapshots", "--build-artifacts", "build"), True, False),
        ):
            with self.subTest(args=args):
                fixture = self.fixture()
                if "--build-artifacts" in args:
                    fixture.grouped_modules()
                result = fixture.run("test", *args, MODEL_STATUS="43")
                self.assertEqual(0, result.returncode, result.stdout + result.stderr)
                log = fixture.command_log()
                self.assertNotIn("models ", log)
                self.assertEqual("credit-host" in log, attribution)
                self.assertEqual("backup-host" in log, backups)

    def test_broken_host_check_does_not_block_named_tests(self):
        fixture = self.fixture()
        shell = fixture.root / "Apple/Shared/Flyover/Tools/Tests/flyover_test.sh"
        fixture._write_executable(shell, "#!/bin/bash\nexit 59\n")
        self.assertEqual(59, fixture.run("test", "--all").returncode)
        result = fixture.run(
            "test",
            "PeriscopeMacrosTests",
            "ExampleSnapshotTests",
            "--only",
            "CoreTests/Example",
        )
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        calls = fixture.command_log()
        self.assertNotIn("mr-review-host", calls)
        self.assertRegex(calls, MACRO_COMMAND)
        self.assertIn("-only-testing:CoreTests/Example", calls)
        self.assertIn("-only-testing:ExampleSnapshotTests", calls)

    def test_host_regression_failure_fails_the_command(self):
        fixture = self.fixture()

        result = fixture.run(
            "test",
            "PeriscopeMacrosTests",
            MACRO_TEST_STATUS="47",
        )

        self.assertEqual(47, result.returncode, result.stdout + result.stderr)
        self.assertIn("Failed (exit 47)", result.stdout)
        self.assertIn(
            "Host macro tests",
            (fixture.test_work / "PeriscopeMacrosTests.log").read_text(),
        )

    def test_macro_log_failure_preserves_a_failing_test_status(self):
        for status, expected in ((47, 47), (0, 1)):
            with self.subTest(status=status):
                fixture = self.fixture()
                (fixture.test_work / "PeriscopeMacrosTests.log").mkdir(parents=True)
                result = fixture.run(
                    "test",
                    "PeriscopeMacrosTests",
                    MACRO_TEST_STATUS=str(status),
                )
                self.assertEqual(
                    expected, result.returncode, result.stdout + result.stderr
                )
                self.assertIn("PeriscopeMacrosTests.log", result.stderr)
                self.assertIn(f"Failed (exit {expected})", result.stdout)

    def test_artifact_producer_can_delegate_host_checks_without_dropping_schemes(self):
        for skip_host_tests, macro_status in ((False, 0), (False, 47), (True, 0)):
            with self.subTest(
                skip_host_tests=skip_host_tests, macro_status=macro_status
            ):
                fixture = self.fixture()
                fixture.grouped_modules()
                artifacts = fixture.root / "ci test build"
                arguments = [
                    "--everything",
                    "--no-generate",
                    "--build-artifacts",
                    str(artifacts),
                ]
                if skip_host_tests:
                    arguments.append("--skip-host-tests")

                result = fixture.run(
                    "test",
                    *arguments,
                    MISE_STATUS="127" if skip_host_tests else "0",
                    MACRO_TEST_STATUS=str(macro_status),
                )

                self.assertEqual(
                    macro_status, result.returncode, result.stdout + result.stderr
                )
                manifest = json.loads((artifacts / "manifest.json").read_text())
                self.assertEqual(
                    {"Stuff-iOS-FullTests", "StuffSnapshotTests"},
                    set(manifest["schemes"]),
                )
                self.assertIn(
                    "-destination generic/platform=iOS Simulator", fixture.command_log()
                )
                self.assertNotIn("test-without-building", fixture.command_log())
                if skip_host_tests:
                    self.assertNotIn("mise ", fixture.command_log())
                    self.assertNotIn("credit-host", fixture.command_log())
                    self.assertNotIn("mr-review-host", fixture.command_log())
                    self.assertNotIn("backup-host", fixture.command_log())
                    self.assertNotIn("swift test", fixture.command_log())
                else:
                    self.assertRegex(fixture.command_log(), MACRO_COMMAND)
                    self.assertIn("credit-host", fixture.command_log())

    def test_artifact_build_protects_another_tools_manifest(self):
        fixture = self.fixture()
        output = fixture.root / "manifest.json"
        original = b'{"app": "where"}'
        output.write_bytes(original)
        result = fixture.run(
            "test", "CoreTests", "--build-artifacts", str(fixture.root), "--no-generate"
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertNotIn("build-for-testing", fixture.command_log())
        self.assertEqual(output.read_bytes(), original)

    def test_failed_rebuild_retires_the_old_manifest(self):
        fixture = self.fixture()
        artifacts = fixture.test_artifacts("Stuff-iOS-Tests")
        result = fixture.run(
            "test",
            "CoreTests",
            "--build-artifacts",
            str(artifacts),
            "--no-generate",
            BUILD_STATUS="29",
        )
        self.assertEqual(29, result.returncode)
        self.assertFalse((artifacts / "manifest.json").exists())

    def test_unit_scope_keeps_host_regressions_unless_explicitly_delegated(self):
        for skip_host_tests in (False, True):
            with self.subTest(skip_host_tests=skip_host_tests):
                fixture = self.fixture()
                arguments = [
                    "--all",
                    "--no-generate",
                    "--no-build",
                ]
                if skip_host_tests:
                    arguments.append("--skip-host-tests")

                result = fixture.run(
                    "test", *arguments, MISE_STATUS="127" if skip_host_tests else "0"
                )

                self.assertEqual(0, result.returncode, result.stdout + result.stderr)
                self.assertIn("test-without-building -workspace", fixture.command_log())
                if skip_host_tests:
                    self.assertNotIn("mise ", fixture.command_log())
                    self.assertNotIn("credit-host", fixture.command_log())
                    self.assertNotIn("mr-review-host", fixture.command_log())
                    self.assertNotIn("backup-host", fixture.command_log())
                    self.assertNotIn("swift test", fixture.command_log())
                else:
                    self.assertIn("credit-host", fixture.command_log())
                    self.assertIn("backup-host", fixture.command_log())
                    self.assertIn("mr-review-host", fixture.command_log())
                    self.assertRegex(fixture.command_log(), MACRO_COMMAND)

    def test_explicit_mr_review_host_selection(self):
        fixture = self.fixture()
        result = fixture.run("test", "--skip-host-tests", "MrReviewHostTests")
        self.assertEqual(1, result.returncode)
        self.assertIn("requires host tests", result.stderr)
        self.assertEqual("", fixture.command_log())
        result = fixture.run("test", "MrReviewHostTests")
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertEqual("mr-review-host\n", fixture.command_log())

    def test_mr_review_api_requires_a_working_host_runner(self):
        fixture = self.fixture()
        result = fixture.run("test", "MrReviewHostTests", MR_REVIEW_STATUS="53")
        self.assertEqual(53, result.returncode, result.stderr)

        (fixture.mr_review / "Tools/host_tests.py").unlink()
        result = fixture.run("test", "--all")
        self.assertNotEqual(0, result.returncode)
        self.assertIn("host_tests.py", result.stderr)

        (fixture.mr_review / "API/Package.swift").unlink()
        result = fixture.run("test", "MrReviewHostTests")
        self.assertIn("does not include MrReviewHostTests", result.stderr)
        self.assertNotEqual(0, result.returncode)

    def test_explicit_macro_selection_rejects_disabled_host_tests_before_tools(self):
        for arguments in (
            ("--skip-host-tests", "PeriscopeMacrosTests"),
            ("--test-artifacts", "unused", "PeriscopeMacrosTests"),
        ):
            with self.subTest(arguments=arguments):
                fixture = self.fixture()

                result = fixture.run("test", *arguments)

                self.assertEqual(1, result.returncode)
                self.assertIn(
                    "PeriscopeMacrosTests requires host tests to be enabled",
                    result.stderr,
                )
                self.assertEqual("", fixture.command_log())

    def test_macro_suite_rejects_empty_run_even_if_stale_bundle_exists(self):
        fixture = self.fixture()
        stale = fixture.root / ".build/stale/Products/Debug/PeriscopeMacrosTests.xctest"
        stale.mkdir(parents=True)

        result = fixture.run(
            "test",
            "PeriscopeMacrosTests",
            MACRO_TEST_COUNT="0",
        )

        self.assertEqual(1, result.returncode, result.stdout + result.stderr)
        self.assertIn("no tests for PeriscopeMacrosTests", result.stderr)
        self.assertNotIn("xcrun xctest", fixture.command_log())

    def test_missing_macro_pin_is_logged_and_prevents_swiftpm_execution(self):
        fixture = self.fixture()
        (fixture.root / "Package.resolved").write_text('{"pins": []}')

        result = fixture.run("test", "PeriscopeMacrosTests")

        self.assertEqual(1, result.returncode, result.stdout + result.stderr)
        self.assertIn("Expected one swift-syntax pin", result.stdout)
        self.assertIn(
            "Expected one swift-syntax pin",
            (fixture.test_work / "PeriscopeMacrosTests.log").read_text(),
        )
        self.assertNotIn("swift test", fixture.command_log())
        self.assertFalse((fixture.root / ".build/periscope-macro-tests").exists())

    def test_snapshot_run_rejects_a_different_xcode_minor_before_generation(self):
        fixture = self.fixture()

        result = fixture.run(
            "test",
            "--snapshots",
            "--no-generate",
            "--no-build",
            FAKE_XCODE_VERSION="27.1",
            FAKE_XCODE_BUILD="27A5228h",
        )

        self.assertEqual(1, result.returncode, result.stdout + result.stderr)
        self.assertIn(
            f"snapshot tests require Xcode {fixture.expected_xcode_version}",
            result.stderr,
        )
        self.assertNotIn("test-without-building", fixture.command_log())

    def test_snapshot_run_accepts_builds_and_patches_of_the_same_minor(self):
        for version, build in [
            ("27.2", "27B48"),
            ("27.2", "27B52"),
            ("27.2.1", "27B99"),
        ]:
            with self.subTest(version=version, build=build):
                fixture = self.fixture()
                result = fixture.run(
                    "test",
                    "--snapshots",
                    "--no-generate",
                    "--no-build",
                    FAKE_XCODE_VERSION=version,
                    FAKE_XCODE_BUILD=build,
                )
                self.assertEqual(0, result.returncode, result.stdout + result.stderr)
                self.assertIn("test-without-building", fixture.command_log())

    def test_unit_run_does_not_require_the_snapshot_xcode_build(self):
        fixture = self.fixture()

        result = fixture.run(
            "test",
            "--no-generate",
            "--no-build",
            "CoreTests",
            FAKE_XCODE_VERSION="27.1",
            FAKE_XCODE_BUILD="27A5228h",
        )

        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertNotIn("xcodebuild -version", fixture.command_log())

    def test_missing_flyover_command_fails_a_full_host_run(self):
        fixture = self.fixture()
        (fixture.root / "Apple/Shared/Flyover/Tools/Tests/flyover_test.sh").unlink()
        result = fixture.run("test", "--everything")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("flyover_test.sh", result.stderr)

    def test_compiled_inventory_cannot_be_narrowed_by_a_test_filter(self):
        fixture = self.fixture()
        artifacts = fixture.test_artifacts("Stuff-iOS-Tests")
        output = fixture.root / "cases.json"
        args = (
            "test",
            "--all",
            "--test-artifacts",
            str(artifacts),
            "--enumerate-cases",
            str(output),
        )
        filtered = fixture.run(*args, "--only", "FruitTests/Suite")
        self.assertNotEqual(0, filtered.returncode)
        self.assertFalse(output.exists())
        result = fixture.run(*args)
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertIn("-test-enumeration-style flat", fixture.command_log())
        self.assertIn("FruitTests/Suite/ripens()", output.read_text())

    def test_artifact_consumer_skips_host_checks_owned_by_a_separate_invocation(self):
        fixture = self.fixture()
        artifacts = fixture.test_artifacts("Stuff-iOS-Tests")
        flyover_fixture = (
            fixture.root / "Apple/Shared/Flyover/Tools/Tests/flyover_test.sh"
        )
        fixture._write_executable(flyover_fixture, "#!/bin/bash\nexit 99\n")

        result = fixture.run(
            "test",
            "--all",
            "--test-artifacts",
            str(artifacts),
            "--shared",
            MISE_STATUS="127",
        )

        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertNotIn("mise ", fixture.command_log())
        self.assertNotIn("credit-host", fixture.command_log())
        self.assertNotIn("backup-host", fixture.command_log())
        self.assertNotIn("Testing flyover command", result.stdout)
        self.assertIn("test-without-building -xctestrun", fixture.command_log())

    def test_grouped_artifacts_expand_module_filters_without_running_other_modules(
        self,
    ):
        fixture = self.fixture()
        fixture.grouped_modules()
        artifacts = fixture.root / "ci-test-build"
        build = fixture.run(
            "test",
            "--all",
            "--no-generate",
            "--skip-host-tests",
            "--build-artifacts",
            str(artifacts),
        )
        self.assertEqual(0, build.returncode, build.stdout + build.stderr)
        manifest = json.loads((artifacts / "manifest.json").read_text())
        self.assertEqual(
            {
                "ReadTests": "CoreTests",
                "WriteTests": "CoreTests",
                "ViewTests": "UITests",
            },
            manifest["groupedSuiteOwners"],
        )
        fixture.log.write_text("")
        paths = fixture.root / "selected modules.txt"
        paths.write_text("CoreTests\n")
        result = fixture.run(
            "test",
            "--test-artifacts",
            str(artifacts),
            "--only-file",
            str(paths),
        )
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        command = fixture.command_log()
        self.assertIn("test-without-building -xctestrun", command)
        self.assertIn("GroupedLibraryTests/ReadTests", command)
        self.assertIn("GroupedLibraryTests/WriteTests", command)
        self.assertNotIn("GroupedLibraryTests/ViewTests", command)
        self.assertNotIn("xcrun --find swift", command)

        result = fixture.run(
            "test",
            "--test-artifacts",
            str(artifacts),
            "--only",
            "CoreTests/ViewTests",
        )
        self.assertNotEqual(0, result.returncode)
        self.assertIn("CoreTests has no grouped test suite", result.stderr)
        self.assertEqual(
            1, fixture.command_log().count("test-without-building -xctestrun")
        )

        # The full run needs the same owners for JUnit as a filtered rerun.
        del manifest["groupedSuiteOwners"]
        (artifacts / "manifest.json").write_text(json.dumps(manifest))
        for scope in (["--all"], ["--only", "UITests/ViewTests"]):
            fixture.log.write_text("")
            result = fixture.run("test", "--test-artifacts", str(artifacts), *scope)
            self.assertNotEqual(0, result.returncode)
            self.assertIn("groupedSuiteOwners", result.stderr)
            self.assertNotIn("xcrun --find swift", fixture.command_log())
            self.assertNotIn("simulator", fixture.command_log().splitlines())

    def recording(self, fixture):
        method = "MrReviewUISnapshotTests/Reader/export()"
        registry = fixture.root / ".github/flyover-apps.json"
        registry.parent.mkdir()
        registry.write_text(
            json.dumps(
                [{"id": "mrreview", "title": "Mr Review", "testIdentifier": method}]
            )
        )
        return method, (
            "flyover",
            "capture",
            "--app",
            "mrreview",
            "--profile",
            "phone-light",
            "--output",
            "Output ü",
        )

    def test_flyover_records_just_the_registered_bundle_without_the_test_command(self):
        fixture = self.fixture()
        method, args = self.recording(fixture)
        result = fixture.run(
            *args,
            TEST_STATUS="65",
            TEST_RUNNER_FLYOVER_EXPORT_BRANCH="inherited",
            FLYOVER_EXPORT_UNKNOWN="inherited",
        )
        self.assertEqual(65, result.returncode, result.stdout + result.stderr)
        log = fixture.command_log()
        self.assertIn("xcodebuild -version", log)
        self.assertEqual(log.count("xcode --no-open"), 1)
        self.assertEqual(log.count("-scheme Flyover-MrReviewUISnapshotTests "), 2)
        self.assertEqual(log.count("-only-testing:"), 1)
        self.assertIn("-only-testing:" + method, log)
        self.assertIn("TEST_RUNNER_SNAPSHOT_RECORD=never", log)
        self.assertIn(
            f"TEST_RUNNER_FLYOVER_EXPORT_DIRECTORY={fixture.outside.resolve()}", log
        )
        self.assertIn("TEST_RUNNER_FLYOVER_EXPORT_PROFILES=phone-light", log)
        self.assertNotIn("inherited", log)
        self.assertNotIn("bumper", log)
        self.assertEqual(list(fixture.outside.iterdir()), [])

    def test_cancelling_flyover_stops_the_hosted_writer_before_cleanup(self):
        fixture = self.fixture()
        _, args = self.recording(fixture)
        pid = fixture.root / "writer.pid"
        process = subprocess.Popen(
            [fixture.launcher(args[0]), *args[1:]],
            cwd=fixture.outside,
            env=fixture.environment(
                {
                    "XCODE_OUTPUT": "hang",
                    "XCODE_PID_FILE": str(pid),
                    "XCODE_EXIT_MARKER": str(fixture.root / "exit"),
                    "SPAWN_GRANDCHILD": "1",
                    "XCODE_GRANDCHILD_PID_FILE": str(fixture.root / "child.pid"),
                    "XCODE_GRANDCHILD_EXIT_MARKER": str(fixture.root / "child.exit"),
                    "SIGNAL_CHILD_SCRIPT": str(fixture.root / "signal_child.py"),
                }
            ),
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
        )
        try:
            child = fixture.root / "child.pid"
            self._wait_until(lambda: child.exists() or process.poll() is not None)
            process.terminate()
            output = process.communicate(timeout=8)[0]
            self.assertEqual(process.returncode, 143, output)
            for path in (pid, child):
                self._wait_until(lambda: not self._pid_exists(int(path.read_text())))
            self.assertEqual(list(fixture.outside.iterdir()), [])
        finally:
            if process.poll() is None:
                process.terminate()
                process.wait(timeout=5)

    def test_ordinary_snapshots_ignore_inherited_flyover_settings(self):
        fixture = self.fixture()
        export_directory = str(fixture.root / "Flyover output")
        result = fixture.run(
            "test",
            "--no-generate",
            "--no-build",
            "--snapshots",
            "--record",
            "never",
            "--timings",
            "--review",
            SNAPSHOT_SETTLE_TIMEOUT_MULTIPLIER="2",
            FLYOVER_EXPORT_DIRECTORY=export_directory,
            TEST_RUNNER_FLYOVER_EXPORT_DIRECTORY=export_directory,
        )

        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertCountEqual(
            [
                "TEST_RUNNER_SNAPSHOT_RECORD=never",
                "TEST_RUNNER_SNAPSHOT_TIMING=1",
                "TEST_RUNNER_SNAPSHOT_DIFF=1",
                "TEST_RUNNER_SNAPSHOT_SETTLE_TIMEOUT_MULTIPLIER=2",
            ],
            [
                line
                for line in fixture.command_log().splitlines()
                if line.startswith(("TEST_RUNNER_", "FLYOVER_EXPORT_"))
            ],
        )

    def test_test_preserves_xcode_failure_through_the_progress_pipeline(self):
        fixture = self.fixture()

        result = fixture.run(
            "test",
            "--no-generate",
            "--no-build",
            "CoreTests",
            TEST_STATUS="41",
            XCODE_OUTPUT="failed",
            XCRUN_RESULT="failed",
        )

        self.assertEqual(41, result.returncode, result.stdout + result.stderr)
        self.assertIn("1 tests", result.stdout)
        self.assertIn("1 failed", result.stdout)
        self.assertIn("Failed (exit 41)", result.stdout)

    def test_test_rejects_a_successful_xcode_run_that_matched_zero_tests(self):
        fixture = self.fixture()

        result = fixture.run(
            "test",
            "--no-generate",
            "--no-build",
            "CoreTests",
            XCODE_OUTPUT="zero",
        )

        self.assertEqual(1, result.returncode, result.stdout + result.stderr)
        self.assertIn("this run matched no tests", result.stdout)

    def test_parameterized_only_selection_is_not_reported_as_empty(self):
        fixture = self.fixture()

        result = fixture.run(
            "test",
            "--no-generate",
            "--no-build",
            "CoreTests",
            XCODE_OUTPUT="parameterized",
        )

        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertIn("1 tests", result.stdout)
        self.assertNotIn("this run matched no tests", result.stdout)

    def test_test_tolerates_unexpected_output_bytes_without_losing_test_counts(self):
        fixture = self.fixture()

        result = fixture.run(
            "test",
            "--no-generate",
            "--no-build",
            "CoreTests",
            XCODE_OUTPUT="invalid-bytes",
        )

        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertIn("1 tests", result.stdout)

    def test_test_surfaces_a_progress_process_failure_after_xcode_succeeds(self):
        fixture = self.fixture()
        fixture._write_executable(
            fixture.bin / "python3",
            """#!/bin/bash
if [[ " $* " == *" -m Tools.Testing.test_runner "* ]]; then
  /bin/cat >/dev/null
  exit 52
fi
exec /usr/bin/python3 "$@"
""",
        )

        result = fixture.run(
            "test",
            "--no-generate",
            "--no-build",
            "CoreTests",
        )

        self.assertEqual(52, result.returncode, result.stdout + result.stderr)
        self.assertIn("Failed (exit 52)", result.stdout)

    def test_focused_mr_review_builds_only_its_two_schemes(self):
        fixture = self.fixture()
        result = fixture.run(
            "test",
            "--no-generate",
            "MrReviewCoreTests",
            "MrReviewUITests",
            "MrReviewTests",
            "MrReviewUISnapshotTests",
            "--record",
            "never",
        )
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        log = fixture.command_log()
        for scheme in ("MrReview-iOS-Tests", "MrReviewSnapshotTests"):
            self.assertEqual(log.count(f"-scheme {scheme} "), 2, log)
        self.assertNotIn("-scheme Stuff", log)
        for script in ("backup-host", "credit-host", "mr-review-host"):
            self.assertNotIn(script, log)

    def test_mr_review_retry_preserves_filters_and_mixed_runs_keep_shared_schemes(self):
        for arguments, scheme, identifier in (
            (
                ["--only", "MrReviewTests/Links"],
                "MrReview-iOS-Tests",
                "MrReviewTests/Links",
            ),
            (
                ["--snapshots", "--only", "MrReviewUISnapshotTests/Reader"],
                "MrReviewSnapshotTests",
                "MrReviewUISnapshotTests/Reader",
            ),
            (["MrReviewTests", "CoreTests"], "Stuff-iOS-Tests", "MrReviewTests"),
            (
                ["ExampleSnapshotTests", "MrReviewUISnapshotTests"],
                "StuffSnapshotTests",
                "MrReviewUISnapshotTests",
            ),
        ):
            with self.subTest(arguments=arguments):
                fixture = self.fixture()
                result = fixture.run(
                    "test",
                    "--skip-host-tests",
                    "--no-generate",
                    "--no-build",
                    *arguments,
                )
                self.assertEqual(0, result.returncode, result.stdout + result.stderr)
                log = fixture.command_log()
                self.assertNotIn("build-for-testing", log)
                self.assertIn(f"-scheme {scheme} ", log)
                self.assertIn(f"-only-testing:{identifier}", log)

    def test_mr_review_snapshot_shard_still_uses_aggregate_artifacts(self):
        fixture = self.fixture()
        artifacts = fixture.test_artifacts("StuffSnapshotTests")
        assignment = fixture.root / "assignment.txt"
        assignment.write_text("MrReviewUISnapshotTests/Reader\n")
        result = fixture.run(
            "test",
            "--snapshots",
            "--test-artifacts",
            str(artifacts),
            "--only-file",
            str(assignment),
        )
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        log = fixture.command_log()
        self.assertIn("StuffSnapshotTests_fixture.xctestrun", log)
        self.assertIn("MrReviewUISnapshotTests/Reader", log)
        self.assertNotIn("-scheme MrReview", log)

    def test_combined_request_reaches_xcode_in_one_response_file(self):
        fixture = self.fixture()
        selected = fixture.root / "extra suites.txt"
        selected.write_text("ThirdTests/Other\nCoreTests/Part\n")
        result = fixture.run(
            "test",
            "--no-generate",
            "--no-build",
            "CoreTests",
            "--only",
            "UITests/First",
            "--only",
            "UITests/Second",
            "--only-file",
            str(selected),
        )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        log = fixture.command_log()
        self.assertIn("-scheme Stuff-iOS-Tests", log)
        self.assertIn(
            "CoreTests\nUITests/First\nUITests/Second\nThirdTests/Other\n", log
        )
        self.assertNotIn("CoreTests/Part", log)
        self.assertNotIn("credit-host", log)
        self.assertNotIn("backup-host", log)
        self.assertNotIn("mise ", log)

    def test_public_usage_errors_do_not_reach_xcode_dependencies(self):
        scenarios = [
            ("test", ("--unknown",)),
            ("test", ("--device",)),
            ("profile", ("--unknown",)),
            ("profile", ("--top",)),
            ("flaky", ("--unknown",)),
            ("flaky", ("--iterations",)),
        ]
        for command, arguments in scenarios:
            with self.subTest(command=command, arguments=arguments):
                fixture = self.fixture()
                result = fixture.run(command, *arguments)

                self.assertNotEqual(0, result.returncode)
                self.assertEqual("", fixture.command_log())

    def test_unlaunchable_xcodebuild_surfaces_shell_compatible_status(self):
        fixture = self.fixture()
        fixture._write_executable(
            fixture.bin / "xcodebuild",
            "#!/bin\n",  # A directory is unlaunchable on both macOS and Linux.
        )

        result = fixture.run(
            "test",
            "--no-generate",
            "--no-build",
            "CoreTests",
        )

        self.assertEqual(126, result.returncode, result.stdout + result.stderr)

    def test_ctrl_c_and_a_closed_output_pipe_leave_no_xcode_processes(self):
        for interruption in ("interrupt", "terminate", "closed-pipe"):
            with self.subTest(interruption=interruption):
                fixture = self.fixture()
                child_pid = fixture.root / f"{interruption}-xcode.pid"
                grandchild_pid = fixture.root / f"{interruption}-grandchild.pid"
                xcode_exit = fixture.root / f"{interruption}-xcode-exit"
                grandchild_exit = fixture.root / f"{interruption}-grandchild-exit"
                environment = fixture.environment(
                    {
                        "XCODE_OUTPUT": (
                            "hang" if interruption != "closed-pipe" else "pipe-source"
                        ),
                        "XCODE_PID_FILE": str(child_pid),
                        "XCODE_GRANDCHILD_PID_FILE": str(grandchild_pid),
                        "XCODE_EXIT_MARKER": str(xcode_exit),
                        "XCODE_GRANDCHILD_EXIT_MARKER": str(grandchild_exit),
                        "SIGNAL_CHILD_SCRIPT": str(fixture.root / "signal_child.py"),
                        "SPAWN_GRANDCHILD": "1"
                        if interruption != "closed-pipe"
                        else "0",
                    }
                )
                process = subprocess.Popen(
                    [
                        fixture.launcher("test"),
                        "--no-generate",
                        "--no-build",
                        "--heartbeat",
                        "0.05",
                        "CoreTests",
                    ],
                    cwd=fixture.outside,
                    env=environment,
                    stdout=subprocess.PIPE,
                    stderr=subprocess.PIPE,
                    start_new_session=True,
                )
                try:
                    expected_pids = [child_pid]
                    if interruption != "closed-pipe":
                        expected_pids.append(grandchild_pid)
                    self._wait_until(
                        lambda: all(path.exists() for path in expected_pids)
                    )
                    pids = [int(path.read_text()) for path in expected_pids]
                    if interruption == "interrupt":
                        os.killpg(process.pid, signal.SIGINT)
                    elif interruption == "terminate":
                        process.terminate()
                    else:
                        process.stdout.close()

                    process.wait(timeout=8)
                    normalized_status = (
                        128 - process.returncode
                        if process.returncode < 0
                        else process.returncode
                    )
                    if interruption != "closed-pipe":
                        sent = (
                            signal.SIGINT
                            if interruption == "interrupt"
                            else signal.SIGTERM
                        )
                        self.assertEqual(128 + sent, normalized_status)
                        self._wait_until(lambda: grandchild_exit.exists())
                        self.assertEqual(str(sent.value), grandchild_exit.read_text())
                    else:
                        self.assertNotEqual(0, normalized_status)
                        self._wait_until(lambda: not self._pid_exists(pids[0]))
                finally:
                    if process.poll() is None:
                        os.killpg(process.pid, signal.SIGKILL)
                        process.wait(timeout=5)
                    if process.stdout and not process.stdout.closed:
                        process.stdout.close()
                    if process.stderr and not process.stderr.closed:
                        process.stderr.close()

    def _wait_until(self, predicate, timeout=8):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            if predicate():
                return
            time.sleep(0.01)
        self.fail("condition did not become true before the deadline")

    def _pid_exists(self, pid):
        try:
            os.kill(pid, 0)
        except ProcessLookupError:
            return False
        return True

    def test_profile_preserves_test_failure_but_tolerates_report_failure(self):
        fixture = self.fixture()
        failed = fixture.run(
            "profile",
            "--tests-only",
            "--no-snapshots",
            TEST_STATUS="37",
            XCODE_OUTPUT="failed",
        )

        self.assertEqual(37, failed.returncode, failed.stdout + failed.stderr)
        self.assertIn("unit-test leg", failed.stderr)

        malformed = fixture.run(
            "profile",
            "--tests-only",
            "--no-snapshots",
            XCRUN_OUTPUT="malformed",
        )

        self.assertEqual(0, malformed.returncode, malformed.stdout + malformed.stderr)
        self.assertIn("warning: couldn't parse test results", malformed.stderr)
        self.assertIn("PROFILE WALLS", malformed.stdout)

    def test_flaky_preserves_previous_report_if_no_result_is_usable(self):
        fixture = self.fixture()
        report = fixture.root / "FLAKY_TESTS.md"
        report.write_bytes(b"last report")
        result = fixture.run("flaky", "--suite-runs", "1", XCRUN_OUTPUT="malformed")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("no usable test observations", result.stderr)
        self.assertNotIn("No flaky tests", result.stdout)
        self.assertEqual(report.read_bytes(), b"last report")

    def test_flaky_treats_test_failures_as_data_and_build_failures_as_fatal(self):
        fixture = self.fixture()
        observations = fixture.run(
            "flaky",
            "--suite-runs",
            "3",
            "--iterations",
            "2",
            XCRUN_OUTPUT="partial",
            TEST_STATUS="65",
            XCODE_OUTPUT="failed",
        )

        self.assertEqual(
            0, observations.returncode, observations.stdout + observations.stderr
        )
        self.assertIn("1 flaky test(s) detected", observations.stdout)
        self.assertIn("xcode --no-open", fixture.command_log().splitlines())
        self.assertIn(
            "suite 1/2  tight 1/2  CoreTests/ValueTests/works()", observations.stdout
        )
        self.assertIn("run_3.xcresult", observations.stderr)
        self.assertIn("Partial results", (fixture.root / "FLAKY_TESTS.md").read_text())

        build_failure = fixture.run(
            "flaky",
            "--suite-runs",
            "1",
            "--iterations",
            "2",
            "--no-update",
            BUILD_STATUS="29",
        )

        self.assertEqual(
            29, build_failure.returncode, build_failure.stdout + build_failure.stderr
        )
        self.assertIn("build failed", build_failure.stderr)


if __name__ == "__main__":
    unittest.main()
