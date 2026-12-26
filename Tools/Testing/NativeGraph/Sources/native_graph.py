"""Literal SwiftPM and Tuist input graph shared by validation and distribution."""

from __future__ import annotations

from dataclasses import dataclass, field
import json
import os
from pathlib import Path, PurePosixPath
import re
import subprocess

from Tools.repository import PROJECT_MANIFESTS


_GLOBAL_PATHS = {
    "Package.swift",
    "Package.resolved",
    *(path.as_posix() for path in PROJECT_MANIFESTS),
    "Workspace.swift",
    "Tuist.swift",
    ".swiftformat",
    ".mise.toml",
    ".xcode-version",
    "test",
    "simulator",
    "ide",
}
_GLOBAL_DIRECTORIES = (".github/", ".circleci/", "Tuist/")


def global_build_input(path: str) -> bool:
    """Inputs that can affect every native target, independent of the source graph."""
    return path in _GLOBAL_PATHS or path.startswith(_GLOBAL_DIRECTORIES)


SWIFT_TOKEN = re.compile(
    r'"""[\s\S]*?"""|"(?:\\.|[^"\\])*"|//[^\n]*|/\*[\s\S]*?\*/|[()\[\]{}]'
)
STRING = r'"(?:\\.|[^"\\])*"'


def _without_comments(text: str) -> str:
    return SWIFT_TOKEN.sub(
        lambda match: " " if match[0].startswith(("//", "/*")) else match[0], text
    )


def _end(text: str, start: int) -> int:
    stack = []
    pairs = {")": "(", "]": "[", "}": "{"}
    for match in SWIFT_TOKEN.finditer(text, start):
        token = match[0]
        if token in ("(", "[", "{"):
            stack.append(token)
        elif token in pairs:
            if not stack or stack.pop() != pairs[token]:
                raise ValueError("unbalanced Project.swift declaration")
            if not stack:
                return match.end()
    raise ValueError("unterminated Project.swift declaration")


def declarations(project: str) -> dict[str, str]:
    """Read whole literal target calls, without consuming the next declaration."""
    project = _without_comments(project)
    manifest = re.search(r"\blet project = Project\(", project)
    if manifest:
        project = project[manifest.end() :]
        array = re.search(
            r"\btargets:\s*(addingGroupedLibraryTests\(to:\s*)?\[", project
        )
        if not array:
            raise ValueError("unsupported Project.swift target list")
        start = array.end() - 1
        end = _end(project, start)
        suffix = r"\s*\)\s*," if array[1] else r"\s*,"
        if not re.match(suffix, project[end:]):
            raise ValueError("unsupported Project.swift target list expression")
        project = project[start + 1 : end - 1]
    result = {}
    call = re.compile(r'(?:\bunitTests|\.target)\(\s*name:\s*"(\w+)"\s*,')
    # Advance past each whole declaration. Its dependencies may contain nested
    # .target calls with platform conditions that also start with a literal name.
    offset = 0
    while match := call.search(project, offset):
        if manifest and project[offset : match.start()].strip(" \t\r\n,"):
            raise ValueError("target list must contain literal unitTests/.target calls")
        offset = _end(project, project.index("(", match.start()))
        window = project[match.start() : offset]
        if "sources:" not in window and "product:" not in window:
            raise ValueError(f"{match[1]} has no literal target sources")
        if match[1] in result:
            raise ValueError(f"duplicate target {match[1]}")
        result[match[1]] = window
    if manifest and project[offset:].strip(" \t\r\n,"):
        raise ValueError("target list must contain literal unitTests/.target calls")
    return result


def _array(window: str, field: str) -> str:
    match = re.search(rf"\b{field}\s*:\s*", window)
    if not match:
        if field == "sources":
            raise ValueError(f"missing {field}")
        return ""
    start = match.end()
    suffix = r"\s*[,)]"
    if field == "sources":
        paths = re.match(r"\.paths\(\s*", window[start:])
        if not paths:
            raise ValueError("sources must be a literal array passed to .paths")
        start += paths.end()
        suffix = r"\s*,?\s*\)\s*[,)]"
    if window[start : start + 1] != "[":
        raise ValueError(f"{field} must be a literal array")
    end = _end(window, start)
    if not re.match(suffix, window[end:]):
        raise ValueError(f"unsupported {field} expression")
    return window[start + 1 : end - 1]


def _strings(array: str, *, resources: bool = False) -> list[str]:
    # Only explicit Path arguments interpret // relative to the checkout.
    # Tuist treats a bare source or resource glob as a manifest-relative string.
    element = (
        rf"\.(?:folderReference\(\s*path|glob\(\s*pattern):\s*({STRING})\s*,?\s*\)"
        if resources
        else rf"({STRING})"
    )
    if re.sub(element, "", array).strip(" \t\r\n,"):
        raise ValueError("unsupported literal string array")
    values = [json.loads(match[1]) for match in re.finditer(element, array)]
    if any("\\" in value for value in values):
        raise ValueError("unsupported interpolated string")
    return values


def _repository_paths(values: list[str]) -> list[str]:
    if any(not value.startswith("//") for value in values):
        raise ValueError("expected a repository-relative // path")
    values = [value.removeprefix("//") for value in values]
    if any(
        not value or ".." in PurePosixPath(value).parts or value.startswith("/")
        for value in values
    ):
        raise ValueError("invalid repository-relative path")
    return [PurePosixPath(value).as_posix() for value in values]


def target_sources(window: str) -> list[str]:
    sources = _repository_paths(_strings(_array(window, "sources")))
    if not sources:
        raise ValueError("empty target sources")
    return sources


def target_resources(window: str) -> list[str]:
    return _repository_paths(_strings(_array(window, "resources"), resources=True))


def _family_sources(family: str, sources: list[str]) -> bool:
    # A shared source in a second bundle is also a consumer. A matching
    # bundle name or resource path alone does not establish membership.
    return any(source.startswith(f"Apple/Apps/{family}/") for source in sources)


def family_bundles(family: str, *projects: str) -> set[str]:
    """Read focused scheme membership without evaluating Package.swift."""
    return {
        name
        for project in projects
        for name, target in declarations(project).items()
        if name.endswith("Tests") and _family_sources(family, target_sources(target))
    }


def _script_paths(array: str) -> tuple[list[str], list[str]]:
    """A script file and its declared inputs both affect its target."""
    paths, inputs = [], []
    step = re.compile(r"\s*\.(?:pre|post)\s*\(")
    while array.strip():
        match = step.match(array)
        if not match:
            raise ValueError("unsupported target script declaration")
        end = _end(array, match.end() - 1)
        options = array[match.end() : end - 1]
        if re.search(r"\binputFileListPaths\s*:", options):
            raise ValueError("unsupported script input file list")
        inputs.extend(_strings(_array(options + ")", "inputPaths")))
        path = re.match(rf"\s*path:\s*({STRING})\s*(?:,|$)", options)
        if path:
            paths.append(json.loads(path[1]))
        elif not re.match(r"\s*script:", options):
            raise ValueError("expected a literal target script path or inline script")
        array = array[end:].lstrip().removeprefix(",")
    return _repository_paths(paths), _repository_paths(inputs)


def _dependencies(array: str) -> set[str]:
    # A platform-specific updater still has a host. Include its tests regardless
    # of which destination is running the selection command.
    condition = r"\s*,\s*condition:\s*\.when\(\s*\[\s*\.(?:catalyst|ios)\s*\]\s*\)"
    pattern = rf'\.(external|target)\(\s*name:\s*"(\w+)"(?:{condition})?\s*\)'
    if re.sub(pattern, "", array).strip(" \t\r\n,"):
        raise ValueError("unsupported target dependency expression")
    return {
        ("product:" if match[1] == "external" else "target:") + match[2]
        for match in re.finditer(pattern, array)
    }


def input_prefix(pattern: str) -> str:
    # Select the enclosing directory for globs. This deliberately includes new
    # fixtures, deleted files, and snapshot references without filesystem globs.
    prefix = re.split(r"[*?\[]", pattern, maxsplit=1)[0]
    if prefix != pattern:
        prefix = prefix.rpartition("/")[0]
    return "" if prefix == "." else prefix.rstrip("/")


def owns_path(pattern: str, path: str) -> bool:
    """Include the entire fixed prefix of a glob so a new source cannot be missed."""
    prefix = input_prefix(pattern)
    return not prefix or path == prefix or path.startswith(prefix + "/")


def _unit_test_dependencies(project: str) -> set[str]:
    helper = re.search(
        r"func unitTests\([\s\S]*?\) -> (?:ProjectDescription\.)?Target\s*\{",
        project,
    )
    if not helper:
        if re.search(r"\bunitTests\(\s*name:", project):
            raise ValueError("unsupported or missing unitTests helper")
        return set()
    signature = helper[0]
    for parameter in ("resources", "extraPackageProducts", "scripts"):
        if re.search(rf"\b{parameter}:", signature) and not re.search(
            rf"\b{parameter}:\s*(?:\[\w+\]|\w+)\s*=\s*\[\s*\]\s*[,)]",
            signature,
        ):
            raise ValueError(f"unsupported unitTests helper {parameter} default")
    start = helper.end() - 1
    body = project[start : _end(project, start)]
    for parameter in ("dependencies", "sources", "resources", "scripts"):
        if (
            parameter == "dependencies" or re.search(rf"\b{parameter}:", signature)
        ) and not re.search(rf"\b{parameter}:\s*{parameter}\s*[,)]", body):
            raise ValueError(f"unsupported unitTests helper {parameter} forwarding")
    match = re.search(r"var dependencies: \[TargetDependency\] = (\[[\s\S]*?\])", body)
    if not match:
        raise ValueError("unsupported unitTests helper dependencies")
    dependency_section = body[1 : body.index("return .target(")]
    known = re.compile(
        r"\s*var dependencies: \[TargetDependency\] = \[[\s\S]*?\]"
        r"\s*for product in extraPackageProducts\s*\{"
        r"\s*dependencies.append\(\.external\(name: product\)\)\s*\}\s*"
    )
    if not known.fullmatch(dependency_section):
        raise ValueError("unsupported unitTests helper dependency construction")
    array = match[1][1:-1].replace(".external(name: productDependency),", "")
    return _dependencies(array)


def read_projects(root: Path) -> list[str]:
    return [(root / manifest).read_text() for manifest in PROJECT_MANIFESTS]


def read_package(root: Path, *, timeout: float | None = None) -> dict:
    return json.loads(
        subprocess.run(
            ["swift", "package", "dump-package"],
            timeout=timeout,
            cwd=root,
            capture_output=True,
            text=True,
            check=True,
        ).stdout
    )


def attribution_configs(root: Path, *, tracked_only: bool = False) -> dict[str, str]:
    """Discover local reports, including a new checkout's untracked products."""
    root = root.resolve()
    paths = subprocess.check_output(
        [
            "git",
            "ls-files",
            "-z",
            "--cached",
            *([] if tracked_only else ["--others", "--exclude-standard"]),
            "--",
            ":(glob)**/attribution-sources.json",
            ":(exclude)Plans/",
        ],
        cwd=root,
        timeout=30,
    )
    return attribution_outputs(
        (os.fsdecode(raw) for raw in sorted(set(paths.split(b"\0")) - {b""})),
        (lambda path: _read_attribution(root, path)),
        lambda path: (root / path).resolve() == root / path,
    )


def _read_attribution(root, path):
    source = root / path
    if source.resolve() != source or not source.is_file():
        raise ValueError(f"Missing or linked attribution configuration: {path}")
    return source.read_bytes()


def attribution_outputs(paths, read, safe):
    """Validate a discovered output within the declaring module, in any version."""
    outputs = {}
    for path in paths:
        config = json.loads(read(path).decode("utf-8"))
        output = config.get("output") if isinstance(config, dict) else None
        if (
            not isinstance(output, str)
            or PurePosixPath(output).is_absolute()
            or PurePosixPath(output).as_posix() != output
            or ".." in PurePosixPath(output).parts
            or not output.endswith(".json")
            or output == path
            or output in outputs.values()
            or not PurePosixPath(output).is_relative_to(PurePosixPath(path).parent)
            or not safe(output)
        ):
            raise ValueError(f"Invalid or duplicate attribution output in {path}")
        outputs[path] = output
    return outputs


@dataclass
class NativeGraph:
    roots: dict[str, list[str]]
    dependencies: dict[str, set[str]]
    bundles: dict[str, str]
    host_tests: dict[str, str]
    resources: set[str] = field(default_factory=set)
    scripts: set[str] = field(default_factory=set)
    products: dict[str, str] = field(default_factory=dict)
    app_sources: dict[str, list[str]] = field(default_factory=dict)
    bundle_sources: dict[str, list[str]] = field(default_factory=dict)
    resource_roots: dict[str, list[str]] = field(default_factory=dict)
    script_inputs: dict[str, list[str]] = field(default_factory=dict)
    attribution: dict[str, str] = field(default_factory=dict)
    project_indices: dict[str, int] = field(default_factory=dict)

    @classmethod
    def read(cls, package: dict, *projects: str) -> "NativeGraph":
        roots, dependencies, bundles, host_tests = {}, {}, {}, {}
        resources, scripts = set(), set()
        products, app_sources, bundle_sources = {}, {}, {}
        resource_roots, script_roots = {}, {}
        targets = package["targets"]
        names = {target["name"] for target in targets}
        for target in targets:
            node = "package:" + target["name"]
            path = target.get("path")
            if not path:
                raise ValueError(f"{node} needs an explicit package path")
            if PurePosixPath(path).is_absolute() or ".." in PurePosixPath(path).parts:
                raise ValueError(f"{node} needs a repository-relative package path")
            path = PurePosixPath(path).as_posix()
            roots[node] = [path]
            for resource in target.get("resources", []):
                relative = PurePosixPath(resource["path"])
                if relative.is_absolute() or ".." in relative.parts:
                    raise ValueError(f"unsupported package resource in {node}")
                pattern = str(PurePosixPath(path) / relative)
                resources.add(pattern)
                resource_roots.setdefault(node, []).append(pattern)
            dependencies[node] = set()
            for dependency in target.get("dependencies", []):
                kind = next(
                    (
                        key
                        for key in ("target", "byName", "product")
                        if key in dependency
                    ),
                    None,
                )
                if kind is None:
                    raise ValueError(f"unsupported package dependency in {node}")
                name = dependency[kind][0]
                prefix = (
                    "package:" if kind != "product" and name in names else "product:"
                )
                dependencies[node].add(prefix + name)
            if target.get("type") == "test":
                host_tests[target["name"]] = node
        for product in package.get("products", []):
            dependencies["product:" + product["name"]] = {
                "package:" + name for name in product["targets"]
            }
        # Some test fixtures omit products. The real dump always supplies them.
        if "products" not in package:
            for name in names:
                dependencies["product:" + name] = {"package:" + name}

        project_indices = {}
        for index, project in enumerate(projects):
            helper_dependencies = _unit_test_dependencies(_without_comments(project))
            targets = declarations(project)
            if not targets:
                raise ValueError("Project.swift has no target declarations")
            for name, window in targets.items():
                node = "target:" + name
                if node in roots:
                    raise ValueError(f"duplicate target {name} across projects")
                project_indices[node] = index
                try:
                    inputs = target_resources(window)
                    resources.update(inputs)
                    if inputs:
                        resource_roots[node] = inputs
                    sources = target_sources(window)
                    paths, script_inputs = _script_paths(_array(window, "scripts"))
                    scripts.update(paths)
                    if script_inputs:
                        script_roots[node] = script_inputs
                    roots[node] = sources + inputs + paths + script_inputs
                    # Developer apps can share a product's directory without
                    # contributing to the shipping host.
                    if re.search(r"\bproduct:\s*\.app\b", window):
                        app_sources[name] = sources
                        if any(
                            re.match(r"^Apple/Apps/[^/]+/App/", path)
                            for path in sources
                        ):
                            products[name] = node
                    dependencies[node] = _dependencies(_array(window, "dependencies"))
                    if window.startswith("unitTests("):
                        product = re.search(
                            r'productDependency:\s*"(\w+)"\s*[,)]', window
                        )
                        if not product:
                            raise ValueError("missing literal productDependency")
                        dependencies[node] |= helper_dependencies | {
                            "product:" + product[1]
                        }
                        dependencies[node] |= {
                            "product:" + product
                            for product in _strings(
                                _array(window, "extraPackageProducts")
                            )
                        }
                    if name.endswith("Tests"):
                        bundles[name] = node
                        bundle_sources[name] = sources
                except ValueError as error:
                    raise ValueError(f"{name}: {error}") from error
        if len(bundles) < 15:
            raise ValueError(f"only found {len(bundles)} test bundles")
        missing = {
            dependency
            for items in dependencies.values()
            for dependency in items
            if dependency.startswith("target:") and dependency not in dependencies
        }
        if missing:
            raise ValueError(f"missing target declarations: {sorted(missing)}")
        return cls(
            roots,
            dependencies,
            bundles,
            host_tests,
            resources,
            scripts=scripts,
            products=products,
            app_sources=app_sources,
            bundle_sources=bundle_sources,
            resource_roots=resource_roots,
            script_inputs=script_roots,
            project_indices=project_indices,
        )

    def add_attribution(self, configs: dict[str, str]) -> None:
        """A report's resource consumers also depend on its generating inputs."""
        for path, output in configs.items():
            for node, patterns in self.resource_roots.items():
                if any(owns_path(pattern, output) for pattern in patterns):
                    self.roots[node].append(path)
                    self.attribution[path] = output

    def family_bundles(self, family: str) -> set[str]:
        return {
            name
            for name, sources in self.bundle_sources.items()
            if _family_sources(family, sources)
        }

    def owners(self, path: str) -> set[str]:
        return {
            node
            for node, patterns in self.roots.items()
            if any(owns_path(pattern, path) for pattern in patterns)
        }

    def dependency_closure(self, targets: list[str], remote: set[str]) -> set[str]:
        """Require every local edge. Only proven remote products can be leaves."""
        pending = {"target:" + name for name in targets}
        visited = set()
        while pending:
            node = pending.pop()
            visited.add(node)
            if node in remote and node not in self.dependencies:
                continue
            pending.update(self.dependencies[node] - visited)
        return visited

    def reverse_dependencies(self) -> dict[str, set[str]]:
        reverse: dict[str, set[str]] = {}
        for node, dependencies in self.dependencies.items():
            for dependency in dependencies:
                reverse.setdefault(dependency, set()).add(node)
        return reverse

    @staticmethod
    def consumers(
        owners: set[str], reverse: dict[str, set[str]]
    ) -> dict[str, list[str]]:
        """Keep one deterministic witness per consumer, even in a cyclic graph."""
        chains = {node: [node] for node in sorted(owners)}
        frontier = list(chains)
        for node in frontier:
            for dependent in sorted(reverse.get(node, ())):
                if dependent not in chains:
                    chains[dependent] = [*chains[node], dependent]
                    frontier.append(dependent)
        return chains
