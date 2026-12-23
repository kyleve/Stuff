"""An isolated checkout for exercising Xcode commands with simulated tools."""

import json
from pathlib import Path
import platform
import stat
import subprocess

from Tools.Tests.Support.checkout import copy_inputs


class XcodeCommandFixture:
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

        copy_inputs(__file__, self.root)
        for app in json.loads((self.root / ".github/installer-apps.json").read_text()):
            for key in ("icon", "darkIcon"):
                if relative := app.get("site", {}).get(key):
                    icon = self.root / relative
                    icon.parent.mkdir(exist_ok=True, parents=True)
                    icon.write_bytes(b"fixture")
        (self.root / ".git").mkdir()
        (self.root / "Package.swift").write_text("let package = Package()\n")
        (self.root / "Package.resolved").write_text(
            '{"pins": [{"identity": "swift-syntax"}]}'
        )
        for directory in ("Sources", "Tests"):
            (self.root / "Apple/Shared/Periscope/PeriscopeMacros" / directory).mkdir(
                parents=True
            )
        (self.root / "Apple/Apps/MrReview/Tools").mkdir(parents=True)
        (self.root / "Apple/Apps/MrReview/Tools/test.rb").write_text("# host suite\n")
        self._write_executable(
            self.root / "ide",
            "#!/bin/bash\n"
            'printf "ide %s\\n" "$*" >>"$TOOL_LOG"\n'
            'exec mise exec -- tuist generate "$@"\n',
        )
        self.expected_xcode_version = (self.root / ".xcode-version").read_text().strip()
        (self.root / "Apps").mkdir(exist_ok=True)
        ordinary = ("MrReviewCoreTests", "MrReviewUITests", "MrReviewTests")
        (self.root / "Apps/Project.swift").write_text(
            "".join(
                f'.target(name: "{name}", sources: .paths(["//Apple/Apps/MrReview/{name}/**"])),\n'
                for name in ordinary
            )
        )
        schemes = self.root / "StuffApps.xcworkspace/xcshareddata/xcschemes"
        schemes.mkdir(parents=True, exist_ok=True)
        for scheme, names in [
            ("MrReview-iOS-Tests", ordinary),
            ("MrReviewSnapshotTests", ["MrReviewUISnapshotTests"]),
        ]:
            entries = "".join(
                f'<TestableReference skipped="NO"><BuildableReference BlueprintName="{name}"/></TestableReference>'
                for name in names
            )
            (schemes / f"{scheme}.xcscheme").write_text(
                f"<Scheme><TestAction><Testables>{entries}</Testables></TestAction></Scheme>"
            )
        (self.root / "Tests").mkdir()
        (self.root / "Tests/Project.swift").write_text(
            'unitTests(name: "ExampleSnapshotTests", sources: .paths(["//Example/SnapshotTests/**"])),\n'
            'unitTests(name: "MrReviewUISnapshotTests", sources: .paths(["//Apple/Apps/MrReview/UI/SnapshotTests/**"])),\n'
        )
        self._write_executable(
            self.root / "simulator",
            "#!/bin/bash\nprintf 'fixture-udid\\n'\n",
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

    def run(self, command: str, *arguments: str, **overrides: str):
        environment = self.environment(overrides)
        return subprocess.run(
            [str(self.root / command), *arguments],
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

    def _write_executable(self, path: Path, contents: str) -> None:
        path.write_text(contents)
        path.chmod(path.stat().st_mode | stat.S_IXUSR)

    def _write_fake_tools(self) -> None:
        self._write_executable(
            self.bin / "git",
            """#!/bin/bash
if [ "$1" = "-C" ]; then shift 2; fi
if [ "$*" = "rev-parse HEAD" ]; then
  printf '%s\\n' "${FAKE_GIT_SHA:-fixture-commit}"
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
  env | grep '^TEST_RUNNER_' >>"$TOOL_LOG"
  if [ -n "${XCODE_TEST_COMMAND:-}" ]; then
    # Only the forwarded values reach the test process, without Xcode's prefix.
    settings=()
    for name in "${!TEST_RUNNER_@}"; do
      settings+=("${name#TEST_RUNNER_}=${!name}")
    done
    env -i PATH="$PATH" "${settings[@]}" "$XCODE_TEST_COMMAND" || exit $?
  fi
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
