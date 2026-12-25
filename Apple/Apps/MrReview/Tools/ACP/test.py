"""Offline policy and checkout boundary regressions for the host suite."""

import json
import os
import select
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

HERE = Path(__file__).resolve().parent
READER = [sys.executable, "-I", str(HERE / "checkout.py")]
WRAPPER = HERE / "review-codex"


class ReviewPolicy(unittest.TestCase):
    def setUp(self):
        workspace = tempfile.TemporaryDirectory(prefix="Review ü ")
        self.addCleanup(workspace.cleanup)
        self.home = Path(workspace.name).resolve()
        self.repo = self.home / "repo"
        self.repo.mkdir()
        self.env = {"PATH": "/usr/bin:/bin", "HOME": str(self.home)}
        self.git("init", "-q")
        folder = self.repo / "docs"
        folder.mkdir()
        (folder / "guide.txt").write_text("first\nold\n")
        (self.repo / "binary").write_bytes(b"hidden\0data")
        self.git("add", ".")
        (folder / "guide.txt").write_text("first\nworking text\n")
        (self.repo / "untracked").write_text("private")
        self.stamp = self.invoke([*READER, "identity", str(self.repo)]).stdout.strip()

    def invoke(self, command, input="", check=True, cwd=None):
        return subprocess.run(
            command,
            input=input,
            env=self.env,
            cwd=cwd or self.repo,
            text=True,
            capture_output=True,
            timeout=10,
            check=check,
        )

    def git(self, *args):
        return self.invoke(["/usr/bin/git", *args])

    def call(self, name, **args):
        request = dict(
            jsonrpc="2.0",
            id=1,
            method="tools/call",
            params=dict(name=name, arguments=args),
        )
        result = self.invoke(
            [*READER, str(self.repo), self.stamp], json.dumps(request) + "\n"
        )
        if not result.stdout:
            return None
        return json.loads(result.stdout)["result"]

    def test_reads_current_tracked_text_and_searches_literal_terms(self):
        listed = self.call("list_files")["content"][0]["text"]
        self.assertIn("docs/guide.txt", listed)
        self.assertNotIn("untracked", listed)
        self.assertEqual(
            self.call("read_file", path="docs/guide.txt", start=2)["content"][0][
                "text"
            ],
            "2 working text",
        )
        self.assertIn(
            "docs/guide.txt:2 working text",
            self.call("search_files", query="working")["content"][0]["text"],
        )
        self.assertNotIn(
            "working text", self.call("search_files", query=".*")["content"][0]["text"]
        )

    def test_refuses_writes_and_private_or_unbounded_inputs(self):
        for path in ("untracked", "binary", "../outside", ".git/HEAD", "/etc/hosts"):
            self.assertTrue(self.call("read_file", path=path)["isError"])
        self.assertTrue(self.call("write_file", path="docs/guide.txt")["isError"])
        self.assertTrue(self.call("search_files", query="")["isError"])
        self.assertTrue(
            self.call("read_file", path="docs/guide.txt", start=False)["isError"]
        )
        (self.repo / "docs/guide.txt").write_bytes(b"a" * (1024 * 1024 + 1))
        self.assertTrue(self.call("read_file", path="docs/guide.txt")["isError"])

    def test_replaced_file_and_parent_cannot_escape(self):
        folder = self.repo / "docs"
        target = folder / "guide.txt"
        private = self.home / "guide.txt"
        private.write_text("outside")
        target.unlink()
        target.symlink_to(private)
        self.assertTrue(self.call("read_file", path="docs/guide.txt")["isError"])
        target.unlink()
        os.link(private, target)
        self.assertTrue(self.call("read_file", path="docs/guide.txt")["isError"])
        target.unlink()
        os.mkfifo(target)
        self.assertTrue(self.call("read_file", path="docs/guide.txt")["isError"])
        folder.rename(self.repo / "old")
        folder.symlink_to(self.home)
        self.assertTrue(self.call("read_file", path="docs/guide.txt")["isError"])
        self.assertNotIn(
            "outside", self.call("search_files", query="outside")["content"][0]["text"]
        )

    def test_branch_and_checkout_replacement_end_access(self):
        self.git("symbolic-ref", "HEAD", "refs/heads/other")
        self.assertIsNone(self.call("list_files"))
        self.repo.rename(self.home / "original")
        self.repo.mkdir()
        self.git("init", "-q")
        self.assertIsNone(self.call("list_files"))

    def test_wrapper_rejects_unverified_inputs_before_starting(self):
        workspace = self.home / "empty"
        workspace.mkdir(mode=0o700)
        self.env.update(
            MR_REVIEW_AGENT_CWD=str(workspace),
            MR_REVIEW_CHECKOUT=str(self.repo),
            MR_REVIEW_CODEX="/usr/bin/false",
            INITIAL_AGENT_MODE="permission-profile:mr-review",
            CODEX_CONFIG=(HERE / "policy.json").read_text(),
        )
        for args in (
            ["login"],
            ["app-server", "--listen", "tcp://example"],
            ["app-server"],
        ):
            result = self.invoke([str(WRAPPER), *args], check=False, cwd=workspace)
            self.assertNotEqual(result.returncode, 0)
            self.assertFalse(result.stdout)
        self.env["CODEX_CONFIG"] = '{"features":{"shell_tool":true}}'
        result = self.invoke([str(WRAPPER), "app-server"], check=False, cwd=workspace)
        self.assertNotEqual(result.returncode, 0)
        self.assertNotIn("shell_tool", result.stderr)

    def test_wrapper_denies_client_actions_and_extra_model_turns(self):
        self.exercise_wrapper(False)

    def test_code_excerpt_cannot_read_the_plan_checkout(self):
        self.exercise_wrapper(True)

    def exercise_wrapper(self, excerpt):
        workspace = self.home / "empty"
        workspace.mkdir(mode=0o700)
        executable = self.home / "fixture"
        executable.write_text("""#!/usr/bin/python3 -I
import json,os,sys
args=sys.argv[1:]
if args==["--version"]:
    print("codex-cli 0.174.0-alpha.17")
elif args[-3:]==["mcp","list","--json"]:
    if "mcp_servers.extra.enabled=false" in args:
        entries = [{"name": "extra", "enabled": False}]
        if any(s.startswith("mcp_servers.mr_review=") for s in args):
            entries.append({"name": "mr_review"})
        print(json.dumps(entries))
    else:
        print('[{"name":"extra"}]')
elif args[-3:]==["debug","models","--bundled"]:
    print('{"models":[{"slug":"fixture","apply_patch_tool_type":"freeform"}]}')
elif args[-1]=="app-server":
    assert "PRIVATE_PARENT_PIPE" not in os.environ
    assert any(s.startswith("mcp_servers.mr_review=") for s in args) == READ_PLAN
    path=json.loads(next(s.split("=",1)[1] for s in args if s.startswith("model_catalog_json=")))
    with open(path) as source:
        model=json.load(source)["models"][0]
    assert model["apply_patch_tool_type"] is None and model["shell_type"]=="disabled"
    turn=json.loads(input())
    assert turn["params"]["approvalPolicy"]=="never"
    print(json.dumps({"id":17,"method":"item/tool/call"}),flush=True)
    assert json.loads(input())["result"]["success"] is False
    print(json.dumps({"id":18,"method":"item/commandExecution/requestApproval"}),flush=True)
    assert json.loads(input())["error"]["code"]==-32601
    print(json.dumps({"id":turn["id"],"result":{}}),flush=True)
    input()
""")
        executable.write_text(
            executable.read_text().replace("READ_PLAN", str(not excerpt))
        )
        executable.chmod(0o700)
        self.env.update(
            MR_REVIEW_AGENT_CWD=str(workspace),
            MR_REVIEW_CHECKOUT=str(self.repo),
            MR_REVIEW_CODEX=str(executable),
            INITIAL_AGENT_MODE="permission-profile:mr-review",
            CODEX_CONFIG=(HERE / "policy.json").read_text(),
            PRIVATE_PARENT_PIPE="never forward",
        )
        if excerpt:
            self.env.pop("MR_REVIEW_CHECKOUT")
            self.env["MR_REVIEW_EXCERPT_ONLY"] = "1"
        # A checkout can acquire project tools when the adapter marks its
        # directory trusted. Refuse the checkout itself as the session root.
        refused = self.invoke([str(WRAPPER), "app-server"], check=False)
        self.assertNotEqual(refused.returncode, 0)
        params = dict(
            model="fixture",
            permissions="mr-review",
            runtimeWorkspaceRoots=[str(workspace)],
        )
        with subprocess.Popen(
            [str(WRAPPER), "app-server"],
            cwd=workspace,
            env=self.env,
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            text=True,
        ) as worker:
            try:
                for index in (1, 2):
                    worker.stdin.write(
                        json.dumps(dict(id=index, method="turn/start", params=params))
                        + "\n"
                    )
                    worker.stdin.flush()
                    self.assertTrue(select.select([worker.stdout], [], [], 10)[0])
                    reply = json.loads(worker.stdout.readline())
                    self.assertEqual(reply["id"], index)
                    self.assertIn("result" if index == 1 else "error", reply)
            finally:
                worker.stdin.close()
                worker.wait(timeout=5)


if __name__ == "__main__":
    unittest.main()
