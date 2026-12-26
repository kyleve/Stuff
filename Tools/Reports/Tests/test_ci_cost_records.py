"""Exercise diagnostics with untrusted, missing and stale provider output."""

from contextlib import contextmanager
from io import BytesIO
import json
import stat
import subprocess
import sys
import unittest
from unittest.mock import patch
from urllib.error import HTTPError
import warnings
from zipfile import ZipFile, ZipInfo

from Tools.Reports.Sources import ci_cost_records as records


JOB = "cda1fcab-2034-480a-a4af-602af1e2b18d"
ARTIFACT = {"id": 42, "expired": False, "size_in_bytes": 100}
ITEM = {
    "path": "comparison/builder-decision.json",
    "url": "https://output.circle-artifacts.com/file",
}


def archive(*pairs):
    data = BytesIO()
    with ZipFile(data, "w") as output, warnings.catch_warnings():
        warnings.filterwarnings("ignore", message="Duplicate name")
        for name, content in pairs:
            output.writestr(name, content)
    return data.getvalue()


class ArtifactTests(unittest.TestCase):
    def test_download_stops_at_byte_limit_and_failed_command_propagates(self):
        self.assertEqual(
            records._download([sys.executable, "-c", "print(100)"], 2), b""
        )
        with self.assertRaises(subprocess.CalledProcessError):
            records._download([sys.executable, "-c", "raise SystemExit(2)"], 10)

    def test_expired_or_large_actions_artifact_is_never_downloaded(self):
        with patch.object(records, "_download") as download:
            for item in (
                dict(ARTIFACT, expired=True),
                dict(ARTIFACT, size_in_bytes=records.MAX_ARCHIVE + 1),
            ):
                self.assertEqual(records.github_records(item, ("preview.json",)), {})
            download.assert_not_called()

    def test_exact_named_regular_members_only(self):
        link = ZipInfo("preview.json")
        link.external_attr = stat.S_IFLNK << 16
        member = ("preview.json", '{"version":1}')
        for data in (
            b"not an archive",
            archive(member, member),
            archive((link, "{}")),
            archive(("nested/preview.json", "{}")),
            archive(("../preview.json", "{}")),
            archive(("preview.json", '{"version":1,"version":1}')),
            archive(("preview.json", " " * records.MAX_RECORD + "{}")),
        ):
            with (
                self.subTest(size=len(data)),
                patch.object(records, "_download", return_value=data),
            ):
                self.assertEqual(
                    records.github_records(ARTIFACT, ("preview.json",)), {}
                )
        with patch.object(records, "_download", return_value=archive(member)):
            self.assertEqual(
                records.github_records(ARTIFACT, ("preview.json",)),
                {"preview.json": {"version": 1}},
            )

    @contextmanager
    def circle(self, *entries):
        with (
            patch.object(
                records, "_download", return_value=json.dumps(entries).encode()
            ),
            patch.object(records, "build_opener") as opener,
        ):
            yield opener.return_value.open

    def test_never_follow_ambiguous_or_untrusted_artifact_urls(self):
        for entries in (
            (ITEM, ITEM),
            (dict(ITEM, path="builder-decision.json"),),
            (dict(ITEM, url="https://example.org"),),
        ):
            with self.circle(*entries) as fetch:
                self.assertEqual(
                    records.circle_records(JOB, ("builder-decision.json",)), {}
                )
                fetch.assert_not_called()

    def test_malformed_and_expired_records_are_unknown_but_transport_failure_aborts(
        self,
    ):
        with self.circle(ITEM) as fetch:
            fetch.return_value = BytesIO(b'{"version":1}')
            self.assertEqual(
                records.circle_records(JOB, ("builder-decision.json",)),
                {"builder-decision.json": {"version": 1}},
            )
            fetch.return_value = BytesIO(b'{"version":1,"version":2}')
            self.assertEqual(
                records.circle_records(JOB, ("builder-decision.json",)), {}
            )
            fetch.side_effect = HTTPError(ITEM["url"], 410, "gone", {}, BytesIO())
            self.assertEqual(
                records.circle_records(JOB, ("builder-decision.json",)), {}
            )
            fetch.side_effect = HTTPError(ITEM["url"], 503, "offline", {}, BytesIO())
            with self.assertRaisesRegex(OSError, "HTTP 503"):
                records.circle_records(JOB, ("builder-decision.json",))

    def test_site_decisions_remain_readable_across_the_worker_change(self):
        for reason in ("sites", "web", "mosaic"):
            for provider, stage, scope in (
                ("github", "classification", reason),
                ("circleci", "setup", "skip"),
                ("circleci", "continuation", "skip"),
            ):
                with self.subTest(stage=stage, reason=reason):
                    identity = dict(provider=provider, checkout="a" * 40, attempt=JOB)
                    record = dict(
                        identity,
                        version=1,
                        policy_revision=identity["checkout"],
                        stage=stage,
                        requested_scope=scope,
                        reason=reason,
                        examples=[],
                    )
                    self.assertEqual(
                        records.decision(record, identity, {stage}, "example"),
                        records.Decision(stage, scope, reason, (), "example"),
                    )

    def test_mismatched_scope_unknown_reason_or_unsafe_paths_are_not_attributed(self):
        identity = dict(provider="circleci", checkout="a" * 40, attempt=JOB)
        record = dict(
            identity,
            version=1,
            policy_revision="a" * 40,
            stage="setup",
            requested_scope="full",
            reason="invalid_policy",
            examples=["file"],
        )
        for provider, stage in (("circleci", "setup"), ("github", "classification")):
            entry = dict(record, provider=provider, stage=stage, reason="unsafe_mode")
            result = records.decision(
                entry, dict(identity, provider=provider), {stage}, "example"
            )
            self.assertTrue(result.fallback)

        for changes in (
            {"version": True},
            {"requested_scope": "skip"},
            {"stage": "builder"},
            {"attempt": "other"},
            {"policy_revision": "b" * 40},
            {"reason": "future_reason"},
            {"examples": ["../file"]},
            {"examples": ["x" * 241]},
            {"examples": ["x"] * 6},
        ):
            self.assertIsNone(
                records.decision({**record, **changes}, identity, {"setup"}, "example")
            )
        self.assertTrue(
            records.decision(record, identity, {"setup"}, "example").fallback
        )
