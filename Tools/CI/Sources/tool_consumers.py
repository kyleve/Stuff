"""Preview grouped tool tests. No path in this module authorizes a skip.

Build the reverse index once, without executing the files being compared.
Edges from earlier trees can add consumers, but only the final tree describes
the groups that can actually run. The native graph still owns iOS bundles.
"""

from __future__ import annotations

import ast
from collections import Counter, defaultdict, deque
from io import BytesIO
import json
import os
from pathlib import Path
import posixpath
import re
import stat
import subprocess

from Tools.CI.Sources.ci_declarations import ownership_input
from Tools.CI.Sources.ci_paths import (
    HELPERS,
    INSTALLER_HTML,
    LINT_RULES,
    SHARDS,
    tool_checks,
    REGION_COMPILER,
    REGION_TOOLS,
    REGION_KIT,
    SITE_FILES,
    SITE_ROOTS,
    documentation_path,
    region_checks,
)
from Tools.repository import (
    FLYOVER_WORKSPACE,
    INSTALLER_WORKSPACE,
    test_group,
    workspace_guidance,
    workspace_test,
    web_workspaces,
)


def _git(root, *args, data=None):
    return subprocess.check_output(
        ["git", *args], cwd=root, input=data, stderr=subprocess.PIPE, timeout=30
    )


def _source(path, mode):
    if path.startswith(("Plans/", ".claude/")):
        return False
    return (
        path.endswith(
            (
                ".py",
                ".rb",
                ".sh",
                ".ts",
                ".mjs",
                ".js",
                ".astro",
                ".css",
                "/package.json",
                "/Project.swift",
            )
        )
        or path in {"package.json", REGION_COMPILER}
        or path.startswith((".circleci/", ".github/workflows/"))
        and path.endswith(".yml")
        or mode == "100755"
        and "." not in posixpath.basename(path)
    )


def _read(root, revision, changed, blobs, problems):
    """Read by object ID even in a sparse checkout. Include untracked local callers."""
    modes, files = {}, {}
    if revision == ":worktree":
        names = _git(
            root, "ls-files", "--cached", "--others", "--exclude-standard", "-z"
        )
        for raw in names.split(b"\0"):
            path = os.fsdecode(raw)
            # Stylesheets can reference binary assets. Keep their names for
            # resolution without reading their contents as source.
            if not path or not (
                path in changed or path.startswith("Web/") or _source(path, "100755")
            ):
                continue
            file = root / path
            if file.parent.resolve() != file.parent:
                modes[path] = "120000"
                problems.add(f"Linked tool input: {path}")
                continue
            try:
                mode = file.lstat().st_mode
            except FileNotFoundError:
                # Staged and committed snapshots still contribute removed edges.
                problems.add(f"Missing tool input: {path}")
                continue
            modes[path] = (
                "120000"
                if not stat.S_ISREG(mode)
                else "100755"
                if mode & 0o111
                else "100644"
            )
            if _source(path, modes[path]):
                if modes[path] == "120000":
                    problems.add(f"Linked tool input: {path}")
                    continue
                files[path] = file.read_text(encoding="utf-8")
        return modes, files

    if revision == ":index":
        records = _git(root, "ls-files", "--stage", "-z")
    elif re.fullmatch("[0-9a-f]{40}", revision):
        records = _git(root, "ls-tree", "-rz", revision)
    else:
        raise ValueError("Expected a pinned input")
    objects = {}
    for record in records.split(b"\0"):
        if not record:
            continue
        meta, name = record.split(b"\t", 1)
        path = os.fsdecode(name)
        mode, kind, oid = meta.split()
        if revision == ":index":
            if oid != b"0":
                raise ValueError("Unmerged tool inventory")
            oid = kind
        modes[path] = mode.decode()
        if _source(path, modes[path]):
            if mode not in (b"100644", b"100755"):
                problems.add(f"Unsafe tool input: {path}")
                continue
            objects[path] = oid
    need = sorted(set(objects.values()) - blobs.keys())
    if need:
        stream = BytesIO(
            _git(root, "cat-file", "--batch", data=b"\n".join(need) + b"\n")
        )
        for oid in need:
            name, kind, size = stream.readline().split()
            if name != oid or kind != b"blob":
                raise ValueError("Unexpected tool object")
            blobs[oid] = stream.read(int(size)).decode()
            if stream.read(1) != b"\n":
                raise ValueError("Incomplete tool object")
    return modes, {path: blobs[oid] for path, oid in objects.items()}


def pinned_sources(root, revision):
    """Read the same web and tool inputs in a sparse setup checkout."""
    if not re.fullmatch("[0-9a-f]{40}", revision):
        raise ValueError("Expected a pinned input")
    problems = set()
    _, files = _read(root, revision, set(), {}, problems)
    if problems:
        raise ValueError(min(problems))
    return files


def _literal(node):
    return (
        node.value
        if isinstance(node, ast.Constant) and isinstance(node.value, str)
        else ""
    )


def _python(path, source, files):
    modules, paths, errors = set(), set(), set()
    tree = ast.parse(source, filename=path)
    constants, aliases, directories = {}, {}, {}
    dynamic = set()

    def path_arguments(node):
        if isinstance(node, ast.Call):
            method = getattr(node.func, "attr", "") or getattr(node.func, "id", "")
            if method == "joinpath" and isinstance(node.func, ast.Attribute):
                return [node.func.value, *node.args]
            if (
                method == "join"
                and isinstance(node.func, ast.Attribute)
                and getattr(node.func.value, "attr", "") == "path"
            ):
                return node.args
            if method in ("Path", "PurePath", "PurePosixPath", "joinpath"):
                return node.args
        return []

    def file_path(node):
        """Resolve literal path suffixes without evaluating a module or its imports."""
        if isinstance(node, ast.Name):
            return constants.get(node.id, "")
        if isinstance(node, ast.BinOp) and isinstance(node.op, ast.Div):
            name = file_path(node.right)
            return posixpath.join(file_path(node.left), name) if name else ""
        if args := path_arguments(node):
            parts = [file_path(arg) for arg in args]
            if parts[-1]:
                return posixpath.join(*parts)
        return _literal(node)

    def unresolved_directory(node):
        # A computed filename still reads from a known directory. Keep that
        # prefix across assignments, but only expand it at a read site.
        if isinstance(node, ast.Name):
            return directories.get(node.id, "")
        if isinstance(node, ast.JoinedStr) and node.values:
            first = node.values[0]
            if isinstance(first, ast.FormattedValue):
                return unresolved_directory(first.value) or file_path(first.value)
            return posixpath.dirname(_literal(first))
        if isinstance(node, ast.BinOp) and isinstance(node.op, ast.Add):
            return unresolved_directory(node.left) or posixpath.dirname(
                file_path(node.left)
            )
        if isinstance(node, ast.BinOp) and isinstance(node.op, ast.Div):
            prefix = unresolved_directory(node.left)
            if not prefix and not file_path(node.right):
                prefix = file_path(node.left)
            return prefix
        prefix = ""
        for arg in path_arguments(node):
            if directory := unresolved_directory(arg):
                return posixpath.join(prefix, directory)
            if part := file_path(arg):
                prefix = posixpath.join(prefix, part)
            elif prefix:
                return prefix
        return ""

    def dynamic_tool(node):
        return (
            isinstance(node, ast.Name)
            and node.id in dynamic
            or isinstance(node, ast.JoinedStr)
            and node.values
            and _literal(node.values[0])
            .removeprefix("./")
            .startswith(("Tools/", "Tools."))
        )

    def subtree(directory):
        directory = posixpath.normpath(directory)
        if directory.partition("/")[0] in ("Tools", "Web"):
            paths.update(file for file in files if file.startswith(directory + "/"))

    def add_import(module):
        modules.add(module)
        if (
            module.startswith("Tools.")
            and module.replace(".", "/") + ".py" not in files
        ):
            errors.add(f"unknown Python import {module}")

    # ast.walk visits siblings before their children. That lets a later
    # assignment erase the target of an earlier open(path) or script call.
    # Visit each statement and its reads before processing the next one.
    def source_order(node):
        yield node
        for child in ast.iter_child_nodes(node):
            yield from source_order(child)

    for node in source_order(tree):
        if isinstance(node, ast.Import):
            for alias in node.names:
                add_import(alias.name)
        elif isinstance(node, ast.ImportFrom):
            parent = node.module or ""
            if node.level:
                prefix = path.split("/")[: -node.level]
                parent = ".".join([*prefix, parent]).rstrip(".")
            modules.add(parent)
            # Importing from a module names symbols. Our namespace directories
            # have no __init__.py, so their children must be actual modules.
            namespace = parent.replace(".", "/") + ".py" not in files
            for alias in node.names:
                if (
                    parent.startswith("importlib") or parent in ("glob", "os")
                ) and alias.asname:
                    aliases[alias.asname] = alias.name
                if namespace:
                    add_import(f"{parent}.{alias.name}")
        elif isinstance(node, ast.Assign):
            for target in node.targets:
                if isinstance(target, ast.Name):
                    directories[target.id] = unresolved_directory(node.value)
                    constants[target.id] = file_path(node.value)
                    if dynamic_tool(node.value):
                        dynamic.add(target.id)
        elif isinstance(node, ast.BinOp) and isinstance(node.op, ast.Div):
            paths.add(file_path(node))
        elif isinstance(node, (ast.Tuple, ast.List)):
            if node.elts and (
                _literal(node.elts[0]).startswith("python")
                or isinstance(node.elts[0], ast.Attribute)
                and node.elts[0].attr == "executable"
            ):
                for arg in node.elts[1:]:
                    if dynamic_tool(arg):
                        errors.add("dynamic Python script")
                    value = file_path(arg)
                    if value.endswith(".py"):
                        paths.add(value)
            for i, arg in enumerate(node.elts[:-1]):
                if _literal(arg) == "-m" and any(
                    _literal(a).startswith("python")
                    or isinstance(a, ast.Attribute)
                    and a.attr == "executable"
                    for a in node.elts[:i]
                ):
                    if name := _literal(node.elts[i + 1]):
                        add_import(name)
                    else:
                        errors.add("dynamic Python command")
            paths.update(
                _literal(arg) for arg in node.elts if _literal(arg).startswith("./")
            )
        elif isinstance(node, ast.Call):
            name = getattr(node.func, "attr", "") or getattr(node.func, "id", "")
            name = aliases.get(name, name)
            if name in ("system", "popen", "getoutput", "getstatusoutput") or any(
                arg.arg == "shell" for arg in node.keywords
            ):
                # A shell command can pass the entire invocation in one string.
                command = (
                    node.args[0]
                    if node.args
                    else next(
                        (
                            arg.value
                            for arg in node.keywords
                            if arg.arg in ("args", "cmd", "command")
                        ),
                        None,
                    )
                )
                for module in re.findall(
                    r"""(?:^|\s)-m\s+['"]?(Tools(?:\.\w+)+)""", file_path(command)
                ):
                    add_import(module)
            if name in (
                "glob",
                "rglob",
                "iglob",
                "iterdir",
                "listdir",
                "scandir",
                "walk",
            ):
                # Path methods identify their directory on the receiver.
                # glob.glob and os.listdir take the root in the first argument.
                if isinstance(node.func, ast.Attribute):
                    subtree(
                        unresolved_directory(node.func.value)
                        or file_path(node.func.value)
                    )
                if node.args:
                    arg = node.args[0]
                    pattern = unresolved_directory(arg) or file_path(arg)
                    if dynamic_tool(arg):
                        errors.add("dynamic tool path")
                    # A glob can also match newly added files under its fixed root.
                    prefix = re.split(r"[*?\[]", pattern, maxsplit=1)[0]
                    subtree(prefix if prefix == pattern else posixpath.dirname(prefix))
            if name in ("__import__", "import_module", "run_module"):
                if (
                    node.args
                    and (module := _literal(node.args[0]))
                    and not module.startswith(".")
                ):
                    add_import(module)
                # This exact invocation runs the groups returned by test_group.
                elif not (
                    path == "Tools/Testing/Sources/tool_tests.py"
                    and name == "import_module"
                    and node.args
                    and isinstance(node.args[0], ast.Name)
                    and node.args[0].id == "name"
                ):
                    errors.add("dynamic Python import")
            if name in ("spec_from_file_location", "run_path"):
                index = int(name == "spec_from_file_location")
                arg = node.args[index] if index < len(node.args) else None
                target = file_path(arg)
                if target:
                    paths.add(target)
                else:
                    errors.add("dynamic Python path")
            if name in (
                "Path",
                "open",
                "join",
                "joinpath",
                "read_text",
                "read_bytes",
                "copy",
                "copyfile",
            ):
                if any(dynamic_tool(arg) for arg in node.args):
                    errors.add("dynamic tool path")
                if name in ("read_text", "read_bytes", "open") and isinstance(
                    node.func, ast.Attribute
                ):
                    paths.add(file_path(node.func.value))
                    subtree(unresolved_directory(node.func.value))
                if name in ("open", "copy", "copyfile") and node.args:
                    subtree(unresolved_directory(node.args[0]))
                paths.update(file_path(arg) for arg in node.args)
                if parts := [_literal(arg) for arg in node.args if _literal(arg)]:
                    paths.add(posixpath.join(*parts))
        elif isinstance(node, ast.Constant):
            value = _literal(node)
            if value.startswith("Tools."):
                modules.add(value)
    return modules, paths, errors


def _stylesheet(source):
    """Keep local @import and url() reads, including unquoted asset URLs."""
    source = re.sub(r"/\*.*?\*/", " ", source, flags=re.DOTALL)
    paths, errors = set(), set()
    # @import url(...) is handled once, by the url() branch.
    for marker in re.finditer(r"@import\b(?!\s*url\s*\()|\burl\s*\(", source, re.I):
        argument = source[marker.end() :].lstrip()
        if marker[0].endswith("("):
            target = re.match(
                r"""(?:"([^"]+)"|'([^']+)'|([^"'()\s]+))\s*\)""", argument
            )
        else:
            target = re.match(r"""(?:"([^"]+)"|'([^']+)')""", argument)
        if not target:
            errors.add("unsupported CSS reference")
            continue
        value = next(part for part in target.groups() if part)
        if value.lower().startswith(("https:", "http:", "//", "data:", "#")):
            continue
        paths.add(re.split("[?#]", value, maxsplit=1)[0])
    return paths, errors


def _web_file_reads(source, workspace, paths, errors):
    methods = r"readFile(?:Sync)?|createReadStream"
    aliases = re.findall(rf"\b(?:{methods})(?:\s+as\s+|\s*:\s*)([\w$]+)", source)
    names = "|".join([methods, *map(re.escape, aliases)])
    for read in re.finditer(
        rf"(?<![\w$])(?:{names})\s*\(\s*(?:new\s+URL\s*\(\s*)?",
        source,
    ):
        argument = source[read.end() :]
        # Playwright downloads and temporary build outputs come from the running job.
        if re.match(r"await\s+(?:\w+|\(await\s+\w+\))\.path\(\)\s*[,)]", argument):
            continue
        if variable := re.match(r"(\w+)\s*[,)]", argument):
            bindings = re.findall(rf"\bconst\s+{variable[1]}\s*=\s*([^;\n]+)", source)
            if len(bindings) == 1:
                value = bindings[0].strip()
                # installer_update_site writes its catalog into the staged workspace.
                if (
                    workspace == str(INSTALLER_WORKSPACE)
                    and value == "process.env.INSTALLER_SITE_DATA"
                ):
                    continue
                folder = re.match(r"(?:resolve|join)\(\s*(\w+)\s*,", value)
                if folder and re.search(
                    rf"\bconst\s+{folder[1]}\s*=\s*mkdtempSync\(", source
                ):
                    continue
                argument = value
        literal = re.match(r"""(['"`])([^'"`]+)\1\s*(?:[,)]|$)""", argument)
        name = literal[2].removeprefix("${process.cwd()}/") if literal else ""
        if re.fullmatch(r"[\w./-]+", name):
            paths.add(posixpath.normpath(f"{workspace}/{name}"))
        else:
            errors.add("dynamic web file read")


def _scripts(path, source):
    """Collect literal cross-language entry points, Ruby requires and fixture reads."""
    # A help comment mentioning ./flaky or ./icons does not execute it.
    if path.endswith("/Project.swift"):
        source = re.sub(r"(?m)^\s*//.*$", "", source)
    elif "/" not in path and source.startswith("#!"):
        source = re.sub(r"(?m)^[ \t]*#(?!\!).*$", "", source)
    modules = set(re.findall(r"\bTools(?:\.\w+)+", source))
    paths, errors = set(), set()
    # Vite imports such as "./fixture.ts?raw" still read the file on disk.
    paths.update(
        re.findall(r"""(?:['"\x60]|\s)([\w./-]*/[\w./-]+)(?=['"\x60\s?#]|$)""", source)
    )
    paths.update(re.findall(r"""\$\{?ROOT\}?/([\w./-]+)""", source))
    paths.update(re.findall(r"""File\.join\(\w+,\s*['"]([\w./-]+)['"]""", source))
    if path.startswith("Web/"):
        # Vite resolves leading slashes inside the workspace. A relative
        # module import belongs to its source directory, unlike a Node read.
        workspace = "/".join(path.split("/")[:2])
        for name in re.findall(r"""['"`/]([\w.-]+\.[\w-]+)['"`?#]""", source):
            paths.add(f"{workspace}/{name}")
        for name in re.findall(r"""['"`]/([\w./-]+)['"`?#]""", source):
            paths.add(f"{workspace}/{name}")
    if path.startswith("Web/") and path.endswith((".ts", ".js", ".mjs", ".astro")):
        # A computed import can hide another workspace's reader.
        for match in re.finditer(r"\bimport(?:\.meta\.glob)?\s*\(([^)]+)\)", source):
            if not re.fullmatch(r"""\s*['"][\w./@-]+['"]\s*""", match[1]):
                errors.add("dynamic web import")
        _web_file_reads(source, workspace, paths, errors)
    for listing in re.findall(r"%w\[([^\]]+)\]", source):
        paths.update(listing.split())
    if path.endswith(".rb") or "ruby" in source.partition("\n")[0]:
        for match in re.finditer(
            r"(?m)^\s*(require_relative|require|load)\b\s*\(?\s*([^\n]+)", source
        ):
            method, argument = match.groups()
            if path == "Tools/Testing/Sources/tool_tests.rb" and argument == "file":
                # The language adapter requires the exact files from discovery.
                continue
            argument = argument.split(" unless ", 1)[0]
            literal = re.fullmatch(r"""['"]([\w./-]+)['"]\)?\s*(?:#.*)?""", argument)
            expanded = re.fullmatch(
                r"""File\.expand_path\(['"]([\w./-]+)['"],\s*__dir__\)""", argument
            )
            joined = re.fullmatch(
                r"""File\.join\((?:\w+|Repository\.root\(__FILE__\)),\s*['"]([\w./-]+)['"]\)""",
                argument,
            )
            if expanded or literal and method == "require_relative":
                target = posixpath.join(
                    posixpath.dirname(path), (expanded or literal)[1]
                )
                paths.add(posixpath.normpath(target))
            elif joined or literal:
                paths.add((joined or literal)[1])
            else:
                errors.add("dynamic Ruby load")
    if re.search(
        r"""\bpython3?\s+-m\s+['"]?\$|(?m:^\s*(?:source|\.)\s+["']?\$(?!\{?ROOT\}?/))""",
        source,
    ):
        errors.add("dynamic shell load")
    return modules, paths, errors


class _Consumers:
    def __init__(self, snapshots):
        self.callers = defaultdict(set)
        self.labels = defaultdict(set)
        self.problems = set()
        self.inventory = defaultdict(set)
        self.modes = [modes for modes, _ in snapshots]
        self.paths = set().union(*self.modes)
        self.names = defaultdict(set)
        self._labels()
        self.policy_groups = {
            p.split("/")[1]
            for p in self.paths
            if p.startswith("Tools/") and ownership_input(p)
        }
        self.sites = None
        self.test_sites = None
        sites = self._workspaces(snapshots)
        # During local selection most files are identical in all four trees.
        seen = set()
        for _, files in snapshots:
            for path, source in files.items():
                if (path, source) in seen:
                    continue
                seen.add((path, source))
                self._add_source(path, source, sites)

    def _labels(self):
        # Index all known paths once. Multiple same-named matches add edges.
        for path in self.paths:
            self.names[posixpath.basename(path)].add(path)
            if path in {
                "Tools/Web/Tests/lint_rules.test.mjs",
                "ruff.toml",
                "eslint.config.mjs",
                "stylelint.config.mjs",
            }:
                self.labels[path].add("guard:lint")
            if path == ".circleci/snapshot-shards.json":
                self.labels[path].add("command:snapshot-shards")
            if group := test_group(path):
                if path in self.modes[-1]:
                    self.inventory[group].add(
                        "python" if path.endswith(".py") else "ruby"
                    )
                self.labels[path].add("group:" + group)
                self.labels[path].add("test:" + group)
            elif path.startswith(".circleci/Tests/"):
                self.labels[path].add("circleci:helpers")
            elif "/Tools/Tests/" in path and "/Fixtures/" not in path:
                self.labels[path].add(f"host:{path}")
            elif path.endswith("/Project.swift"):
                self.labels[path].add(f"manifest:{path}")
            elif path == "package.json":
                self.labels[path].add("manifest:package.json")
            elif path.startswith(".circleci/") and path.endswith(".py"):
                self.labels[path].add(f"circleci:{path}")
            elif "/" not in path and any(
                tree.get(path) == "100755" for tree in self.modes
            ):
                self.labels[path].add(f"command:{path}")

        for path in self.paths:
            parts = path.split("/")
            if len(parts) > 2 and parts[0] == "Tools" and parts[1] in self.inventory:
                self.labels[path].add(f"group:{parts[1]}")

    def _workspaces(self, snapshots):
        sites = {}
        for _, files in snapshots:
            registered = set()
            unit_sites = set()
            packages = {}
            readers = defaultdict(set)
            try:
                workspaces = (
                    web_workspaces(files.__getitem__) if "package.json" in files else {}
                )
                for name, package in workspaces.items():
                    site = package["path"]
                    manifest = site + "/package.json"
                    if {"check", "test:unit"} <= package["scripts"].keys():
                        registered.add(site)
                        if (
                            package["scripts"]["test:unit"]
                            == "node --test tests/*.test.ts"
                        ):
                            unit_sites.add(site)
                    packages[name] = site
                    for key in (
                        "dependencies",
                        "devDependencies",
                        "peerDependencies",
                        "optionalDependencies",
                    ):
                        for dependency in package.get(key, {}).keys():
                            readers[dependency].add(manifest)
            except (KeyError, TypeError, ValueError, AttributeError):
                self.problems.add("Invalid workspace inventory")
            # A bare npm import can resolve through any package export. Link
            # each input to the consuming manifest so transitive readers and
            # edges removed in a later revision remain visible.
            sites.update(packages)
            for name, site in packages.items():
                for path in self.paths:
                    if path.startswith(site + "/"):
                        self.labels[path].add("workspace:" + site)
                        if name in readers:
                            self.callers[path].update(readers[name])
            self.sites = registered if self.sites is None else self.sites & registered
            self.test_sites = (
                unit_sites if self.test_sites is None else self.test_sites & unit_sites
            )

        return sites

    def _add_source(self, path, source, sites):
        styles = set()
        try:
            if path.endswith(".py"):
                modules, references, errors = _python(path, source, self.paths)
            elif path.endswith(".css"):
                modules = set()
                styles, errors = _stylesheet(source)
                references = styles
            else:
                modules, references, errors = _scripts(path, source)
                if path.endswith(".astro"):
                    for block in re.findall(
                        r"<style\b[^>]*>(.*?)</style>", source, re.I | re.S
                    ):
                        inputs, problems = _stylesheet(block)
                        styles.update(inputs)
                        errors.update(problems)
                    references.update(styles)
        except (SyntaxError, RecursionError):
            self.problems.add(f"Unreadable input: {path}")
            return
        self.problems.update(f"{path}: {reason}" for reason in errors)
        for module in modules:
            name = module.replace(".", "/") + ".py"
            if name in self.paths:
                self.callers[name].add(path)
            elif "/" not in name:
                for candidate in self.names[name]:
                    self.callers[candidate].add(path)
        for reference in references - {""}:
            relative = posixpath.normpath(
                posixpath.join(posixpath.dirname(path), reference)
            )
            targets = {
                reference,
                relative,
                reference.removeprefix("./"),
                reference + ".rb",
            }
            if reference in styles:
                targets = {relative}
                if reference.startswith("/") and path.startswith("Web/"):
                    site = "/".join(path.split("/")[:2])
                    targets = {site + reference, site + "/public" + reference}
                if not targets & self.paths:
                    self.problems.add(f"{path}: unresolved CSS reference {reference}")
            elif path.endswith((".ts", ".js", ".mjs", ".astro")):
                for suffix in (".ts", "/index.ts", ".js", ".astro"):
                    targets.add(relative + suffix)
                if relative.endswith(".js"):
                    targets.add(relative[:-3] + ".ts")
            if "/" not in reference and reference.endswith(".py"):
                targets.update(self.names.get(reference, ()))
            for target in targets & self.paths:
                # A root manifest invokes a test, but its other readers do
                # not themselves consume every test that manifest invokes.
                if target == "package.json" or target.endswith("/Project.swift"):
                    continue
                self.callers[target].add(path)
                # A shell regression also owns the child suites it launches.
                if "/Tools/Tests/" in path and "/Tools/Tests/" in target:
                    self.callers[path].add(target)
        if "/Tools/Tests/" in path:
            for name in re.findall(r"--workspace[= ]([\w@/-]+)", source):
                if name in sites:
                    self.labels[path].add("workspace:" + sites[name])
                else:
                    self.problems.add(f"{path}: unknown workspace {name}")

    def private_group(self, path):
        """Require a real test, and check every caller before skipping other domains."""
        match = re.fullmatch(
            r"Tools/([A-Za-z]\w*)/(Sources|Tests/Support|Tests/Fixtures)/[\w./-]+",
            path,
            re.ASCII,
        )
        if not match or match[1] not in self.inventory or ownership_input(path):
            return False
        group, folder = match.groups()
        implementation = folder == "Sources"
        if implementation and (
            not path.endswith((".py", ".rb")) or group in self.policy_groups
        ):
            return False
        if not all(tree.get(path) == "100644" for tree in self.modes):
            return False

        # Cross-language generators and release controllers need their own proof.
        # Restrict production shortcuts to isolated groups with a tested command
        # or just a library. A root command must itself have a discovered reader.
        pending = [path]
        visited = set()
        tested = False
        while pending:
            current = pending.pop()
            if current in visited:
                continue
            visited.add(current)
            if test_group(current):
                tested = True
            elif current.startswith(f"Tools/{group}/Tests/"):
                if not current.startswith(
                    (f"Tools/{group}/Tests/Support/", f"Tools/{group}/Tests/Fixtures/")
                ):
                    return False
            elif implementation and current.startswith(f"Tools/{group}/Sources/"):
                if ownership_input(current) or not current.endswith((".py", ".rb")):
                    return False
            elif implementation and "/" not in current and self.callers[current]:
                if not all(
                    reader == current or test_group(reader)
                    for reader in self.callers[current]
                ):
                    return False
            else:
                return False
            pending.extend(self.callers[current])
        return tested

    def site_scope(self, path, endpoints, *, uncertain, regular, private_test):
        if not path.startswith("Web/"):
            return None
        site = "/".join(path.split("/")[:2])
        # A renderer can import assets from another workspace. Even a known
        # site route cannot prove isolation when that edge might be missing.
        if uncertain or (
            site != str(INSTALLER_WORKSPACE)
            and f"workspace:{INSTALLER_WORKSPACE}" in endpoints
        ):
            return INSTALLER_HTML
        if site not in (self.sites or ()) or site in SITE_ROOTS:
            return None
        if workspace_guidance(path) and not self.callers[path] and regular:
            return "documentation"
        if site == str(INSTALLER_WORKSPACE) and not private_test:
            return None
        if re.fullmatch(SITE_FILES, path[len(site) + 1 :]):
            return "site " + site
        return None

    def chains(self, path):
        pending = deque([[path]])
        visited = {path}
        result = {}
        while pending:
            chain = pending.popleft()
            for label in sorted(self.labels.get(chain[-1], ())):
                # Membership alone cannot select a site for documentation.
                # Keep looking for an actual import in that same workspace.
                if (
                    len(chain) == 1
                    and label.startswith("workspace:")
                    and documentation_path(path)
                ):
                    continue
                if (
                    label.startswith("test:")
                    and result.get("group:" + label[5:]) == chain
                ):
                    continue
                result.setdefault(label, chain)
            for caller in sorted(self.callers.get(chain[-1], ())):
                if caller not in visited:
                    visited.add(caller)
                    pending.append([*chain, caller])
        return result


def _compiler_inputs(snapshots):
    # The artwork exporter also reads this list. Preserve the previous inputs
    # during a move. An unreadable list makes every RegionKit Swift file a candidate.
    result = set()
    for modes, files in snapshots:
        try:
            names = json.loads(files[REGION_COMPILER])
            if (
                modes[REGION_COMPILER] != "100644"
                or not isinstance(names, list)
                or not names
                or not all(
                    isinstance(name, str) and re.fullmatch(r"[A-Za-z_]\w*\.swift", name)
                    for name in names
                )
                or len(set(names)) != len(names)
            ):
                return None
        except (ValueError, KeyError):
            return None
        result.update(REGION_KIT + "Sources/" + name for name in names)
    return result or None


def tool_comparison(
    root: Path, paths, *revisions: str, audit=False, additions=None
) -> dict:
    """Return the proposed groups and shortest path to each downstream consumer."""
    changed = set(paths)
    snapshots = []
    problems = set()
    blobs = {}
    for revision in revisions or (":worktree",):
        try:
            snapshots.append(_read(root.resolve(), revision, changed, blobs, problems))
        except (OSError, ValueError, subprocess.SubprocessError) as error:
            problems.add(
                f"Unavailable tool inventory for {revision}: {type(error).__name__}"
            )
    consumers = _Consumers(snapshots)
    inventory = {
        group: sorted(languages)
        for group, languages in sorted(consumers.inventory.items())
    }
    problems.update(consumers.problems)
    # An owned Swift input can have no tool tests while still having a proven
    # web consumer. Keep graph failures separate from tool-only widening.
    uncertainty = sorted(problems)
    if not inventory:
        problems.add("No tool test groups found")
    chains, modes, required = {}, {}, set()
    scopes = {}
    compiler = _compiler_inputs(snapshots)
    regions = {}
    proven_empty = False
    for path in sorted(changed):
        endpoints = consumers.chains(path)
        declared = additions.suites_for_path(path) if additions else {}
        for source, suites in declared.items():
            for suite in sorted(suites):
                if suite.startswith(("group:", "site:")):
                    endpoints.setdefault(suite, [path, source])
                    if suite.startswith("group:"):
                        required.add(suite.removeprefix("group:"))
        if endpoints or not audit:
            chains[path] = endpoints
        history = [tree.get(path, "000000") for tree in consumers.modes]
        regular = set(history) == {"100644"}
        isolated = (
            workspace_test(path)
            and regular
            and not uncertainty
            and not consumers.callers[path]
            and path.rsplit("/tests/", 1)[0] in consumers.test_sites
        )
        site = consumers.site_scope(
            path,
            endpoints,
            uncertain=bool(uncertainty),
            regular=regular,
            private_test=isolated,
        )
        if site:
            scopes[path] = site
        # Apply the same documentation rule in a mixed edit as on its own.
        # Keep the chains above for real web readers and explicit checks.
        if documentation_path(path, scopes) and set(history) <= {"100644", "000000"}:
            proven_empty = True
            continue
        groups = {
            name.removeprefix("group:")
            for name in endpoints
            if name.startswith("group:")
        }
        checks = region_checks(path, compiler)
        if checks and not documentation_path(path):
            regions[path] = sorted(checks)
        boundary = path.startswith(REGION_TOOLS + "Boundaries/") and checks == {
            "region:gis"
        }
        generator = path.startswith(REGION_TOOLS) and (
            path.startswith(
                (
                    REGION_TOOLS + "Sources/",
                    REGION_TOOLS + "Artwork/",
                    REGION_TOOLS + "Boundaries/Inputs/release/",
                )
            )
            or path in {REGION_TOOLS + "aliases.json", REGION_TOOLS + "europe.json"}
        )
        if generator and "RegionKit" in inventory:
            groups.add("RegionKit")
        if (
            regular
            and not uncertainty
            and (boundary or generator and "RegionKit" in groups)
        ):
            scopes[path] = "region:gis" if boundary else "tool groups"
        if groups and not uncertainty and consumers.private_group(path):
            scopes[path] = "tool groups"
        isolated = isolated or (boundary and path in scopes and not groups)
        if workspace_test(path) and path.startswith(str(FLYOVER_WORKSPACE) + "/"):
            groups.add("Flyover")
        required.update(groups)
        if audit:
            continue
        if not regular:
            modes[path] = history
            if (
                len(history) < 2
                or revisions[0].startswith(":")
                or set(history) != {"100755"}
                or not test_group(path)
            ):
                problems.add(f"Unproven modes: {path}")
        if isolated:
            proven_empty = True
        if ownership_input(path) or not (
            groups or isolated or documentation_path(path, scopes)
        ):
            problems.add(f"No independent tool owner: {path}")
    # Reader groups normally imply these checks. A new caller outside those
    # groups must widen the assignment, including a caller removed by the PR.
    direct = {}
    labels = {
        "circleci:helpers": HELPERS,
        "command:snapshot-shards": SHARDS,
        "guard:lint": LINT_RULES,
    }
    checks = tool_checks(" ".join(sorted(required)) or ":empty")
    for path, readers in chains.items():
        needed = {labels[name] for name in labels.keys() & readers.keys()}
        if needed:
            direct[path] = sorted(needed)
            if not audit and needed.difference(checks):
                problems.add(f"Additional tool check required: {path}")
    if required - inventory.keys():
        problems.add("A required test group disappeared")
    if not required and not audit and not proven_empty:
        problems.add("No required group proven")
    groups = sorted(inventory if audit or problems else required)
    return {
        "scopes": scopes,
        "region_checks": regions,
        "direct_checks": direct,
        "empty": proven_empty and not required and not problems and not audit,
        "inventory": inventory,
        "groups": groups,
        "omitted": sorted(inventory.keys() - set(groups)),
        "required": sorted(required),
        "chains": chains,
        "uncertainty": uncertainty,
        "modes": modes,
        "fallback": sorted(problems),
    }


def tool_setup(root, selection, *, revision=None):
    """Trace test groups back to the shared Astro launcher and locked gems."""
    inputs = {"npm": "Tools/Web/Sources/astro_site.py", "bundler": "Gemfile"}
    full = dict.fromkeys(inputs, True)
    if selection == ":empty":
        return dict.fromkeys(inputs, False)
    if not selection or selection == "all":
        return full
    groups = set(selection.split(" "))
    problems = set()
    try:
        snapshot = _read(
            root.resolve(), revision or ":worktree", set(inputs.values()), {}, problems
        )
        graph = _Consumers([snapshot])
    except (OSError, ValueError, subprocess.SubprocessError):
        return full
    if problems or graph.problems or not groups <= graph.inventory.keys():
        return full
    setup = {}
    for key, path in inputs.items():
        endpoints = graph.chains(path)
        consumers = {
            name.removeprefix("group:")
            for name in endpoints
            if name.startswith("group:")
        }
        if not consumers or snapshot[0].get(path) != "100644":
            return full
        setup[key] = not groups.isdisjoint(consumers)
    return setup


def assignment_errors(preview, groups):
    """Detect mistakes projecting a comparison onto the existing tool job."""
    counts = Counter(groups)
    errors = [f"Duplicate tool group: {name}" for name in counts if counts[name] > 1]
    for name in sorted(counts.keys() - preview["inventory"].keys()):
        errors.append(f"Unknown tool group: {name}")
    required = preview["inventory"] if preview["fallback"] else preview["required"]
    for name in sorted(set(required) - counts.keys()):
        errors.append(f"Missing tool group: {name}")
    return errors


def projected_groups(preview, rows, *, required):
    """Compare inferred ownership with the language steps actually proposed."""
    inventory = preview["inventory"]
    assigned = defaultdict(list)
    for row in rows:
        language, _, suite = row["suite"].partition(":")
        if language not in ("python", "ruby"):
            continue
        if suite == "Tools/Tests":
            for group, languages in inventory.items():
                if language in languages:
                    assigned[group].append(language)
        elif suite.startswith("group:"):
            assigned[suite.removeprefix("group:")].append(language)

    complete = sorted(
        group
        for group, languages in assigned.items()
        if sorted(languages) == inventory.get(group)
    )
    preview["assigned"] = complete
    preview["unassigned"] = sorted(set(preview["required"]) - set(complete))
    # A route such as documentation can have incidental references in test
    # fixtures. Keep them visible without claiming the tool worker ran.
    if not assigned and not required:
        return []
    errors = assignment_errors(preview, complete)
    for group in sorted(assigned.keys() - set(complete)):
        errors.append(f"Invalid language assignment for tool group: {group}")
    return errors


def comparison_lines(preview):
    lines = ["Inferred tool groups: " + ", ".join(preview["required"])]
    if "assigned" in preview:
        lines.append(
            "Proposed tool groups: " + (", ".join(preview["assigned"]) or "none")
        )
        if preview["unassigned"]:
            lines.append(
                "  Inferred without a tool assignment: "
                + ", ".join(preview["unassigned"])
            )
    for endpoints in preview["chains"].values():
        for name, chain in endpoints.items():
            lines.append(f"  {' -> '.join(chain)} -> {name}")
    for path, history in preview["modes"].items():
        lines.append(f"  {path} modes: {' -> '.join(history)}")
    lines.extend(f"  Full tool suite: {reason}" for reason in preview["fallback"])
    if preview["omitted"] and preview.get("assigned", preview["groups"]):
        lines.append("  Proposed group omissions: " + ", ".join(preview["omitted"]))
    return lines
