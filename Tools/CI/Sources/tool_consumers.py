"""Preview grouped tool tests. No path in this module authorizes a skip.

Build the reverse index once, without executing the files being compared.
Edges from earlier trees can add consumers, but only the final tree describes
the groups that can actually run. The native graph still owns iOS bundles.
"""

from __future__ import annotations

import ast
from collections import Counter, defaultdict, deque
from dataclasses import dataclass
import json
from pathlib import Path
import posixpath
import re
import subprocess

from Tools.CI.Sources.ci_declarations import ownership_input
from Tools.CI.Sources.ci_inventory import Inventory
from Tools.InstallerKit.Registry.Sources.installer_inputs import INSTALLER_HTML
from Tools.CI.Sources.ci_paths import (
    HELPERS,
    LINT_RULES,
    SHARDS,
    tool_checks,
    direct_tool_check,
    REGION_COMPILER,
    REGION_KIT,
    SITE_FILES,
    SITE_ROOTS,
    documentation_path,
    region_input,
)
from Tools.repository import (
    ASTRO_LAUNCHERS,
    FIXTURE_INPUTS,
    FLYOVER_WORKSPACE,
    INSTALLER_WORKSPACE,
    fixture_inputs,
    fixture_reader,
    test_group,
    workspace_guidance,
    workspace_test,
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
        or "/Tests/" in path
        and path.endswith(FIXTURE_INPUTS)
        or path.startswith((".circleci/", ".github/workflows/"))
        and path.endswith(".yml")
        or mode == "100755"
        and "." not in posixpath.basename(path)
    )


def _read(tree):
    """Decode only candidate sources. Asset names still participate in resolution."""
    problems = set()
    paths = []
    for path, mode in tree.modes.items():
        if mode == "040000":
            continue
        if mode == "000000" and (_source(path, "100755") or path.startswith("Web/")):
            problems.add(f"Missing tool input: {path}")
        elif _source(path, mode):
            if mode not in ("100644", "100755"):
                problems.add(f"Unsafe tool input: {path}")
            else:
                paths.append(path)
    tree.load(paths)
    files = {path: tree.read(path).decode() for path in paths}
    return files, problems, _compiler_inputs(tree.modes, files)


@dataclass(frozen=True)
class _References:
    modules: frozenset = frozenset()
    paths: frozenset = frozenset()
    errors: frozenset = frozenset()
    styles: frozenset = frozenset()
    imports: frozenset = frozenset()
    members: frozenset = frozenset()
    directories: frozenset = frozenset()
    # Keep syntax separate from commands and strings inferred by the live selector.
    python_imports: tuple = ()
    dynamic_import: bool = False


def _literal(node):
    return (
        node.value
        if isinstance(node, ast.Constant) and isinstance(node.value, str)
        else ""
    )


def _python(path, source):
    imports, members, subtrees = set(), set(), set()
    statements = []
    dynamic_import = False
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
            subtrees.add(directory + "/")

    # ast.walk visits siblings before their children. That lets a later
    # assignment erase the target of an earlier open(path) or script call.
    # Visit each statement and its reads before processing the next one.
    def source_order(node):
        yield node
        for child in ast.iter_child_nodes(node):
            yield from source_order(child)

    for node in source_order(tree):
        if isinstance(node, ast.Import):
            statements.append(node)
            for alias in node.names:
                imports.add(alias.name)
        elif isinstance(node, ast.ImportFrom):
            statements.append(node)
            parent = node.module or ""
            if node.level:
                prefix = path.split("/")[: -node.level]
                parent = ".".join([*prefix, parent]).rstrip(".")
            modules.add(parent)
            # Importing from a module names symbols. Our namespace directories
            # have no __init__.py, so their children must be actual modules.
            for alias in node.names:
                if (
                    parent.startswith("importlib") or parent in ("glob", "os")
                ) and alias.asname:
                    aliases[alias.asname] = alias.name
                members.add((parent, alias.name))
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
                        imports.add(name)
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
                    imports.add(module)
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
            # Only this invocation loads exactly the groups from test_group.
            if name in ("__import__", "import_module", "run_module") and not (
                path
                in {
                    "Tools/Testing/Sources/tool_tests.py",
                    "Tools/Testing/ToolRunner/Sources/tool_tests.py",
                }
                and name == "import_module"
                and node.args
                and isinstance(node.args[0], ast.Name)
                and node.args[0].id == "name"
            ):
                dynamic_import = True
                if (
                    node.args
                    and (module := _literal(node.args[0]))
                    and not module.startswith(".")
                ):
                    imports.add(module)
                else:
                    errors.add("dynamic Python import")
            if name in ("spec_from_file_location", "run_path", "SourceFileLoader"):
                dynamic_import = True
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
    return _References(
        frozenset(modules),
        frozenset(paths),
        frozenset(errors),
        imports=frozenset(imports),
        members=frozenset(members),
        directories=frozenset(subtrees),
        python_imports=tuple(statements),
        dynamic_import=dynamic_import,
    )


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
            if (
                path
                in {
                    "Tools/Testing/Sources/tool_tests.rb",
                    "Tools/Testing/ToolRunner/Sources/tool_tests.rb",
                }
                and argument == "file"
            ):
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


def _parse(path, source):
    try:
        if path.endswith(".py"):
            return _python(path, source)
        styles = set()
        if path.endswith(".css"):
            styles, errors = _stylesheet(source)
            paths, modules = styles, set()
        else:
            modules, paths, errors = _scripts(path, source)
            if path.endswith(".astro"):
                for block in re.findall(
                    r"<style\b[^>]*>(.*?)</style>", source, re.I | re.S
                ):
                    inputs, problems = _stylesheet(block)
                    styles.update(inputs)
                    errors.update(problems)
                paths.update(styles)
        # Keep extensionless launchers on the live script rules while checking
        # their Python imports with exactly the same syntax as .py modules.
        launcher = (
            _python(path, source)
            if source.startswith("#!") and "python" in source.partition("\n")[0]
            else None
        )
        return _References(
            frozenset(modules),
            frozenset(paths),
            frozenset(errors),
            frozenset(styles),
            python_imports=launcher.python_imports if launcher else (),
            dynamic_import=launcher.dynamic_import if launcher else False,
        )
    except (SyntaxError, RecursionError):
        return _References(errors=frozenset({"unreadable input"}))


class _Consumers:
    def __init__(self, snapshots, inventory):
        self.edges = {}
        self.callers = defaultdict(set)
        self.labels = defaultdict(set)
        self.problems = set()
        self.inventory = defaultdict(set)
        self.modes = [modes for _, modes, _ in snapshots]
        self.present = defaultdict(set)
        groups = defaultdict(set)
        for tree, modes, _ in snapshots:
            for path in modes:
                self.present[path].add(tree.identity)
                if group := test_group(path):
                    groups[group].add(tree.identity)
        self.paths = self.present.keys()
        self.names = defaultdict(set)
        self._labels()
        # A terminal check is an edge too. A command may have been executable
        # in only one version, or a group's last test may have moved.
        for path, labels in self.labels.items():
            for label in labels:
                versions = self.present[path]
                if label.startswith("group:"):
                    versions = versions & groups[label[6:]]
                elif label == "command:" + path:
                    versions = {
                        t.identity
                        for t, modes, _ in snapshots
                        if modes.get(path) == "100755"
                    }
                self.edges[path, label] = {(path, "convention"): versions}
        self.policy_groups = {
            p.split("/")[1]
            for p in self.paths
            if p.startswith("Tools/") and ownership_input(p)
        }
        self.sites = None
        self.test_sites = None
        sites = self._workspaces(snapshots)
        versions = defaultdict(set)
        for tree, _, files in snapshots:
            for path, source in files.items():
                if path.endswith(FIXTURE_INPUTS):
                    self._fixture(tree, path, source)
                else:
                    versions[path, source].add(tree.identity)
        for (path, source), identities in versions.items():
            refs = inventory.references_for(path, source)
            self._add_source(path, source, sites, refs, identities)

    def _fixture(self, tree, path, source):
        reader = fixture_reader(path)
        try:
            inputs = fixture_inputs(source)
        except ValueError as error:
            self.problems.add(f"{path}: {error}")
            return
        for name in (reader, *inputs):
            if tree.modes.get(name) not in ("100644", "100755"):
                self.problems.add(f"{path}: missing or unsafe file {name}")
        self._edge(path, reader, {tree.identity}, "fixture", path)
        for name in inputs:
            self._edge(name, reader, {tree.identity}, "fixture", path)

    def _edge(self, target, reader, versions, kind, source=None):
        if not reader.startswith("workspace:"):
            self.callers[target].add(reader)
        # Preserve a possible cross-tree link for selection. Only give a
        # version credit if both ends of that link existed in it.
        versions = versions & self.present.get(target, set())
        if not reader.startswith("workspace:"):
            versions = versions & self.present.get(reader, set())
        if not versions:
            kind = "inferred"
        evidence = self.edges.setdefault((target, reader), {})
        evidence.setdefault((source or reader, kind), set()).update(versions)

    def _labels(self):
        # Index all known paths once. Multiple same-named matches add edges.
        for path in self.paths:
            self.names[posixpath.basename(path)].add(path)
            if check := direct_tool_check(path):
                self.labels[path].add(
                    {
                        LINT_RULES: "guard:lint",
                        SHARDS: "command:snapshot-shards",
                        HELPERS: "circleci:helpers",
                    }[check]
                )
            if group := test_group(path):
                if path in self.modes[-1]:
                    self.inventory[group].add(
                        "python" if path.endswith(".py") else "ruby"
                    )
                self.labels[path].add("group:" + group)
                self.labels[path].add("test:" + group)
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
        sites = defaultdict(lambda: defaultdict(set))
        for tree, modes, files in snapshots:
            registered = set()
            unit_sites = set()
            packages = {}
            readers = defaultdict(set)
            try:
                workspaces = tree.workspaces() if "package.json" in files else {}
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
            except (KeyError, TypeError, ValueError, AttributeError) as error:
                self.problems.add(f"Invalid workspace inventory: {error}")
            # A bare npm import can resolve through any package export. Link
            # each input to the consuming manifest so transitive readers and
            # edges removed in a later revision remain visible.
            for name, site in packages.items():
                sites[name][site].add(tree.identity)
                for path in self.paths:
                    if path.startswith(site + "/"):
                        self.labels[path].add("workspace:" + site)
                        if path in modes:
                            self._edge(
                                path,
                                "workspace:" + site,
                                {tree.identity},
                                "workspace",
                                site + "/package.json",
                            )
                        for manifest in readers.get(name, ()):
                            self._edge(path, manifest, {tree.identity}, "workspace")
            self.sites = registered if self.sites is None else self.sites & registered
            self.test_sites = (
                unit_sites if self.test_sites is None else self.test_sites & unit_sites
            )

        return sites

    def _add_source(self, path, source, sites, refs, versions):
        self.problems.update(f"{path}: {reason}" for reason in refs.errors)
        # A name imported from a module is a symbol. For a namespace
        # directory the same syntax imports a child module instead.
        imports = dict.fromkeys(refs.imports, versions)
        for parent, member in refs.members:
            module_path = parent.replace(".", "/") + ".py"
            namespaces = versions - self.present.get(module_path, set())
            if namespaces:
                imports.setdefault(f"{parent}.{member}", namespaces)
        for module in refs.modules | imports.keys():
            name = module.replace(".", "/") + ".py"
            if name in self.paths:
                kind = (
                    "import"
                    if module in imports
                    or any(parent == module for parent, _ in refs.members)
                    else "inferred"
                )
                self._edge(name, path, imports.get(module, versions), kind)
            elif module in imports and module.startswith("Tools."):
                self.problems.add(f"{path}: unknown Python import {module}")
            elif "/" not in name:
                for candidate in self.names[name]:
                    self._edge(candidate, path, versions, "inferred")
        references = refs.paths
        if refs.directories:
            prefixes = tuple(refs.directories)
            references = references | {
                name for name in self.paths if name.startswith(prefixes)
            }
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
            if reference in refs.styles:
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
                self._edge(
                    target,
                    path,
                    versions,
                    "import" if reference in refs.styles else "inferred",
                )
                # A shell regression also owns the child suites it launches.
                if "/Tools/Tests/" in path and "/Tools/Tests/" in target:
                    self._edge(path, target, versions, "script", path)
        if "/Tools/Tests/" in path:
            for name in re.findall(r"--workspace[= ]([\w@/-]+)", source):
                if name not in sites:
                    self.problems.add(f"{path}: unknown workspace {name}")
                for site, registered in sites.get(name, {}).items():
                    self.labels[path].add("workspace:" + site)
                    self._edge(
                        path, "workspace:" + site, versions & registered, "script", path
                    )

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


def _compiler_inputs(modes, files):
    # The artwork exporter reads the same list. An unreadable version
    # makes every RegionKit Swift file a candidate.
    try:
        names = json.loads(files[REGION_COMPILER])
    except (ValueError, KeyError):
        return None
    if (
        modes[REGION_COMPILER] != "100644"
        or not isinstance(names, list)
        or not names
        or not all(
            isinstance(name, str)
            and re.fullmatch(r"[A-Za-z_]\w*\.swift", name, re.ASCII)
            for name in names
        )
        or len(set(names)) != len(names)
    ):
        return None
    return {REGION_KIT + "Sources/" + name for name in names}


def _graph(inventory, revisions, changed):
    snapshots = {}
    modes = []
    problems = set()
    compiler = set()
    # Include the setup inputs even for a hypothetical edit. Then a preview
    # and setup for that checkout resolve readers against the same paths.
    extra = (
        frozenset(
            path
            for path in changed
            if path != "Gemfile"
            and not _source(path, "100755")
            and not path.startswith("Web/")
        )
        if ":worktree" in revisions
        else frozenset()
    )
    for revision in revisions:
        try:
            tree = inventory.tree(revision)
            if revision == ":worktree":
                for path in changed:
                    if tree.modes.get(path) == "000000":
                        problems.add(f"Missing tool input: {path}")
                    elif tree.modes.get(path) == "120000":
                        problems.add(f"Linked tool input: {path}")
            files, failures, inputs = inventory.sources_for(tree)
            if inputs is None:
                compiler = None
            elif compiler is not None:
                compiler.update(inputs)
            problems.update(failures)
            if tree not in snapshots:
                names = {
                    path: mode
                    for path, mode in tree.modes.items()
                    if mode not in ("040000", "000000")
                    and (
                        revision != ":worktree"
                        or path in extra
                        or path == "Gemfile"
                        or path.startswith("Web/")
                        or _source(path, "100755")
                    )
                }
                snapshots[tree] = (tree, names, files)
            modes.append(snapshots[tree][1])
        except (OSError, KeyError, ValueError, subprocess.SubprocessError) as error:
            problems.add(
                f"Unavailable tool inventory for {revision}: {type(error).__name__}"
            )
            modes.append({})
            compiler = None
            tree = None
    # The execution slot must be last even when it aliases a historical tree.
    # A failed read cannot turn an older inventory into a list of runnable tests.
    if tree is None:
        snapshots[None] = (None, {}, {})
    else:
        snapshots[tree] = snapshots.pop(tree)
    values = list(snapshots.values())
    key = tuple(snapshots), extra
    if key not in inventory.graphs:
        inventory.graphs[key] = _Consumers(values, inventory)
    graph = inventory.graphs[key]
    return graph, modes, problems | graph.problems, compiler


def tool_comparison(
    root: Path,
    paths,
    *revisions: str,
    audit=False,
    additions=None,
    inventory=None,
    edges=None,
) -> dict:
    """Return the proposed groups and shortest path to each downstream consumer."""
    changed = set(paths)
    inventory = inventory or Inventory(root)
    revisions = revisions or (":worktree",)
    consumers, slots, problems, compiler = _graph(inventory, revisions, changed)
    if edges is not None:
        edges.update(consumers.edges)
    available = {
        group: sorted(languages)
        for group, languages in sorted(consumers.inventory.items())
    }
    # An owned Swift input can have no tool tests while still having a proven
    # web consumer. Keep graph failures separate from tool-only widening.
    uncertainty = sorted(problems)
    if not available:
        problems.add("No tool test groups found")
    chains, modes, required = {}, {}, set()
    scopes = {}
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
        history = [tree.get(path, "000000") for tree in slots]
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
        region = region_input(
            path, compiler, declared=frozenset().union(*declared.values())
        )
        if region.checks and not documentation_path(path):
            regions[path] = sorted(region.checks)
        if region.tool_scope == "tool groups":
            groups.add("RegionKit")
        if (
            regular
            and not uncertainty
            and region.tool_scope
            and groups <= available.keys()
        ):
            scopes[path] = region.tool_scope
        if groups and not uncertainty and consumers.private_group(path):
            scopes[path] = "tool groups"
        isolated = isolated or (scopes.get(path) == "region:gis" and not groups)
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
    if required - available.keys():
        problems.add("A required test group disappeared")
    if not required and not audit and not proven_empty:
        problems.add("No required group proven")
    groups = sorted(available if audit or problems else required)
    return {
        "scopes": scopes,
        "region_checks": regions,
        "direct_checks": direct,
        "empty": proven_empty and not required and not problems and not audit,
        "inventory": available,
        "groups": groups,
        "omitted": sorted(available.keys() - set(groups)),
        "required": sorted(required),
        "chains": chains,
        "uncertainty": uncertainty,
        "modes": modes,
        "fallback": sorted(problems),
    }


def tool_setup(root, selection, *, revision=None, inventory=None):
    """Trace test groups back to the shared Astro launcher and locked gems."""
    inputs = {"npm": ASTRO_LAUNCHERS, "bundler": ("Gemfile",)}
    full = dict.fromkeys(inputs, True)
    if selection == ":empty":
        return dict.fromkeys(inputs, False)
    if not selection or selection == "all":
        return full
    groups = set(selection.split(" "))
    graph, modes, problems, _ = _graph(
        inventory or Inventory(root),
        (revision or ":worktree",),
        set().union(*inputs.values()),
    )
    if problems or not groups <= graph.inventory.keys():
        return full
    setup = {}
    for key, candidates in inputs.items():
        # A missing or ambiguous launcher cannot prove which groups skip setup.
        present = modes[0].keys() & candidates
        if len(present) != 1:
            return full
        path = present.pop()
        endpoints = graph.chains(path)
        consumers = {
            name.removeprefix("group:")
            for name in endpoints
            if name.startswith("group:")
        }
        if not consumers or modes[0].get(path) != "100644":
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
