"""Setup policy and public CLI with isolated GitHub and Fastlane processes."""

import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

from Tools.InstallerKit.installer_apps import enabled_apps
from Tools.InstallerKit.Tests.Support.registrations import (
    ROOT,
    ENROLLMENT,
    copy_settings,
    settings,
    write_json,
)

PRODUCTS = ("Where", "Throw")
SHA = "a" * 40
NEXT_SHA = "c" * 40


class SigningCommandFixture(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name).resolve() / "checkout with spaces ü"
        # The controller runs from source before any package install.
        for name in (
            "signing",
            "Tools/repository.py",
            "Tools/json_objects.py",
            "Tools/InstallerKit/signing-python.sh",
            "Tools/InstallerKit/signing_command.py",
            "Tools/InstallerKit/signing_lane.py",
            "Tools/InstallerKit/signing_profiles.py",
            "Tools/InstallerKit/signing_project.py",
            "Tools/InstallerKit/installer_setup.py",
            "Tools/InstallerKit/installer_setup_credentials.py",
            "Tools/InstallerKit/installer_setup_pr.py",
            "Tools/InstallerKit/distribution_checks.py",
            "Tools/InstallerKit/distribution_policy.py",
            "Tools/InstallerKit/workspace.py",
            "Tools/InstallerKit/installer_apps.py",
            "Tools/InstallerKit/Catalog/src/installer_catalog/__init__.py",
            "Tools/InstallerKit/Catalog/src/installer_catalog/registration.py",
        ):
            destination = self.root / name
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(ROOT / name, destination)
        (self.root / ".git").mkdir()
        (self.root / "xcode").touch(mode=0o755)
        self.source = self.root / "source checkout ü"
        self.source.mkdir()
        (self.source / "xcode").touch(mode=0o755)
        self.bin = self.root / "bin"
        self.bin.mkdir()
        (self.bin / "dirname").symlink_to("/usr/bin/dirname")
        self.log = self.root / "calls.jsonl"
        # No inherited credentials, developer tools, or real remote commands.
        key = self.root / "fixture-api-key.json"
        key.write_text(
            json.dumps(
                {
                    "key_id": "test-key",
                    "issuer_id": "test-issuer",
                    "key": "test-private-key",
                }
            )
        )
        self.env = {
            "INSTALLER_API_KEY_PATH": str(key),
            "MATCH_PASSWORD": "test-password",
            "HOME": str(self.root),
            "PATH": str(self.bin),
            "LOG": str(self.log),
            "FIXTURE_ROOT": str(self.root),
            "GH_REPO": "wrong/repository",
        }
        self.write_executable(
            "gh",
            r"""
import base64, json, os, pathlib, sys
root = pathlib.Path(os.environ['FIXTURE_ROOT'])
args = sys.argv[1:]
with open(os.environ['LOG'], 'a') as log:
    log.write(json.dumps({'tool': 'gh', 'args': args, 'gh_repo': os.environ.get('GH_REPO')}) + '\n')
if args[:2] == ['variable', 'set']:
    (root / 'enabled').write_text(json.dumps(args))
    if os.environ.get('LOST_ENABLE_REPLY'):
        print('sensitive subprocess diagnostic', file=sys.stderr)
        sys.exit(47)
elif os.environ.get('FAIL_READ'):
    print('sensitive subprocess diagnostic', file=sys.stderr)
    sys.exit(43)
elif args[:2] == ['repo', 'view']:
    print('owner/repository')
elif args[:2] == ['workflow', 'run'] or args[:2] == ['pr', 'edit']:
    (root / 'publication').write_text(json.dumps(args))
    if os.environ.get('LOST_PUBLICATION_REPLY'):
        print('sensitive subprocess diagnostic', file=sys.stderr)
        sys.exit(49)
elif '/pulls/' in args[1]:
    sha = 'b' * 40
    if os.environ.get('CHANGE_PR_AFTER_REFRESH') and (root / 'refreshed').exists():
        sha = 'c' * 40
    if os.environ.get('CHANGE_PR_AFTER_CHECKOUT') and (root / 'checkout-created').exists():
        sha = 'c' * 40
    labels = [] if os.environ.get('UNLABELED') else [{'name': 'installable'}]
    if os.environ.get('LABEL_SEQUENCE'):
        counter = root / 'pr-read-count'
        count = int(counter.read_text()) if counter.exists() else 0
        counter.write_text(str(count + 1))
        sequence = os.environ['LABEL_SEQUENCE'].split(',')
        labels = [{'name': 'installable'}] if sequence[min(count, len(sequence) - 1)] == 'present' else []
    value = {'state': 'closed' if os.environ.get('CLOSED') else 'open',
             'mergeable': False if os.environ.get('CONFLICT') else True,
             'head': {'sha': sha, 'repo': {'full_name': 'fork/repo' if os.environ.get('FORK') else 'owner/repository'}},
             'base': {'repo': {'full_name': 'owner/repository'}}, 'labels': labels}
    print(json.dumps(value))
elif '/git/trees/' in args[1]:
    print(json.dumps({'truncated': False, 'tree': [] if os.environ.get('NO_SOURCE') else [{'path': 'Throw', 'type': 'tree'}]}))
elif args[1].endswith('/commits/main'):
    print(('c' if (root / 'refreshed').exists() else 'a') * 40)
else:
    path, revision = args[1].split('/contents/')[1].split('?ref=')
    assert args[2:] == ['--jq', '.content']
    file = root / 'main' / revision / path
    if not file.is_file():
        sys.exit(44)
    print(base64.b64encode(file.read_bytes()).decode())
""",
        )
        self.write_executable(
            "git",
            r"""
import json, os, pathlib, sys
root = pathlib.Path(os.environ['FIXTURE_ROOT'])
args = sys.argv[1:]
with open(os.environ['LOG'], 'a') as log:
    log.write(json.dumps({'tool': 'git', 'args': args}) + '\n')
if os.environ.get('FAIL_GIT'):
    sys.exit(46)
if args[0] == 'clone':
    source = pathlib.Path(args[-1])
    source.mkdir()
    (source / 'xcode').touch(mode=0o755)
    (root / 'checkout-created').write_text(str(source))
if 'rev-parse' in args:
    print(('c' if os.environ.get('WRONG_SHA') else 'b') * 40)
""",
        )
        self.write_executable(
            "mise",
            r"""
import json, os, pathlib, sys
args = sys.argv[1:]
root = pathlib.Path(os.environ['FIXTURE_ROOT'])
if args[0] == 'config':
    assert pathlib.Path.cwd() == root
    print('fixture')
    sys.exit(0)
if args == ['which', 'python', '--tool=python@fixture']:
    print(sys.executable)
    sys.exit(0)
with open(os.environ['LOG'], 'a') as log:
    log.write(json.dumps({'tool': 'mise', 'args': args, 'gemfile': os.environ.get('BUNDLE_GEMFILE')}) + '\n')
if args == ['install'] or 'refresh' in args:
    stage = 'install' if args == ['install'] else 'refresh'
    for change in (root / stage).rglob('*.json'):
        change.replace(root / change.relative_to(root / stage))
if args == ['install'] and os.environ.get('REMOVE_XCODE'):
    (pathlib.Path.cwd() / 'xcode').unlink()
if args == ['install'] and os.environ.get('FAIL_INSTALL'):
    sys.exit(45)
if 'refresh' in args:
    if not (os.environ.get('MATCH_PASSWORD') and os.environ.get('INSTALLER_API_KEY_PATH')):
        sys.exit(40)
    if os.environ.get('KILL_REFRESH'):
        os.kill(os.getpid(), 15)
    if os.environ.get('FAIL_REFRESH'):
        sys.exit(42)
    (root / 'refreshed').write_text(json.dumps(args))
""",
        )

    def write_executable(self, name, content):
        path = self.bin / name
        # Every command except the controller’s frozen bundle must run without signing credentials.
        guard = """
import os, sys
if sys.argv[1:4] != ['exec', '--', 'bundle']:
    if {'MATCH_PASSWORD', 'INSTALLER_API_KEY_PATH', 'GH_REPO'} & os.environ.keys():
        sys.exit(41)
"""
        path.write_text(f"#!{sys.executable}\n" + guard + content)
        path.chmod(0o755)

    def command(self, *arguments, overrides=None):
        return subprocess.run(
            [str(self.root / "signing"), *arguments],
            cwd="/tmp",
            env={**self.env, **(overrides or {})},
            capture_output=True,
            text=True,
        )

    def calls(self):
        return (
            [json.loads(line) for line in self.log.read_text().splitlines()]
            if self.log.exists()
            else []
        )

    def assert_no_mutations(self):
        self.assertFalse((self.root / "refreshed").exists())
        self.assertFalse((self.root / "enabled").exists())
        self.assertTrue(
            all(
                call["tool"] == "gh" and call["args"][0] in ("repo", "api")
                for call in self.calls()
            )
        )


class SigningHelpTests(SigningCommandFixture):
    def test_setup_help_needs_only_the_interpreter(self):
        result = self.command(
            "setup",
            "--help",
            overrides={"MATCH_PASSWORD": "", "INSTALLER_API_KEY_PATH": "/missing"},
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("--dry-run", result.stdout)
        self.assertEqual(result.stderr, "")
        self.assertEqual(self.calls(), [])


class InstallerSetupTests(SigningCommandFixture):
    def setUp(self):
        super().setUp()
        self.main = self.root / "main" / SHA
        self.updated_main = self.root / "main" / NEXT_SHA
        self.checkouts = (self.root, self.main, self.updated_main)
        for directory in self.checkouts:
            copy_settings(directory, "Throw")

    def include_where_record(self):
        # Resolving Throw reads every app record but only Throw's signing rules.
        path = settings("Where") / "app.json"
        record = json.loads((ROOT / path).read_text())
        for directory in self.checkouts:
            write_json(directory / ENROLLMENT, PRODUCTS)
            write_json(directory / path, record)

    def test_invalid_arguments_and_ci_precede_github_and_fastlane(self):
        cases = [
            ("setup", "--app", "missing"),
            ("archive", "--app", "missing", "--output", str(self.root / "new")),
            ("setup", "--app", "throw", "--source", "/missing"),
            ("setup", "--app", "throw", "--output", "/tmp/out"),
            ("refresh", "--app", "throw", "--dry-run"),
            ("setup", "--app", "throw", "--pr", "0"),
            ("setup", "--app", "throw", "--pr", "295", "--source", str(self.source)),
            ("refresh", "--app", "throw", "--pr", "295"),
        ]
        for args in cases:
            with self.subTest(args=args):
                result = self.command(*args)
                self.assertEqual(result.returncode, 1, result.stderr)
                self.assertIn("error:", result.stderr)
                self.assertEqual(result.stdout, "")
                self.assertEqual(self.calls(), [])
        result = self.command("setup", "--app", "throw", overrides={"CI": ""})
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("local only", result.stderr)
        self.assertEqual(self.calls(), [])

    def test_dry_run_uses_exact_main_and_ignores_gh_repo(self):
        self.include_where_record()
        result = self.command(
            "setup", "--app", "throw", "--source", str(self.source), "--dry-run"
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("THROW_DISTRIBUTION_ENABLED=true", result.stdout)
        self.assertIn(str(self.source), result.stdout)
        self.assertIn("Dry run", result.stdout)
        self.assertEqual(result.stderr, "")
        self.assert_no_mutations()
        self.assertTrue(all(call["gh_repo"] is None for call in self.calls()))
        self.assert_registration_reads("Throw", SHA, self.calls())

    def assert_registration_reads(self, product, revision, calls):
        paths = [
            ENROLLMENT,
            *(settings(p) / "app.json" for p in PRODUCTS),
            settings(product) / "signing.json",
        ]
        requests = [call["args"][1] for call in calls if call["args"][0] == "api"]
        self.assertEqual(requests.count("repos/owner/repository/commits/main"), 1)
        self.assertCountEqual(
            [path for path in requests if "/contents/" in path],
            [
                f"repos/owner/repository/contents/{path}?ref={revision}"
                for path in paths
            ],
        )

    def test_both_registrations_must_be_merged_before_refresh(self):
        for name, change in (
            ("app.json", {"name": "Throw Dev"}),
            ("signing.json", {"scheme": "Throw Beta"}),
        ):
            with self.subTest(file=name):
                path = self.main / settings("Throw") / name
                original = json.loads(path.read_text())
                write_json(path, {**original, **change})
                result = self.command("setup", "--app", "throw")
                self.assertEqual(result.returncode, 1, result.stderr)
                self.assertIn("Merge this app", result.stderr)
                self.assert_no_mutations()
                write_json(path, original)

    def test_same_settings_in_a_different_product_cannot_enable_distribution(self):
        (self.main / settings("Throw").parent).rename(
            self.main / settings("Moved").parent
        )
        write_json(self.main / ENROLLMENT, ["Moved"])
        result = self.command("setup", "--app", "throw")
        self.assertEqual(result.returncode, 1, result.stderr)
        self.assertIn("Merge this app", result.stderr)
        self.assert_no_mutations()

    def test_same_id_claimed_by_a_second_product_stops_setup(self):
        self.include_where_record()
        other = self.main / settings("Where") / "app.json"
        write_json(other, {**json.loads(other.read_bytes()), "id": "throw"})
        result = self.command("setup", "--app", "throw")
        self.assertEqual(result.returncode, 1, result.stderr)
        self.assertIn("invalid app registrations", result.stderr)
        self.assert_no_mutations()

    def test_read_failure_preserves_status_without_raw_diagnostics(self):
        result = self.command(
            "setup", "--app", "throw", overrides={"FAIL_READ": "true"}
        )
        self.assertEqual(result.returncode, 43)
        self.assertIn("repository access", result.stderr)
        self.assertNotIn("sensitive", result.stderr)
        self.assert_no_mutations()

    def test_malformed_remote_registration_fails_closed(self):
        write_json(self.main / ENROLLMENT, {"invalid": True})
        result = self.command("setup", "--app", "throw")
        self.assertEqual(result.returncode, 1)
        self.assertIn("invalid app registrations", result.stderr)
        self.assertNotIn("Traceback", result.stderr)
        self.assert_no_mutations()

    def test_repeated_remote_field_cannot_match_a_clean_controller(self):
        path = self.main / settings("Throw") / "signing.json"
        # Keeping only the last value would silently restore the expected scheme.
        path.write_text('{"scheme":"Other",' + path.read_text()[1:])
        result = self.command("setup", "--app", "throw")
        self.assertEqual(result.returncode, 1, result.stderr)
        self.assertIn("invalid app registrations", result.stderr)
        self.assert_no_mutations()

    def test_missing_enrollment_on_main_stops_before_refresh(self):
        (self.main / ENROLLMENT).unlink()
        result = self.command("setup", "--app", "throw")
        self.assertEqual(result.returncode, 44, result.stderr)
        self.assertIn("merged into main", result.stderr)
        self.assert_no_mutations()

    def test_refresh_failure_never_enables_distribution(self):
        result = self.command(
            "setup", "--app", "throw", overrides={"FAIL_REFRESH": "true"}
        )
        self.assertEqual(result.returncode, 42)
        self.assertIn("enable variable was not changed", result.stderr)
        self.assertFalse((self.root / "enabled").exists())
        self.assertFalse(any(call["args"][0] == "variable" for call in self.calls()))

    def test_main_change_after_refresh_prevents_enable(self):
        # Unknown fields matter too. Python dictionary equality would accept this.
        for root, value in (
            (self.root, True),
            (self.main, True),
            (self.updated_main, 1),
        ):
            path = root / settings("Throw") / "app.json"
            write_json(
                path, {**json.loads(path.read_text()), "future": {"flag": value}}
            )
        result = self.command("setup", "--app", "throw")
        self.assertEqual(result.returncode, 1)
        self.assertIn("Signing refreshed", result.stderr)
        self.assertIn("Merge this app", result.stderr)
        self.assertTrue((self.root / "refreshed").exists())
        self.assertFalse((self.root / "enabled").exists())

    def test_lost_enable_reply_reports_uncertain_write(self):
        result = self.command(
            "setup", "--app", "throw", overrides={"LOST_ENABLE_REPLY": "true"}
        )
        self.assertEqual(result.returncode, 47)
        self.assertIn(
            "write to THROW_DISTRIBUTION_ENABLED was not confirmed", result.stderr
        )
        self.assertNotIn("sensitive", result.stderr)
        self.assertTrue((self.root / "refreshed").exists())
        self.assertTrue((self.root / "enabled").exists())
        self.assertFalse((self.root / "publication").exists())

    def test_success_refreshes_selected_source_then_enables_only_selected_app(self):
        for directory in self.checkouts:
            copy_settings(directory, *PRODUCTS)
            path = directory / settings("Throw") / "app.json"
            value = {**json.loads(path.read_text()), "id": "throw-dev"}
            # File formatting and key order may differ without changing the app.
            path.write_text(
                json.dumps(value, indent=2, sort_keys=directory != self.root)
            )
        for app, product in (("throw-dev", "Throw"), ("where", "Where")):
            with self.subTest(app=app):
                result = self.command(
                    "setup", "--app", app, "--source", str(self.source)
                )
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(result.stderr, "")
                self.assertIn("setup does not publish or install", result.stdout)
                refreshed = json.loads((self.root / "refreshed").read_text())
                self.assertIn(f"app:{app}", refreshed)
                self.assertIn(f"source:{self.source}", refreshed)
                enabled = json.loads((self.root / "enabled").read_text())
                self.assertEqual(
                    enabled,
                    [
                        "variable",
                        "set",
                        "THROW_DEV_DISTRIBUTION_ENABLED"
                        if app == "throw-dev"
                        else "WHERE_DISTRIBUTION_ENABLED",
                        "--body",
                        "true",
                        "--repo",
                        "owner/repository",
                    ],
                )
                self.assertEqual(
                    [a.id for a in enabled_apps({enabled[2]: enabled[4]}, self.root)],
                    [app],
                )
                calls = self.calls()
                self.assertEqual(calls[-1]["args"], enabled)
                [refresh_index] = [
                    index
                    for index, call in enumerate(calls)
                    if "refresh" in call["args"]
                ]
                self.assert_registration_reads(
                    product, NEXT_SHA, calls[refresh_index + 1 :]
                )
                self.assertTrue(
                    all(
                        call["gemfile"] == str(self.root / "Gemfile")
                        for call in calls
                        if call["tool"] == "mise"
                    )
                )
                self.log.unlink()

    def test_invalid_product_stops_before_github_or_fastlane(self):
        path = self.root / settings("Throw") / "signing.json"
        value = json.loads(path.read_text())
        value["product"] = "Where"
        path.write_text(json.dumps(value))
        result = self.command("setup", "--app", "throw")
        self.assertEqual(result.returncode, 1)
        self.assertIn("does not match", result.stderr)
        self.assertEqual(self.calls(), [])

    def test_pr_dry_run_needs_no_credentials_and_only_reads(self):
        result = self.command(
            "setup",
            "--app",
            "throw",
            "--pr",
            "295",
            "--dry-run",
            overrides={"MATCH_PASSWORD": "", "INSTALLER_API_KEY_PATH": "/missing"},
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("PR #295", result.stdout)
        self.assertIn("all enabled apps", result.stdout)
        self.assert_no_mutations()
        self.assertFalse((self.root / "checkout-created").exists())

    def test_ineligible_prs_never_prepare_or_enable(self):
        for flag in ("FORK", "CLOSED", "CONFLICT", "NO_SOURCE"):
            with self.subTest(flag=flag):
                result = self.command(
                    "setup", "--app", "throw", "--pr", "295", overrides={flag: "true"}
                )
                self.assertEqual(result.returncode, 1, result.stderr)
                self.assert_no_mutations()
                self.assertFalse((self.root / "checkout-created").exists())

    def change_during(self, operation, path, **changes):
        value = json.loads((self.root / path).read_text())
        write_json(self.root / operation / path, {**value, **changes})

    def test_changed_signing_scheme_during_install_stops_before_refresh(self):
        self.change_during(
            "install", settings("Throw") / "signing.json", scheme="Changed"
        )
        result = self.command("setup", "--app", "throw", "--pr", "295")
        self.assertEqual(result.returncode, 1, result.stderr)
        self.assertIn("registrations changed", result.stderr)
        self.assertFalse((self.root / "refreshed").exists())
        self.assertFalse((self.root / "enabled").exists())

    def test_changed_controller_entry_during_refresh_stops_before_enablement(self):
        self.change_during("refresh", settings("Throw") / "app.json", name="Changed")
        result = self.command("setup", "--app", "throw")
        self.assertEqual(result.returncode, 1, result.stderr)
        self.assertIn("registrations changed", result.stderr)
        self.assertTrue((self.root / "refreshed").exists())
        self.assertFalse((self.root / "enabled").exists())

    def test_pr_success_cleans_checkout_and_dispatches_without_removing_label(self):
        self.include_where_record()
        self.change_during("install", settings("Where") / "app.json", name="Unrelated")
        result = self.command("setup", "--app", "throw", "--pr", "295")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("Requested PR #295 publication", result.stdout)
        source = Path((self.root / "checkout-created").read_text())
        self.assertFalse(source.parent.exists())
        refreshed = json.loads((self.root / "refreshed").read_text())
        self.assertIn(f"source:{source}", refreshed)
        publication = json.loads((self.root / "publication").read_text())
        self.assertEqual(
            publication,
            [
                "workflow",
                "run",
                "installer-distribution.yml",
                "--repo",
                "owner/repository",
                "--ref",
                "main",
                "-f",
                "pull_request=295",
            ],
        )
        self.assertFalse(any("--remove-label" in call["args"] for call in self.calls()))
        self.assertNotIn(
            "test-password", result.stdout + result.stderr + self.log.read_text()
        )

    def test_unlabeled_pr_gets_one_label_event_and_no_dispatch(self):
        result = self.command(
            "setup", "--app", "throw", "--pr", "295", overrides={"UNLABELED": "true"}
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        publication = json.loads((self.root / "publication").read_text())
        self.assertEqual(
            publication,
            [
                "pr",
                "edit",
                "295",
                "--repo",
                "owner/repository",
                "--add-label",
                "installable",
            ],
        )

    def test_pr_preparation_failures_clean_up_without_enabling(self):
        for flag, status in (
            ("FAIL_GIT", 46),
            ("WRONG_SHA", 1),
            ("FAIL_INSTALL", 45),
            ("REMOVE_XCODE", 1),
            ("CHANGE_PR_AFTER_CHECKOUT", 1),
            ("FAIL_REFRESH", 42),
            ("KILL_REFRESH", 143),
        ):
            with self.subTest(flag=flag):
                result = self.command(
                    "setup", "--app", "throw", "--pr", "295", overrides={flag: "true"}
                )
                self.assertEqual(result.returncode, status, result.stderr)
                self.assertFalse((self.root / "enabled").exists())
                self.assertFalse((self.root / "publication").exists())
                if flag == "REMOVE_XCODE":
                    self.assertIn("executable ./xcode", result.stderr)
                    self.assertFalse((self.root / "refreshed").exists())
                marker = self.root / "checkout-created"
                if marker.exists():
                    self.assertFalse(Path(marker.read_text()).parent.exists())
                    marker.unlink()

    def test_changed_pr_after_refresh_never_enables_or_dispatches(self):
        result = self.command(
            "setup",
            "--app",
            "throw",
            "--pr",
            "295",
            overrides={"CHANGE_PR_AFTER_REFRESH": "true"},
        )
        self.assertEqual(result.returncode, 1, result.stderr)
        self.assertIn("enable variable was not changed", result.stderr)
        self.assertTrue((self.root / "refreshed").exists())
        self.assertFalse((self.root / "enabled").exists())
        self.assertFalse((self.root / "publication").exists())

    def test_lost_dispatch_reply_reports_enablement_and_preserves_status(self):
        result = self.command(
            "setup",
            "--app",
            "throw",
            "--pr",
            "295",
            overrides={"LOST_PUBLICATION_REPLY": "true"},
        )
        self.assertEqual(result.returncode, 49, result.stderr)
        self.assertTrue((self.root / "publication").exists())
        self.assertIn(
            "distribution is enabled, but publication was not confirmed", result.stderr
        )
        self.assertTrue((self.root / "enabled").exists())
        self.assertNotIn("sensitive", result.stderr)
        self.assertFalse(
            Path((self.root / "checkout-created").read_text()).parent.exists()
        )

    def test_label_observed_during_setup_cannot_be_restored_after_removal(self):
        for sequence, enabled in (
            ("absent,present,absent", False),
            ("absent,absent,present,absent", True),
        ):
            with self.subTest(sequence=sequence):
                result = self.command(
                    "setup",
                    "--app",
                    "throw",
                    "--pr",
                    "295",
                    overrides={"LABEL_SEQUENCE": sequence},
                )
                self.assertEqual(result.returncode, 1, result.stderr)
                self.assertTrue((self.root / "refreshed").exists())
                self.assertEqual((self.root / "enabled").exists(), enabled)
                self.assertFalse((self.root / "publication").exists())
                self.assertFalse(
                    any(
                        call["args"][:2] in (["pr", "edit"], ["workflow", "run"])
                        for call in self.calls()
                    )
                )
                self.assertFalse(
                    Path((self.root / "checkout-created").read_text()).parent.exists()
                )
                self.assertIn(
                    "No build was requested"
                    if enabled
                    else "enable variable was not changed",
                    result.stderr,
                )
                (self.root / "pr-read-count").unlink()

    def test_label_added_during_setup_uses_dispatch_when_it_remains_present(self):
        result = self.command(
            "setup",
            "--app",
            "throw",
            "--pr",
            "295",
            overrides={"LABEL_SEQUENCE": "absent,present,present,present"},
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        publication = json.loads((self.root / "publication").read_text())
        self.assertEqual(publication[:2], ["workflow", "run"])
        self.assertFalse(
            any(call["args"][:2] == ["pr", "edit"] for call in self.calls())
        )

    def test_missing_noninteractive_password_stops_before_mutations(self):
        result = self.command(
            "setup", "--app", "throw", "--pr", "295", overrides={"MATCH_PASSWORD": ""}
        )
        self.assertEqual(result.returncode, 1, result.stderr)
        self.assertIn("hidden prompt", result.stderr)
        self.assert_no_mutations()
        self.assertFalse((self.root / "checkout-created").exists())
