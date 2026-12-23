"""Exercise ./test selection against an isolated Git repository and fake developer tools."""

import json
import os
import shutil
import subprocess
import tempfile
import unittest

from Tools.repository import checkout_reader, repository_root, web_workspaces
from Tools.Tests.Support.checkout import copy_input
from Tools.Tests.Support.native_manifests import manifests
from Tools.Tests.Support.xcode_command import XcodeCommandFixture


class SelectionCommandFixture(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.fixture = XcodeCommandFixture(self.temporary.name)
        self.root = self.fixture.root
        self.git_binary = shutil.which("git")
        (self.fixture.bin / "git").unlink()
        (self.fixture.bin / "git").symlink_to(self.git_binary)
        package, project = manifests()
        # Public command fixtures need the actual host suite known to the runner.
        package["targets"][-1]["name"] = "PeriscopeMacrosTests"
        self.write("Tests/Project.swift", project)
        self.write(
            "Apps/Project.swift",
            """
let appScheme = Scheme(buildAction: .buildAction(targets: ["App"]))
let project = Project(
    targets: [
        .target(name: "Where", product: .app, sources: .paths(["//Apple/Apps/Where/App/Sources/**"])),
        .target(name: "Plugin", product: .bundle, sources: .paths(["//Plugin/Sources/**"])),
        .target(name: "App", product: .app, sources: .paths(["//App/Sources/**"]),
                resources: [.glob(pattern: "//App/Resources/**")],
                dependencies: [
                    .target(name: "Plugin", condition: .when([.catalyst])),
                    .external(name: "UI", condition: .when([.ios])),
                ]),
        .target(name: "AppTests", product: .unitTests, sources: .paths(["//App/Tests/**"]),
                dependencies: [.target(name: "App")]),
    ],
)
""",
        )
        (self.root / "package-fixture.json").write_text(json.dumps(package))
        self.fixture._write_executable(
            self.fixture.bin / "swift",
            """#!/bin/bash
printf 'swift %s\\n' "$*" >>"$TOOL_LOG"
if [ "${PACKAGE_STATUS:-0}" != 0 ]; then exit "$PACKAGE_STATUS"; fi
cat package-fixture.json
""",
        )
        self.git("init", "-q")
        self.git("config", "user.name", "Test")
        self.git("config", "user.email", "test@example.invalid")
        copy_input(self.root, "package.json")
        workspaces = web_workspaces(checkout_reader(repository_root(__file__)))
        for workspace in workspaces.values():
            site = workspace["path"]
            copy_input(self.root, f"{site}/package.json")
            if "test:browser" in workspace["scripts"]:
                copy_input(self.root, f"{site}/playwright.config.ts")
        (self.root / ".gitignore").write_text(
            "home/\ncommands.log\n*.xcresult/\ntest work/\ntemporary files/\n__pycache__/\n"
        )
        self.write("Shared/UI/Tests/Support/TestStore.swift", "old")
        self.write("Tools/Tests/README.md", "Shared fixtures")
        self.write(
            "Tools/Pages/Tests/test_pages.py",
            "import unittest\nclass Publication(unittest.TestCase):\n"
            "    def test_catalog(self): print('verified Pages')\n",
        )
        self.write(
            ".circleci/Tests/test_helper.py", "print('discovered helper tests')\n"
        )
        self.fixture._write_executable(
            self.root / "snapshot-shards",
            '#!/bin/bash\nprintf "snapshot-shards %s\\n" "$*" >>"$TOOL_LOG"\n',
        )
        self.fixture._write_executable(
            self.root / "prototype",
            '#!/bin/bash\nprintf "prototype %s\\n" "$*" >>"$TOOL_LOG"\n',
        )
        self.fixture._write_executable(
            self.root / "tla-check",
            """#!/bin/bash
{
    printf 'tla-check'
    printf ' [%s]' "$@"
    printf '\\n'
} >>"$TOOL_LOG"
echo 'checker output'
if [ "${CHECKER_STATUS:-0}" = interrupt ]; then kill -INT "$$"; fi
if [ "${CHECKER_STATUS:-0}" != 0 ]; then echo 'checker failed' >&2; fi
exit "${CHECKER_STATUS:-0}"
""",
        )
        self.git("add", ".")
        self.git("commit", "-qm", "base")
        self.git("branch", "base")

    def git(self, *arguments):
        return subprocess.run(
            [self.git_binary, *arguments],
            cwd=self.root,
            capture_output=True,
            text=True,
            env={
                **os.environ,
                "GIT_CONFIG_NOSYSTEM": "1",
                "GIT_CONFIG_GLOBAL": os.devnull,
            },
            check=True,
        ).stdout.strip()

    def write(self, relative, contents):
        path = self.root / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(contents)

    def preview(self, *arguments):
        result = self.fixture.run(
            "test", "--dry-run", "--json", "--base", "base", *arguments
        )
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertFalse(self.fixture.test_work.exists())
        self.assertNotIn("xcodebuild", self.fixture.command_log())
        self.assertNotIn("mise ", self.fixture.command_log())
        self.assertNotIn("xcrun", self.fixture.command_log())
        return json.loads(result.stdout)
