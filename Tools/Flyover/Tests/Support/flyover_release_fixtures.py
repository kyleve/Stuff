"""In-memory GitHub state for publication, Pages and retention tests."""

from copy import deepcopy
import hashlib
import json
from pathlib import Path
import subprocess

from Tools.Flyover.flyover_apps import FlyoverApp
from Tools.Flyover.flyover_bundle import Capture
from Tools.Flyover.flyover_releases import GitHub
from Tools.Flyover.Tests.Support.flyover_bundle_support import SHA
from Tools.Testing.circleci_distribution_fixtures import PIPELINE

WHERE = FlyoverApp("where", "Where", "WhereTests/Atlas/export()")
REVIEW = FlyoverApp("mrreview", "Mr Review", "ReviewTests/Atlas/export()")


class ReleaseStore(GitHub):
    def __init__(self):
        super().__init__("owner/repo")
        self.head = SHA
        self.refs = {}
        self.rows = {}
        self.assets = {}
        self.pages = 0
        self.deleted = []
        self.run = {
            "id": 12,
            "run_attempt": 1,
            "head_branch": "main",
            "head_sha": SHA,
            "status": "completed",
            "event": "schedule",
            "path": ".github/workflows/flyover-daily.yml",
        }

    def add(self, capture: Capture, data: bytes, *, published="2026-12-26T12:00:00Z"):
        self.refs[capture.tag] = capture.commit
        body = json.dumps(
            {
                "tag": capture.tag,
                "run": "12",
                "attempt": "1",
                "pipeline": PIPELINE,
                "size": len(data),
                "digest": "sha256:" + hashlib.sha256(data).hexdigest(),
            }
        )
        row = self._draft(capture.tag, body)
        row.update(draft=published is None, published_at=published)
        self._store(row, data)
        return row

    def _draft(self, tag, body):
        identifier = max(self.rows, default=0) + 1
        row = self.rows[identifier] = {
            "id": identifier,
            "tag_name": tag,
            "prerelease": True,
            "body": body,
            "draft": True,
            "published_at": None,
            "assets": [],
        }
        return row

    def _store(self, row, data):
        identifier = row["id"] + 100
        self.assets[identifier] = data
        row["assets"] = [
            {
                "id": identifier,
                "name": "capture.zip",
                "state": "uploaded",
                "size": len(data),
                "digest": "sha256:" + hashlib.sha256(data).hexdigest(),
            }
        ]

    def _run(self, *args, output=subprocess.PIPE):
        if args[0] == "api" and args[1].startswith("https://uploads.github.com/"):
            assert args[1].endswith("/assets?name=capture.zip")
            row = self.rows[int(args[1].split("/")[-2])]
            assert row["draft"] and not row["assets"] and "POST" in args
            self._store(row, Path(args[args.index("--input") + 1]).read_bytes())
        elif args[:3] == ("workflow", "run", "installer-pages.yml"):
            self.pages += 1
        elif args[0] == "api" and "/releases/assets/" in args[1]:
            output.write(self.assets[int(args[1].split("/")[-1])])
        else:
            raise AssertionError(args)

    def api(self, path, *options):
        def ref(name, sha):
            return {"ref": "refs/" + name, "object": {"type": "commit", "sha": sha}}

        if path == "git/ref/heads/main":
            return ref("heads/main", self.head)
        if path == "git/matching-refs/tags/flyover-":
            return [[ref("tags/" + name, sha) for name, sha in self.refs.items()]]
        if path == "git/refs" and "POST" in options:
            tag = options[options.index("-f") + 1].removeprefix("ref=refs/tags/")
            if tag in self.refs:
                raise ValueError("tag already exists")
            self.refs[tag] = options[-1].removeprefix("sha=")
            return ref("tags/" + tag, self.refs[tag])
        if path.startswith("git/ref/tags/"):
            return ref(
                path.removeprefix("git/ref/"),
                self.refs[path.removeprefix("git/ref/tags/")],
            )
        if path.startswith("git/refs/tags/") and "DELETE" in options:
            del self.refs[path.removeprefix("git/refs/tags/")]
            return
        if path == "releases" and "POST" in options:
            fields = {}
            for index in range(0, len(options), 2):
                flag, value = options[index : index + 2]
                if flag in ("-f", "-F"):
                    key, text = value.split("=", 1)
                    fields[key] = json.loads(text) if flag == "-F" else text
            tag = fields["tag_name"]
            assert self.refs[tag] == fields["target_commitish"]
            assert fields["draft"] is True and fields["prerelease"] is True
            assert fields["make_latest"] == "false"
            return deepcopy(self._draft(tag, fields["body"]))
        if path == "releases?per_page=100":
            assert "--paginate" in options and "--slurp" in options
            rows = deepcopy(list(self.rows.values()))
            return [rows[:1], rows[1:]]
        if path.startswith("releases/"):
            identifier = int(path.split("/")[1])
            if "DELETE" in options:
                self.deleted.append(identifier)
                del self.rows[identifier]
                return
            row = self.rows[identifier]
            if "PATCH" in options:
                assert (
                    row["draft"]
                    and row["assets"]
                    and "draft=false" in options
                    and "make_latest=false" in options
                )
                row.update(draft=False, published_at="2026-12-26T13:00:00Z")
            return deepcopy(row)
        if path == "actions/runs/12/attempts/1":
            return self.run
        raise AssertionError(path)
