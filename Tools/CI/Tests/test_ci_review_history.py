import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

from Tools import repository
from Tools.CI import ci_review_history as history


SERIES = "Plans/2026-12-06-example"
FIRST = f"{SERIES}/review/versions/first"
SOURCE = f"{FIRST}/files/README.md.source"


class GitRepository:
    def __init__(self, root):
        self.root = Path(root)
        self.git("init", "-b", "main")
        self.git("config", "user.name", "CI Test")
        self.git("config", "user.email", "ci@example.test")
        (self.root / "Tools/CI").mkdir(parents=True)
        shutil.copyfile(repository.__file__, self.root / "Tools/repository.py")
        self.write("README.md", "Original documentation\n")
        self.base = self.commit()
        self.git("switch", "-c", "topic")

    def git(self, *args):
        return subprocess.check_output(
            [
                "git",
                "-c",
                "core.hooksPath=/dev/null",
                "-c",
                "commit.gpgsign=false",
                *args,
            ],
            cwd=self.root,
            stderr=subprocess.PIPE,
            text=True,
        ).strip()

    def write(self, name, content):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content)

    def commit(self):
        self.git("add", "--all")
        self.git("commit", "--quiet", "-m", "Fixture commit")
        return self.git("rev-parse", "HEAD")


class ReviewHistoryTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="Review history ü ")
        self.addCleanup(temporary.cleanup)
        self.repo = GitRepository(temporary.name)
        self.root = self.repo.root
        self.repo.write(f"{SERIES}/README.md", "Current overview")
        self.repo.write(f"{FIRST}/README.md", "Initial scope")
        self.repo.write(SOURCE, "Archived bytes")
        self.first = self.repo.commit()
        self.timeline([self.page([])])

    @staticmethod
    def page(heads, more=False):
        items = {
            "nodes": [{"beforeCommit": {"oid": h}} for h in heads],
            "pageInfo": {"hasNextPage": more},
        }
        return {"data": {"repository": {"pullRequest": {"timelineItems": items}}}}

    def timeline(self, pages):
        self.executable(
            "gh",
            f"import sys\nassert '--paginate' in sys.argv\nprint({json.dumps(pages)!r})",
        )

    def pr(self, head, **fields):
        return {
            "action": "opened",
            "repository": {"full_name": "fixture/example"},
            "number": 7,
            "pull_request": {"base": {"sha": self.repo.base}, "head": {"sha": head}},
            **fields,
        }

    def run_command(self, *args, event="pull_request", payload=None):
        shutil.copyfile(history.__file__, self.root / "Tools/CI/ci_review_history.py")
        event_file = self.root / ".git/event.json"
        event_file.write_text(json.dumps(payload or self.pr(self.first)))
        return subprocess.run(
            [sys.executable, "-m", "Tools.CI.ci_review_history", *args],
            cwd=self.root,
            env={
                **os.environ,
                "PYTHONPATH": "",
                "PATH": f"{self.root}/.git/bin:{os.environ['PATH']}",
                "GITHUB_EVENT_NAME": event,
                "GITHUB_EVENT_PATH": str(event_file),
                "REVIEW_FETCH_TOKEN": "private-fixture",
            },
            text=True,
            capture_output=True,
        )

    def executable(self, name, source):
        path = self.root / ".git/bin" / name
        path.parent.mkdir(exist_ok=True)
        path.write_text("#!/usr/bin/env python3\n" + source)
        path.chmod(0o755)

    def test_reopened_pr_cannot_forget_a_previous_force_pushed_archive(self):
        self.repo.git("switch", "main")
        self.repo.write("later.md", "Ordinary edit after the replacement")
        head = self.repo.commit()
        self.timeline([self.page([], more=True), self.page([self.first])])
        result = self.run_command(payload=self.pr(head, action="reopened"))
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("removed or rewritten", result.stderr)

    def test_missing_or_incomplete_timeline_fails_closed(self):
        for pages in ([], [self.page([], more=True)], [{"errors": ["denied"]}]):
            self.timeline(pages)
            result = self.run_command()
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("Cannot verify", result.stderr)

    def test_first_baseline_without_history_needs_no_build(self):
        self.repo.git("switch", "main")
        self.executable("swift", "raise SystemExit(1)")
        result = self.run_command(payload=self.pr(self.repo.base))
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("empty baseline", result.stdout)

    def test_schedule_checks_the_triggering_commit_when_main_has_advanced(self):
        self.repo.write(SOURCE, "Overwritten")
        latest = self.repo.commit()
        self.repo.git("update-ref", "refs/remotes/origin/main", latest)
        self.executable(
            "swift",
            f"""
from pathlib import Path
import sys
assert sys.argv[-2] == "check-all"
assert (Path(sys.argv[-1]) / "{SOURCE}").read_text() == "Archived bytes"
print("verified the original archive")
""",
        )
        payload = {"schedule": "0 5 * * *"}
        self.repo.git("switch", "--detach", self.first)
        earlier = self.run_command(event="schedule", payload=payload)
        self.assertEqual(earlier.returncode, 0, earlier.stderr)
        self.assertIn("verified the original archive", earlier.stdout)
        self.repo.git("switch", "--detach", latest)
        rewritten = self.run_command(event="schedule", payload=payload)
        self.assertNotEqual(rewritten.returncode, 0)
        self.assertIn("removed or rewritten", rewritten.stderr)

    def test_discussion_without_versions_exports_and_only_allows_appends(self):
        self.repo.git("switch", "-c", "discussion", self.repo.base)
        self.repo.write(f"{SERIES}/README.md", "Live")
        paths = [f"{SERIES}/review/{kind}/one.md" for kind in ("threads", "guidance")]
        evidence = f"{SERIES}/review/evidence/figure.source"
        self.repo.write(evidence, "Image")
        for path in paths:
            self.repo.write(path, "First")
        first = self.repo.commit()
        for path in paths:
            self.repo.write(path, "First and second")
        second = self.repo.commit()
        history.verify_lineage(self.root, "push", {"before": first, "after": second})
        with tempfile.TemporaryDirectory() as folder:
            self.assertTrue(history.export(self.root, second, Path(folder)))
            self.assertEqual((Path(folder) / evidence).read_text(), "Image")
            for path in paths:
                self.assertEqual((Path(folder) / path).read_text(), "First and second")
        parent = second
        for path in [*paths, evidence]:
            self.repo.write(path, "Image plus" if path == evidence else "Rewritten")
            child = self.repo.commit()
            with self.assertRaisesRegex(ValueError, "removed or rewritten"):
                history.verify_lineage(
                    self.root, "push", {"before": parent, "after": child}
                )
            parent = child

    def test_completion_status_recognizes_repository_forms_and_skips_examples(self):
        for field in [
            "Status: complete",
            "**Status: complete.**",
            "- **Status** · complete",
            "* **Status:** complete",
            "**Status** — `complete`.",
            "**Status** `complete`",
        ]:
            self.assertTrue(history.complete_status(field.encode()), field)
        self.assertFalse(
            history.complete_status(
                b"~~~md\nStatus: complete\n~~~\n```\n**Status** `complete`\n```\n- Status: executing"
            )
        )

    def test_new_completion_needs_a_matching_claim_even_without_versions(self):
        self.repo.git("switch", "-c", "claims", self.repo.base)
        self.repo.write(f"{SERIES}/README.md", "Overview")
        self.repo.write(f"{SERIES}/01-existing.md", "- Status: complete")
        previous = self.repo.commit()
        self.repo.write(f"{SERIES}/review/threads/question.md", "Open")
        adopted = self.repo.commit()
        self.assertEqual(history.new_claims(self.root, adopted, [previous]), [])
        self.repo.write(f"{SERIES}/04aa-work.md", "**Status** — `complete`.")
        missing = self.repo.commit()
        with self.assertRaisesRegex(ValueError, "matching review check"):
            history.new_claims(self.root, missing, [adopted])
        path = f"{SERIES}/review/checks/example.json"
        self.repo.write(
            path,
            json.dumps(
                dict(
                    decision="completion",
                    scope="04aa-work.md",
                    github=dict(evidence=[]),
                )
            ),
        )
        checked = self.repo.commit()
        self.assertEqual(
            history.new_claims(self.root, checked, [adopted]),
            [(SERIES.split("/")[1], "example")],
        )
        self.repo.write(f"{SERIES}/review/threads/question.md", "Open again")
        later = self.repo.commit()
        self.assertEqual(history.new_claims(self.root, later, [checked]), [])
        self.repo.write(path, "rewritten")
        rewritten = self.repo.commit()
        with self.assertRaisesRegex(ValueError, "removed or rewritten"):
            history.verify_lineage(
                self.root, "push", {"before": later, "after": rewritten}
            )

    def test_staged_claim_uses_live_plan_blobs_and_propagates_claim_rejection(self):
        self.repo.write(
            f"{SERIES}/review/checks/example.json",
            json.dumps(dict(decision="signOff", github=dict(evidence=[]))),
        )
        self.repo.write(f"{SERIES}/01-page.md", "Reviewed")
        self.repo.git("add", "Plans")
        self.repo.write(f"{SERIES}/01-page.md", "Unstaged")
        self.executable(
            "swift",
            f"""
import sys
from pathlib import Path
if "check-claim" in sys.argv:
    root, series, claim = sys.argv[-3:]
    assert (Path(root) / "{SERIES}/01-page.md").read_text() == "Reviewed"
    assert claim == "example"
    raise SystemExit("invalid live claim")
""",
        )
        result = self.run_command("--staged")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("invalid live claim", result.stderr)

    def record_decision(self, name, *, decision="signOff", expected="Resolved"):
        self.repo.write(
            f"{SERIES}/review/checks/{name}.json",
            json.dumps(
                dict(
                    decision=decision,
                    scope="04aa-work.md",
                    github=dict(evidence=[]),
                    expected=expected,
                )
            ),
        )

    def check_exported_events(self):
        self.executable(
            "swift",
            f"""
import json, os, sys
from pathlib import Path
assert "REVIEW_FETCH_TOKEN" not in os.environ
if "check-claim" in sys.argv:
    root, series, claim = sys.argv[-3:]
    folder = Path(root) / "{SERIES}/review"
    check = json.loads((folder / "checks" / (claim + ".json")).read_text())
    events = (folder / "threads/question.md").read_text()
    if events != check["expected"]:
        raise SystemExit("Invalid or stale claim: " + claim)
    print("checked", claim, events)
""",
        )

    def squash_event(self, head):
        self.repo.git("switch", "main")
        # The merge may include changes absent from the PR head.
        self.repo.write("unrelated.md", "Main advanced")
        base = self.repo.commit()
        self.repo.git("switch", "-c", "predicted")
        self.repo.git("merge", "--no-ff", "-m", "PR merge", head)
        predicted = self.repo.git("rev-parse", "HEAD^{tree}")
        self.repo.git("switch", "main")
        self.repo.git("merge", "--squash", head)
        landed = self.repo.commit()
        self.assertEqual(predicted, self.repo.git("rev-parse", "HEAD^{tree}"))
        payload = dict(
            repository={"full_name": "fixture/example"},
            ref="refs/heads/main",
            before=base,
            after=landed,
        )
        self.merged_pr(payload, head)
        return payload

    def merged_pr(self, payload, head, *, replaced=(), **changes):
        landed = payload["after"]
        repository = payload["repository"]
        pr = dict(
            number=7,
            state="closed",
            merged_at="today",
            merge_commit_sha=landed,
            base=dict(repo=repository, ref="main"),
            head=dict(repo=repository, sha=head),
        )
        pr.update(changes)
        self.executable(
            "gh",
            f"""
import sys
if sys.argv[2] == "graphql":
    assert "number=7" in sys.argv
    print({json.dumps([self.page(replaced)])!r})
else:
    assert sys.argv[2] == "repos/fixture/example/commits/{landed}/pulls?per_page=2"
    print({json.dumps([pr])!r})
""",
        )

    def test_squash_replays_verified_introduction_and_rejects_unrelated_history(self):
        self.check_exported_events()
        thread = f"{SERIES}/review/threads/question.md"
        self.repo.write(thread, "Resolved")
        self.record_decision("original")
        introduction = self.repo.commit()
        self.repo.write(thread, "Resolved and reopened")
        head = self.repo.commit()
        payload = self.squash_event(head)
        self.repo.git("switch", "predicted")
        self.timeline([self.page([])])
        event = self.pr(head)
        event["pull_request"]["base"]["sha"] = payload["before"]
        result = self.run_command(payload=event)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("checked original Resolved", result.stdout)
        self.repo.git("switch", "main")
        self.merged_pr(payload, head)
        result = self.run_command(event="push", payload=payload)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout.strip(), "checked original Resolved")

        # The same tree on a forced update has no trustworthy merge evidence.
        result = self.run_command(event="push", payload={**payload, "forced": True})
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Invalid or stale claim: original", result.stderr)

        for candidate, changes in [
            (introduction, {}),  # Merging this head would yield another tree.
            (head, {"merge_commit_sha": introduction}),
            (head, {"base": {"ref": "other", "repo": payload["repository"]}}),
        ]:
            with self.subTest(candidate=candidate, changes=changes):
                self.merged_pr(payload, candidate, **changes)
                result = self.run_command(event="push", payload=payload)
                self.assertNotEqual(result.returncode, 0)
                self.assertIn("Invalid or stale claim: original", result.stderr)

    def test_squash_includes_force_pushed_heads_when_checking_preservation(self):
        self.check_exported_events()
        self.repo.git("switch", "-c", "discarded")
        self.repo.write(f"{SERIES}/review/guidance/old.md", "Preserve this")
        discarded = self.repo.commit()
        self.repo.git("switch", "topic")
        self.repo.write(f"{SERIES}/review/threads/question.md", "Resolved")
        self.record_decision("original")
        head = self.repo.commit()
        payload = self.squash_event(head)
        self.merged_pr(payload, head, replaced=[discarded])
        result = self.run_command(event="push", payload=payload)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("removed or rewritten", result.stderr)

    def test_squash_cannot_backdate_a_new_claim_to_a_valid_earlier_state(self):
        self.check_exported_events()
        thread = f"{SERIES}/review/threads/question.md"
        self.repo.write(thread, "Resolved")
        self.repo.commit()
        self.repo.write(thread, "Resolved and reopened")
        self.record_decision("forged")
        head = self.repo.commit()
        payload = self.squash_event(head)
        result = self.run_command(event="push", payload=payload)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Invalid or stale claim: forged", result.stderr)

    def test_new_completion_must_still_be_current_when_the_pr_lands(self):
        self.check_exported_events()
        thread = f"{SERIES}/review/threads/question.md"
        self.repo.write(thread, "Resolved")
        self.repo.write(f"{SERIES}/04aa-work.md", "**Status** `complete`")
        self.record_decision("original", decision="completion")
        self.repo.commit()
        self.repo.write(thread, "Resolved and reopened")
        stale = self.repo.commit()
        result = self.run_command(payload=self.pr(stale))
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Invalid or stale claim: original", result.stderr)

        latest = "Resolved and reopened and resolved again"
        self.repo.write(thread, latest)
        self.record_decision("fresh", decision="completion", expected=latest)
        head = self.repo.commit()
        payload = self.squash_event(head)
        result = self.run_command(event="push", payload=payload)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("checked original Resolved", result.stdout)
        self.assertIn("checked fresh " + latest, result.stdout)

    def test_displaced_head_with_a_later_clock_cannot_supersede_a_new_completion(self):
        self.check_exported_events()
        thread = f"{SERIES}/review/threads/question.md"
        self.repo.git("switch", "-c", "displaced")
        self.repo.write(thread, "Resolved")
        self.repo.write(f"{SERIES}/04aa-work.md", "Status: complete")
        self.record_decision("original", decision="completion")
        with patch.dict(os.environ, GIT_COMMITTER_DATE="2026-01-02T12:00:00Z"):
            displaced = self.repo.commit()
        self.repo.git("switch", "topic")
        latest = "Resolved and reopened and resolved again"
        with patch.dict(os.environ, GIT_COMMITTER_DATE="2026-01-01T12:00:00Z"):
            self.repo.git("cherry-pick", displaced)
            self.repo.write(thread, latest)
            self.record_decision("fresh", decision="completion", expected=latest)
            head = self.repo.commit()
            payload = self.squash_event(head)
        self.merged_pr(payload, head, replaced=[displaced])
        pushed = self.run_command(event="push", payload=payload)

        self.repo.git("switch", "predicted")
        self.timeline([self.page([displaced])])
        event = self.pr(head)
        event["pull_request"]["base"]["sha"] = payload["before"]
        proposed = self.run_command(payload=event)
        for event, result in (("pull_request", proposed), ("push", pushed)):
            with self.subTest(event=event):
                self.assertEqual(result.returncode, 0, result.stderr)
                # Replay both copies of the original and recheck only the fresh
                # receipt against the proposed or landed merge.
                self.assertEqual(result.stdout.count("checked original Resolved"), 2)
                self.assertEqual(result.stdout.count("checked fresh " + latest), 2)

    def test_pr_merge_and_matching_squash_preserve_both_parents(self):
        self.repo.git("switch", "main")
        self.repo.write(f"{SERIES}/README.md", "Current overview")
        self.repo.write(f"{SERIES}/review/versions/sibling/README.md", "Sibling")
        main = self.repo.commit()
        self.repo.git("merge", "--no-ff", "-m", "PR merge", "topic")
        merged = self.repo.git("rev-parse", "HEAD")
        event = self.pr(self.first)
        event["pull_request"]["base"]["sha"] = main
        self.assertEqual(
            history.verify_lineage(self.root, "pull_request", event), merged
        )
        self.repo.git("switch", "-c", "landed", main)
        self.repo.git("merge", "--squash", "topic")
        squash = self.repo.commit()
        self.assertEqual(
            self.repo.git("rev-parse", "HEAD^{tree}"),
            self.repo.git("rev-parse", merged + "^{tree}"),
        )
        self.assertEqual(
            history.verify_lineage(
                self.root, "push", {"before": main, "after": squash}
            ),
            squash,
        )

    def test_reverted_intermediate_rewrite_fails_even_with_identical_final_tree(self):
        self.repo.write(SOURCE, "Changed")
        rewritten = self.repo.commit()
        self.repo.write(SOURCE, "Archived bytes")
        self.repo.write("app.py", "also code")
        latest = self.repo.commit()
        event = self.pr(latest, action="synchronize", before=self.first)
        with self.assertRaisesRegex(ValueError, rewritten):
            history.verify_lineage(self.root, "pull_request", event)
        with self.assertRaisesRegex(ValueError, rewritten):
            history.verify_lineage(
                self.root, "push", {"before": self.first, "after": latest}
            )
        self.repo.git("update-ref", "refs/remotes/origin/main", self.first)
        with self.assertRaisesRegex(ValueError, rewritten):
            history.verify_lineage(self.root, "workflow_dispatch", {})

    def test_missing_each_required_piece_of_evidence_fails(self):
        for event, payload in (
            ("pull_request", self.pr(self.first, action="synchronize")),
            (
                "pull_request",
                self.pr(self.first, action="synchronize", before="a" * 40),
            ),
            ("push", {"before": "0" * 40, "after": self.first}),
            ("push", {"before": self.repo.base, "after": self.repo.base}),
        ):
            with self.subTest(event=event, payload=payload):
                result = self.run_command(event=event, payload=payload)
                self.assertNotEqual(result.returncode, 0)
                self.assertIn("Cannot verify", result.stderr)
                self.assertNotIn("private-fixture", result.stderr)

    def test_shallow_history_is_unknown_even_if_both_endpoint_trees_exist(self):
        self.repo.git("clone", "--depth=1", "--no-local", ".", "shallow")
        with self.assertRaisesRegex(ValueError, "full checkout"):
            history.verify_lineage(
                self.root / "shallow", "pull_request", self.pr(self.first)
            )

    def test_fetches_force_pushed_previous_head_and_rejects_whole_series_deletion(self):
        self.repo.git("switch", "main")
        self.repo.write("README.md", "Replacement branch")
        replacement = self.repo.commit()
        self.repo.git("clone", "--no-local", "--single-branch", ".", "fresh")
        event = self.pr(replacement, action="synchronize", before=self.first)
        with self.assertRaisesRegex(ValueError, "removed or rewritten"):
            history.verify_lineage(self.root / "fresh", "pull_request", event)

    def test_rejected_previous_branch_is_checked_even_after_force_push_restores_bytes(
        self,
    ):
        self.repo.write(SOURCE, "Changed")
        rewritten = self.repo.commit()
        self.repo.write(SOURCE, "Archived bytes")
        previous = self.repo.commit()
        self.repo.git("switch", "-c", "replacement", self.first)
        event = self.pr(self.first, action="synchronize", before=previous)
        with self.assertRaisesRegex(ValueError, rewritten):
            history.verify_lineage(self.root, "pull_request", event)

    def test_staged_check_uses_blobs_and_propagates_validator_failure(self):
        self.executable(
            "swift",
            f"""
import os, sys
from pathlib import Path
assert "REVIEW_FETCH_TOKEN" not in os.environ
assert sys.argv[-3:-1] == ["mr-review-check", "check-all"]
root = Path(sys.argv[-1])
assert (root / "{SOURCE}").read_text() == "Archived bytes"
assert not (root / "{SERIES}/loose.md").exists()
print("verified staged bytes")
""",
        )
        self.repo.write(SOURCE, "Unstaged damage")
        self.repo.write(f"{SERIES}/loose.md", "Working copy only")
        result = self.run_command("--staged")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("verified staged bytes", result.stdout)
        self.executable("swift", "raise SystemExit(7)")
        self.assertNotEqual(self.run_command("--staged").returncode, 0)
        self.repo.git("add", SOURCE)
        self.assertIn("removed or rewritten", self.run_command("--staged").stderr)

    def test_first_capture_with_missing_staged_bytes_is_exported_incomplete(self):
        self.repo.git("rm", "--cached", SOURCE)
        tree = self.repo.git("write-tree")
        with tempfile.TemporaryDirectory() as folder:
            destination = Path(folder)
            self.assertTrue(history.export(self.root, tree, destination))
            self.assertTrue((destination / FIRST / "README.md").is_file())
            self.assertFalse((destination / SOURCE).exists())

    def test_forbids_executable_and_symlink_archive_entries(self):
        self.repo.git("update-index", "--chmod=+x", SOURCE)
        with self.assertRaisesRegex(ValueError, "Unexpected archive"):
            history.inventory(self.root, self.repo.git("write-tree"))
        source = self.root / SOURCE
        source.unlink()
        source.symlink_to("../README.md")
        self.repo.git("add", SOURCE)
        with self.assertRaisesRegex(ValueError, "Unexpected archive"):
            history.inventory(self.root, self.repo.git("write-tree"))

    def test_linux_path_checks_exact_export_and_propagates_failure(self):
        self.executable(
            "docker",
            f"""
import os, sys
from pathlib import Path
assert "REVIEW_FETCH_TOKEN" not in os.environ
assert sys.argv[1:3] == ["run", "--rm"]
assert sys.argv[-1] == "test"
archive = next(item for item in sys.argv if item.endswith(":/archive:ro"))
assert (Path(archive.removesuffix(":/archive:ro")) / "{SOURCE}").is_file()
print("checked archive mount")
raise SystemExit(3)
""",
        )
        result = self.run_command("--linux", "--test")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("checked archive mount", result.stdout)

    def test_merge_that_discards_the_topic_archive_is_rejected(self):
        self.repo.git("switch", "main")
        self.repo.write("README.md", "Main advanced")
        base = self.repo.commit()
        self.repo.git("merge", "-s", "ours", "--no-ff", "-m", "Bad merge", "topic")
        event = self.pr(self.first)
        event["pull_request"]["base"]["sha"] = base
        with self.assertRaisesRegex(ValueError, "removed or rewritten"):
            history.verify_lineage(self.root, "pull_request", event)

    def test_unrelated_checkout_cannot_stand_in_for_event_head(self):
        self.repo.git("switch", "main")
        result = self.run_command()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Cannot verify", result.stderr)

    def test_coordinated_manifest_and_source_rewrite_is_still_a_rewrite(self):
        self.repo.write(f"{FIRST}/inventory.json", "new checksums")
        self.repo.write(SOURCE, "same name, new content")
        latest = self.repo.commit()
        with self.assertRaisesRegex(ValueError, "removed or rewritten"):
            history.verify_lineage(
                self.root, "push", {"before": self.first, "after": latest}
            )
