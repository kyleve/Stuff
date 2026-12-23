"""Exercise the web worker against an isolated PR merge and fake tools."""

from contextlib import redirect_stderr
import io
import json
from pathlib import Path
import shutil
import signal
import subprocess
import tempfile
import time
import unittest
from unittest import mock
from uuid import uuid4

from Tools.CI.Sources import ci_observation, web_evidence, web_worker
from Tools.CI.Sources.ci_changes import classify_diff
from Tools.CI.Sources.ci_routing import web_plan
from Tools.Tests.Support.git_repository import GitRepository
from Tools.CI.Sources.web_selection import (
    playwright_projects,
    workspaces,
)
from Tools.repository import repository_root


class WebWorkerTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        temp = tempfile.TemporaryDirectory(prefix="worker ü ")
        cls.addClassCleanup(temp.cleanup)
        cls.temp = Path(temp.name).resolve()
        cls.root = cls.temp / "merge"
        cls.root.mkdir()
        repo = GitRepository(cls.root)
        source = repository_root(__file__)
        for package in workspaces(source).values():
            for name in ("package.json", "playwright.config.ts"):
                path = Path(package["path"]) / name
                if (source / path).exists():
                    repo.write(path, (source / path).read_text())
        for name in ("package.json", "Tools/CI/Sources/ci_npm_shell.sh"):
            shutil.copy(source / name, cls.root / name)
        package = json.loads((cls.root / "package.json").read_text())
        package["workspaces"].append("Web/Fourth")
        repo.write("package.json", json.dumps(package))
        repo.write(
            "Web/Fourth/package.json",
            json.dumps(
                {
                    "name": "@example/fourth",
                    "scripts": {
                        "check": "check",
                        "test:unit": "unit",
                        "test:browser": "playwright test",
                    },
                    "browserProjects": [{"name": "touch", "browserName": "webkit"}],
                }
            ),
        )
        cls.png = cls.root / web_worker.SNAPSHOTS.replace("*", "reference")
        cls.png.parent.mkdir(parents=True)
        cls.png.write_bytes(b"\x89PNG\r\n\x1a\n")
        repo.write(
            ".github/installer-apps.json",
            '[{"id":"where","name":"Where","bundleIdentifier":"com.stuff.where"}]',
        )
        cls.base = repo.commit()
        cls.repo = repo
        # Preserve npm's nested result by calling the real script shell.
        mise = cls.temp / "mise"
        mise.write_text("""#!/bin/bash
echo "$*" >> "$CI_WEB_OUTPUT/commands"
if [[ "$1 $2 $3 $4" == "exec -- npm run" ]]; then
    cd Web/InstallerKit || exit 1
    export npm_package_name="$7" npm_lifecycle_event="$5"
    exec "$npm_config_script_shell" -c 'exit "${STATUS:-0}"'
fi
""")
        mise.chmod(0o755)

    def setUp(self):
        self.out = Path(tempfile.mkdtemp(dir=self.temp)) / "comparison"
        self.assignment = self.out.parent / "web-assignment.json"
        self.select("stuff-installer-site")

    def select(self, site=None):
        repo = self.repo
        repo.git("checkout", "--detach", self.base)
        path = (
            workspaces(self.root)[site]["path"] + "/src/page.ts"
            if site
            else "package-lock.json"
        )
        repo.write(path, "// publication input")
        revision = repo.commit()
        tree = repo.git("rev-parse", "HEAD^{tree}")
        merge = repo.git(
            "commit-tree", tree, "-p", self.base, "-p", revision, "-m", "merge"
        )
        repo.git("checkout", "--detach", merge)
        route = classify_diff(
            self.root, self.base, revision, pull_request=True, checkout=merge
        )
        preview = web_plan(
            self.root,
            base=self.base,
            revision=revision,
            checkout=merge,
            selection=route.selection,
        )
        self.setup = web_evidence.assignment(
            preview,
            repository="owner/repo",
            event="pull_request",
            pr="9",
            base=self.base,
            revision=revision,
            tree=tree,
            config=revision,
            policy="v1",
            pipeline_id=str(uuid4()),
            setup_job_id=str(uuid4()),
        )
        self.env = web_evidence.worker_identity(self.setup, str(uuid4()), str(uuid4()))
        self.env.pop("CI_WEB_TREE")
        self.env.update(
            PATH=f"{self.temp}:/usr/bin:/bin",
            TMPDIR=str(self.temp),
            CIRCLECI="true",
            CI_EVENT="pull_request",
            CI_VALIDATION_SCOPE="full"
            if not site
            else "candidate"
            if route.run_native
            else "skip",
            CI_HEAD_SHA=self.setup["revision"],
            CI_PR_NUMBER="9",
            CI_BASE_SHA=self.setup["base"],
        )

    def test_deleting_the_pages_group_cannot_claim_coverage_elsewhere(self):
        self.select(web_worker.MOSAIC)
        for key in ("inventory", "integrations", "expected"):
            self.setup[key].remove("python:group:Pages")
        self.assertEqual(self.invoke(), 1)
        self.assertIn("inventory disagrees", self.errors.getvalue())
        self.assertFalse((self.out / "commands").exists())

    def invoke(self, *, started=None):
        self.assignment.write_text(json.dumps(self.setup))
        args = [
            "--assignment",
            str(self.assignment),
            "--output",
            str(self.out),
            "--started",
            str(int(time.time()) if started is None else started),
        ]
        self.errors = io.StringIO()
        with (
            mock.patch.object(web_worker, "repository_root", return_value=self.root),
            mock.patch("sys.platform", "darwin"),
            redirect_stderr(self.errors),
        ):
            status = web_worker.main(args, self.env)
        self.record = json.loads((self.out / "web.json").read_text())
        return status

    def test_installer_records_real_npm_children_without_browsers(self):
        self.assertEqual(self.invoke(), 0, self.errors.getvalue())
        web_evidence.validate_worker(
            self.setup,
            self.record,
            self.env["CIRCLE_WORKFLOW_ID"],
            self.env["CIRCLE_WORKFLOW_JOB_ID"],
        )
        self.assertEqual(
            (self.out / "commands").read_text().splitlines(),
            [
                "trust .mise.toml",
                "install node",
                "exec -- npm ci",
                "exec -- npm run check --workspace stuff-installer-site",
                "exec -- npm run test:unit --workspace stuff-installer-site",
            ],
        )
        with self.assertRaises(FileExistsError):
            self.invoke()

    def test_nested_status_survives_shell_and_prevents_success(self):
        self.env["STATUS"] = "19"
        self.assertEqual(self.invoke(), 19)
        self.assertFalse(self.record["verified"])
        row = json.loads((self.out / "suite-results.jsonl").read_text())
        self.assertEqual(row["status"], "failure")
        self.assertEqual(row["attempt"]["CI_WEB_TREE"], self.setup["tree"])
        self.assertNotIn("GITHUB_JOB", row["attempt"])

    def test_setup_time_is_subtracted_from_the_wall_budget(self):
        self.assertEqual(self.invoke(started=int(time.time()) - 1800), 1)
        self.assertEqual(self.record["error"], "TimeoutError")
        self.assertFalse((self.out / "commands").exists())
        with (
            mock.patch("time.time", return_value=1500),
            mock.patch("signal.setitimer") as timer,
        ):
            with web_worker.wall_budget(100):
                self.assertEqual(timer.call_args.args[1], 400)
            self.assertEqual(timer.call_args.args[1], 0)

    def test_timeout_stops_the_whole_child_process_group(self):
        with mock.patch("subprocess.Popen") as popen, mock.patch("os.killpg") as kill:
            child = popen.return_value
            child.wait.side_effect = [TimeoutError(), -9]
            with self.assertRaises(TimeoutError):
                web_worker.run(self.root, self.env, "npm", "ci")
            self.assertTrue(popen.call_args.kwargs["start_new_session"])
            kill.assert_called_once_with(child.pid, signal.SIGKILL)
            self.assertEqual(child.wait.call_count, 2)

    def test_dirty_merge_cannot_run_under_the_clean_tree_identity(self):
        reference = self.png.read_bytes()
        try:
            self.png.write_bytes(b"edited")
            self.assertNotEqual(self.invoke(), 0)
            self.assertFalse((self.out / "commands").exists())
            self.assertFalse(self.record["verified"])
        finally:
            self.png.write_bytes(reference)

    @mock.patch("sys.platform", "darwin")
    def test_identity_and_inventory_mismatches_block_install(self):
        for key, value in (
            ("CI_PR_NUMBER", "8"),
            ("CI_SETUP_JOB_ID", str(uuid4())),
            ("GITHUB_ACTIONS", "true"),
            ("CI_BASE_SHA", "c" * 40),
        ):
            with self.subTest(key=key), self.assertRaises(ValueError):
                web_worker.verify_checkout(
                    self.root,
                    self.setup,
                    {**self.env, key: value, "CI_WEB_OUTPUT": str(self.out)},
                )
        for key in ("inventory", "expected"):
            self.setup[key].remove("npm:stuff-installer-site:check")
        self.assertEqual(self.invoke(), 1)
        self.assertIn("inventory disagrees", self.errors.getvalue())
        self.assertFalse((self.out / "commands").exists())

    def test_missing_or_pointer_references_block_rendering(self):
        reference = self.png.read_bytes()
        try:
            for value in (None, b"version https://git-lfs.github.com/spec/v1\n"):
                self.png.unlink(missing_ok=True)
                if value:
                    self.png.write_bytes(value)
                with self.subTest(value=value), self.assertRaises(ValueError):
                    web_worker.hydrate(self.root, mock.Mock())
        finally:
            self.png.write_bytes(reference)

    def test_editor_runs_publication_once_when_tool_tests_is_not_assigned(self):
        self.select(web_worker.MOSAIC)
        calls = self.run_assigned()
        commands = [args for args, _ in calls]
        self.assertEqual(commands.count((*web_worker.OBSERVE, "tools", "python")), 1)
        self.assertEqual(self.record["executed"].count("python:group:Pages"), 1)

    def run_assigned(self):
        projects = playwright_projects(self.root)
        calls = []

        def run(root, env, *args, **overrides):
            calls.append((args, overrides))
            if "test:browser" in args:
                name = args[args.index("--workspace") + 1]
                tests = [
                    {"projectName": project, "results": [{"status": "passed"}]}
                    for project in projects[name]
                ]
                Path(overrides["PLAYWRIGHT_JSON_OUTPUT_FILE"]).write_text(
                    json.dumps({"specs": [{"id": "test", "tests": tests}]})
                )
            elif "tools" in args:
                self.assertEqual(overrides["CI_TOOL_GROUPS"], "Pages")
                for suite in ci_observation.PUBLICATION:
                    ci_observation.record(suite, "success", env)
            elif args[: len(web_worker.OBSERVE)] == web_worker.OBSERVE:
                suite = args[len(web_worker.OBSERVE) + 1]
                ci_observation.record(suite, "success", env)
                if suite == "flyover:command":
                    self.assertEqual(overrides["FLYOVER_UNITS_IN_WEB_JOB"], "true")
            elif "build" in args:
                self.assertEqual(args[args.index("--workspace") + 1], web_worker.MOSAIC)
                self.assertEqual(
                    args[args.index("--base-url") + 1],
                    "https://kyleve.github.io/Stuff/subway-tile/",
                )
                self.assertEqual(Path(args[-1]).parts[-2:], ("Stuff", "subway-tile"))
            elif "--workspace" in args:
                ci_observation.record(f"npm:{args[-1]}:{args[-3]}", "success", env)

        with (
            mock.patch.object(web_worker, "run", side_effect=run),
            mock.patch.object(web_worker, "ThreadingHTTPServer"),
        ):
            self.assertEqual(self.invoke(), 0, self.errors.getvalue())
        self.assertEqual(self.record["executed"], self.setup["expected"])
        return calls

    def test_one_install_with_a_scoped_fourth_site_and_original_site_setup(self):
        self.select()
        calls = self.run_assigned()
        commands = [args for args, _ in calls]
        self.assertNotIn("python:group:Pages", self.record["executed"])
        self.assertEqual(commands.count((*web_worker.NPM, "ci")), 1)
        self.assertEqual(sum("build" in args for args in commands), 1)
        self.assertEqual(
            commands.count(
                (
                    *web_worker.NPX,
                    "playwright",
                    "install",
                    "--only-shell",
                    "chromium",
                    "webkit",
                )
            ),
            1,
        )
        self.assertIn(
            ("git", "lfs", "pull", f"--include={web_worker.SNAPSHOTS}", "--exclude="),
            commands,
        )
        browser = [(args, env) for args, env in calls if "test:browser" in args]
        self.assertEqual(
            [args[args.index("--workspace") + 1] for args, _ in browser],
            sorted(playwright_projects(self.root)),
        )
        self.assertEqual(
            next(
                env["MOSAIC_URL"] for args, env in browser if web_worker.MOSAIC in args
            ),
            "http://127.0.0.1:4398/Stuff/subway-tile/",
        )
        reports = {Path(env["PLAYWRIGHT_JSON_OUTPUT_FILE"]) for _, env in browser}
        self.assertEqual(len(reports), len(browser))
        self.assertTrue(all(report.parent == self.out for report in reports))
        for args, _ in browser:
            self.assertIn("--workers=2", args)

    def test_dropping_flyover_commands_from_the_inventory_blocks_install(self):
        self.select(web_worker.FLYOVER)
        for key in ("inventory", "expected", "integrations"):
            for suite in ci_observation.FLYOVER:
                self.setup[key].remove(suite)
        self.assertEqual(self.invoke(), 1)
        self.assertIn("inventory disagrees", self.errors.getvalue())
        self.assertFalse((self.out / "commands").exists())

    def test_suppressing_the_export_in_both_lists_still_blocks_install(self):
        self.select(web_worker.FLYOVER)
        for key in ("expected", "integrations"):
            self.setup[key].remove("flyover:command")
        self.assertEqual(self.invoke(), 1)
        self.assertFalse((self.out / "commands").exists())

    def test_flyover_browser_failure_preserves_result(self):
        self.select(web_worker.FLYOVER)

        def fail_browser(root, env, *args, **overrides):
            self.assertNotIn("lfs", args)
            if "test:browser" in args:
                Path(overrides["PLAYWRIGHT_JSON_OUTPUT_FILE"]).write_text("failure")
                raise subprocess.CalledProcessError(2, args)

        with mock.patch.object(web_worker, "run", side_effect=fail_browser):
            self.assertEqual(self.invoke(), 2)
        self.assertFalse(self.record["verified"])
        self.assertEqual((self.out / "browser-0.json").read_text(), "failure")
