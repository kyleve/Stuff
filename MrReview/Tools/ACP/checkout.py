"""Read bounded text from paths already tracked in the designated checkout."""

import hashlib
import json
import os
from pathlib import Path
import stat
import subprocess
import sys

MAX_FILE = 1024 * 1024
MAX_OUTPUT = 12000
MAX_FILES = 500
OPEN_DIRECTORY = os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW


def git(root, *args):
    # Git selects names only. Never run clean filters, diff drivers or a monitor.
    return subprocess.check_output(
        [
            "/usr/bin/git",
            "--no-optional-locks",
            "-c",
            "core.fsmonitor=false",
            "-c",
            "core.hooksPath=/dev/null",
            *args,
        ],
        cwd=root,
        env={
            "PATH": "/usr/bin:/bin",
            "GIT_CONFIG_NOSYSTEM": "1",
            "GIT_CONFIG_GLOBAL": "/dev/null",
        },
        stderr=subprocess.DEVNULL,
        timeout=10,
    )


def identity(root):
    # Pin the worktree and branch even for a new, unborn branch. The Git
    # administration directory is different for each linked worktree.
    info = os.stat(root, follow_symlinks=False)
    admin = Path(
        git(root, "rev-parse", "--absolute-git-dir").decode().removesuffix("\n")
    )
    git_info = admin.stat()
    branch = (admin / "HEAD").read_bytes()
    fields = [info.st_dev, info.st_ino, git_info.st_dev, git_info.st_ino, branch.hex()]
    return hashlib.sha256(json.dumps(fields).encode()).hexdigest()


def tracked(root):
    raw = git(root, "ls-files", "--cached", "-z")
    return sorted({name.decode() for name in raw.split(b"\0") if name})


def read(root, name):
    parts = name.split("/")
    if any(p.casefold() in {"", ".", "..", ".git"} for p in parts):
        raise ValueError
    directory = os.dup(root)
    try:
        for part in parts[:-1]:
            child = os.open(part, OPEN_DIRECTORY, dir_fd=directory)
            os.close(directory)
            directory = child
        # Even a tracked file can now be a link, pipe or device. Open relative
        # to pinned parents, then check the actual descriptor before reading.
        fd = os.open(
            parts[-1], os.O_RDONLY | os.O_NONBLOCK | os.O_NOFOLLOW, dir_fd=directory
        )
        with os.fdopen(fd, "rb") as stream:
            info = os.fstat(fd)
            if (
                not stat.S_ISREG(info.st_mode)
                or info.st_nlink != 1
                or info.st_size > MAX_FILE
            ):
                raise ValueError
            data = stream.read(MAX_FILE + 1)
            if len(data) > MAX_FILE or b"\0" in data:
                raise ValueError
            return data.decode()
    finally:
        os.close(directory)


def tool(name, description, properties, required):
    return {
        "name": name,
        "description": description,
        "inputSchema": {
            "type": "object",
            "properties": properties,
            "required": required,
            "additionalProperties": False,
        },
        "annotations": {"readOnlyHint": True, "openWorldHint": False},
    }


STRING = {"type": "string"}
START = {"type": "integer", "minimum": 1}
TOOLS = [
    tool(
        "list_files",
        "List tracked paths containing a literal substring. Start at a 1-based result.",
        {"query": STRING, "start": START},
        [],
    ),
    tool(
        "read_file",
        "Read current UTF-8 text of one tracked path, from a 1-based line.",
        {"path": STRING, "start": START},
        ["path"],
    ),
    tool(
        "search_files",
        "Find literal text in current tracked files. Narrow with a path prefix. Start at a 1-based file within that prefix.",
        {"query": STRING, "prefix": STRING, "start": START},
        ["query"],
    ),
]


def investigate(root, files, name, args):
    schema = next((t["inputSchema"] for t in TOOLS if t["name"] == name), None)
    if (
        not schema
        or not isinstance(args, dict)
        or set(args) - schema["properties"].keys()
    ):
        raise ValueError
    start = args.get("start", 1)
    if type(start) is not int or start < 1:
        raise ValueError
    if any(
        not isinstance(v, str) or len(v) > 4096 for k, v in args.items() if k != "start"
    ):
        raise ValueError
    query = args.get("query", "")
    lines = []
    size = 0

    def add(value):
        nonlocal size
        value = value if len(value) <= 800 else value[:800] + " [line truncated]"
        if size + len(value) > MAX_OUTPUT:
            return False
        lines.append(value)
        size += len(value) + 1
        return True

    if name == "read_file":
        path = args.get("path")
        if path not in files:
            raise ValueError
        for n, line in enumerate(read(root, path).splitlines()[start - 1 :], start):
            if not add(f"{n} {line}"):
                lines.append(f"More lines from start={n}")
                break
    elif name == "list_files":
        matches = [p for p in files if query in p]
        for n, path in enumerate(matches[start - 1 :], start):
            if not add(path):
                lines.append(f"More paths from start={n}")
                break
    else:
        if not query:
            raise ValueError
        matches = [p for p in files if p.startswith(args.get("prefix", ""))]
        remaining = 8 * MAX_FILE
        skipped = 0
        for n, path in enumerate(matches[start - 1 :], start):
            if n - start >= MAX_FILES or remaining <= 0:
                lines.append(f"Partial search. Continue from start={n}")
                break
            try:
                body = read(root, path)
            except (OSError, ValueError):
                skipped += 1
                continue
            remaining -= len(body.encode())
            for number, line in enumerate(body.splitlines(), 1):
                if query in line and not add(f"{path}:{number} {line}"):
                    return "\n".join(
                        lines + [f"Partial search at {path}. Narrow the query."]
                    )
        if skipped:
            lines.append(f"Skipped {skipped} unavailable, binary or oversized files.")
    return "\n".join(lines) or "No matching text in the inspected range."


def handle(root, files, request):
    method = request["method"]
    if method == "initialize":
        return {
            "protocolVersion": "2025-06-18",
            "capabilities": {"tools": {}},
            "serverInfo": {"name": "mr-review", "version": "1"},
        }
    if method == "ping":
        return {}
    if method == "tools/list":
        return {"tools": TOOLS}
    if method == "tools/call":
        params = request["params"]
        try:
            text = investigate(root, files, params["name"], params.get("arguments", {}))
            return {"content": [{"type": "text", "text": text}]}
        except (KeyError, OSError, ValueError):
            return {
                "isError": True,
                "content": [
                    {
                        "type": "text",
                        "text": "Invalid request or unavailable tracked text.",
                    }
                ],
            }
    return None


def serve(checkout, expected):
    root = os.open(checkout, OPEN_DIRECTORY)
    try:
        if identity(checkout) != expected:
            return
        while True:
            line = sys.stdin.buffer.readline(65537)
            if not line or len(line) > 65536:
                return
            request = json.loads(line)
            if "id" not in request:
                continue
            response = {"jsonrpc": "2.0", "id": request["id"]}
            if identity(checkout) != expected or not os.path.samestat(
                os.fstat(root), os.stat(checkout, follow_symlinks=False)
            ):
                return
            files = tracked(checkout)
            result = handle(root, files, request)
            if identity(checkout) != expected or tracked(checkout) != files:
                return
            if result is None:
                response["error"] = {"code": -32601, "message": "Unsupported operation"}
            else:
                response["result"] = result
            print(json.dumps(response), flush=True)
    finally:
        os.close(root)


if __name__ == "__main__":
    if sys.argv[1:] and sys.argv[1] == "identity":
        print(identity(sys.argv[2]))
    else:
        serve(sys.argv[1], sys.argv[2])
