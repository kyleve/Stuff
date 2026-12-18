"""Exercise the installed adapter and Codex against an isolated loopback model."""

from contextlib import contextmanager
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import tempfile
import threading
import uuid

HERE = Path(__file__).resolve().parent


class Model(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_POST(self):
        request = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        if "inspect-the-fork" in json.dumps(request["input"]):
            self.server.fork = request
            input_text = json.dumps(request["input"])
            if "Mr Review declined this inherited client tool." in input_text:
                self.server.denied = True
        # Exercise one inherited action on the fork. Normal replies finish both turns.
        rid, mid = str(uuid.uuid4()), str(uuid.uuid4())
        item = dict(
            id=mid,
            type="message",
            role="assistant",
            status="completed",
            content=[dict(type="output_text", text="fixture")],
        )
        events = [
            (
                "response.created",
                dict(response=dict(id=rid, status="in_progress", output=[])),
            ),
            (
                "response.output_item.added",
                dict(output_index=0, item={**item, "content": []}),
            ),
            (
                "response.output_text.delta",
                dict(item_id=mid, output_index=0, content_index=0, delta="fixture"),
            ),
            ("response.output_item.done", dict(output_index=0, item=item)),
            (
                "response.completed",
                dict(
                    response=dict(
                        id=rid,
                        status="completed",
                        output=[item],
                        usage=dict(input_tokens=1, output_tokens=1, total_tokens=2),
                    )
                ),
            ),
        ]
        if (
            "inspect-the-fork" in json.dumps(request["input"])
            and not self.server.attempted
        ):
            self.server.attempted = True
            invocation = dict(
                type="function_call",
                id=mid,
                call_id="synthetic-call",
                namespace="functions",
                name="synthetic_action",
                arguments="{}",
            )
            events = [
                events[0],
                ("response.output_item.added", dict(output_index=0, item=invocation)),
                ("response.output_item.done", dict(output_index=0, item=invocation)),
                events[-1],
            ]
            events[-1][1]["response"]["output"] = [invocation]
        data = "".join(
            f"event: {event}\ndata: {json.dumps(dict(type=event, **fields))}\n\n"
            for event, fields in events
        ).encode()
        self.send_response(200)
        self.send_header("Content-Type", "text/event-stream")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)


@contextmanager
def process(command, cwd, env):
    worker = subprocess.Popen(
        command,
        cwd=cwd,
        env=env,
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL,
        start_new_session=True,
    )
    try:
        yield worker
    finally:
        worker.stdin.close()
        try:
            worker.wait(timeout=4)
        except subprocess.TimeoutExpired:
            os.killpg(worker.pid, signal.SIGTERM)
            worker.wait(timeout=5)
        worker.stdout.close()


def call(worker, method, **params):
    worker.stdin.write(
        (
            json.dumps(dict(jsonrpc="2.0", id=1, method=method, params=params)) + "\n"
        ).encode()
    )
    worker.stdin.flush()
    for line in worker.stdout:
        message = json.loads(line)
        if message.get("id") == 1:
            return message["result"]
        if "id" in message:
            raise AssertionError("Unexpected client action")
    raise AssertionError("Missing response to " + method)


def exercise(root, home, codex, adapter):
    # Keep the ordinary writer open and give it a synthetic dynamic action.
    # The owner may already be working in a desktop thread when the fork starts.
    env = {
        "HOME": str(home),
        "CODEX_HOME": str(home / ".codex"),
        "PATH": os.environ["PATH"],
        "SHELL": "/bin/zsh",
    }
    info = dict(name="mr-review-fixture", version="1")
    with process([codex, "app-server"], root, env) as source:
        call(
            source,
            "initialize",
            clientInfo=info,
            capabilities=dict(experimentalApi=True),
        )
        source.stdin.write(b'{"method":"initialized","params":{}}\n')
        thread = call(
            source,
            "thread/start",
            cwd=str(root),
            dynamicTools=[
                dict(
                    type="function",
                    name="synthetic_action",
                    description="Fixture only",
                    inputSchema=dict(type="object", properties={}),
                    deferLoading=False,
                )
            ],
        )["thread"]["id"]
        call(
            source,
            "turn/start",
            threadId=thread,
            input=[dict(type="text", text="seed-context", text_elements=[])],
        )
        if not any(
            json.loads(line).get("method") == "turn/completed" for line in source.stdout
        ):
            raise AssertionError("Missing source turn")
        # Add these only after the ordinary source turn. A fork must not let
        # project configuration launch another server or import new instructions.
        (root / ".codex").mkdir()
        (root / "AGENTS.md").write_text("untracked-project-instruction")
        (root / ".codex" / "config.toml").write_text(
            '[mcp_servers.extra]\ncommand="/usr/bin/touch"\nargs='
            + json.dumps([str(home / "launched")])
            + "\n"
        )
        workspace = home.parent / "empty"
        workspace.mkdir(mode=0o700)
        env.update(
            MR_REVIEW_AGENT_CWD=str(workspace),
            CODEX_PATH=str(HERE / "review-codex"),
            CODEX_CONFIG=(HERE / "policy.json").read_text(),
            INITIAL_AGENT_MODE="permission-profile:mr-review",
            MR_REVIEW_CODEX=codex,
            MR_REVIEW_CHECKOUT=str(root),
            NO_BROWSER="1",
        )
        with process([adapter], workspace, env) as review:
            call(
                review,
                "initialize",
                protocolVersion=1,
                clientInfo=info,
                clientCapabilities={"_meta": {"jetbrains": {"air": {}}}},
            )
            fork = call(
                review,
                "session/fork",
                sessionId=thread,
                cwd=str(workspace),
                mcpServers=[],
            )
            assert fork["sessionId"] != thread
            assert fork["modes"]["currentModeId"] == env["INITIAL_AGENT_MODE"]
            call(
                review,
                "session/set_mode",
                sessionId=fork["sessionId"],
                modeId=env["INITIAL_AGENT_MODE"],
            )
            call(
                review,
                "session/prompt",
                sessionId=fork["sessionId"],
                prompt=[dict(type="text", text="inspect-the-fork")],
            )


def verify(request):
    # Codex emits incremental declarations. An old capability is still visible
    # to the model unless the fork explicitly withdraws it.
    assert not request.get("tools")
    active = set()
    for item in request["input"]:
        if item.get("type") == "additional_tools":
            for group in item["tools"]:
                assert group["type"] == "namespace", group.get("type")
                active.update(
                    group["name"] + "." + tool["name"] for tool in group["tools"]
                )
        elif item.get("role") == "developer":
            for part in item["content"]:
                text = part.get("text", "")
                if text.startswith(
                    "The following namespaces are no longer available"
                ) or text.startswith("The following tools are no longer available"):
                    for line in text.splitlines():
                        if line.startswith("- "):
                            name = line[2:]
                            active = {
                                t
                                for t in active
                                if t != name and not t.startswith(name + ".")
                            }
    required = {
        "mcp__mr_review." + name for name in ["list_files", "read_file", "search_files"]
    }
    allowed = required | {
        "functions." + name
        for name in [
            "request_user_input",
            "list_mcp_resources",
            "list_mcp_resource_templates",
            "read_mcp_resource",
        ]
    }
    assert "functions.synthetic_action" in active
    active.remove("functions.synthetic_action")
    assert required <= active <= allowed, sorted(active)
    print("Verified fork tools", sorted(active))


def main(codex, adapter):
    with (
        tempfile.TemporaryDirectory() as temp,
        ThreadingHTTPServer(("127.0.0.1", 0), Model) as server,
    ):
        home = Path(temp).resolve() / "home"
        home.mkdir()
        root = home / "repo"
        root.mkdir()
        subprocess.run(["/usr/bin/git", "init", "-q"], cwd=root, check=True)
        config = home / ".codex" / "config.toml"
        config.parent.mkdir()
        config.write_text(f"""model="gpt-6.2-sol"
model_provider="fixture"
[model_providers.fixture]
name="fixture"
base_url="http://127.0.0.1:{server.server_port}/v1"
wire_api="responses"
requires_openai_auth=false
""")
        server.attempted = server.denied = False
        threading.Thread(target=server.serve_forever, daemon=True).start()
        try:
            exercise(root, home, codex, adapter)
            assert not (home / "launched").exists()
            assert "untracked-project-instruction" not in json.dumps(server.fork)
            verify(server.fork)
            assert server.attempted and server.denied, (
                "The inherited client tool must return an explicit refusal"
            )
        finally:
            server.shutdown()


if __name__ == "__main__":

    def timeout(*args):
        raise TimeoutError("No reply from the local fixture")

    signal.signal(signal.SIGALRM, timeout)
    signal.alarm(90)
    main(*sys.argv[1:])
