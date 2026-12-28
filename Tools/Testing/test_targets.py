"""Read Swift target declarations for native runners and direct-import checks."""

import json
from pathlib import Path, PurePosixPath
import re

from Tools.repository import PROJECT_MANIFESTS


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
    match = re.search(rf"\b{field}:\s*", window)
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


def _strings(array: str) -> list[str]:
    element = rf"({STRING})"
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


def _dependencies(array: str) -> set[str]:
    # Scan imports on both platforms, including dependencies conditioned on Catalyst.
    condition = r"\s*,\s*condition:\s*\.when\(\s*\[\s*\.(?:catalyst|ios)\s*\]\s*\)"
    pattern = rf'\.(external|target)\(\s*name:\s*"(\w+)"(?:{condition})?\s*\)'
    if re.sub(pattern, "", array).strip(" \t\r\n,"):
        raise ValueError("unsupported target dependency expression")
    return {
        ("product:" if match[1] == "external" else "target:") + match[2]
        for match in re.finditer(pattern, array)
    }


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
    if "extraPackageProducts:" in signature and not re.search(
        r"\bextraPackageProducts:\s*\[String\]\s*=\s*\[\s*\]\s*[,)]", signature
    ):
        raise ValueError("unsupported unitTests helper extraPackageProducts default")
    start = helper.end() - 1
    body = project[start : _end(project, start)]
    for parameter in ("dependencies", "sources"):
        if (
            parameter == "dependencies" or re.search(rf"\b{parameter}:", signature)
        ) and not re.search(rf"\b{parameter}:\s*{parameter}\s*[,)]", body):
            raise ValueError(f"unsupported unitTests helper {parameter} forwarding")
    match = re.fullmatch(
        r"\s*var dependencies: \[TargetDependency\] = \[([\s\S]*?)\]"
        r"\s*for product in extraPackageProducts\s*\{"
        r"\s*dependencies.append\(\.external\(name: product\)\)\s*\}\s*",
        body[1 : body.index("return .target(")],
    )
    if not match:
        raise ValueError("unsupported unitTests helper dependency construction")
    array, links = re.subn(
        r"\.external\(\s*name:\s*productDependency\s*\)", "", match[1]
    )
    if links != 1:
        raise ValueError("unitTests must link productDependency exactly once")
    return _dependencies(array)


def read_projects(root: Path) -> list[str]:
    return [(root / manifest).read_text() for manifest in PROJECT_MANIFESTS]


def direct_dependencies(package: dict, *projects: str) -> dict[str, set[str]]:
    """Expand a local product to its exported modules once. Transitive imports stay illegal."""
    products = {
        product["name"]: set(product["targets"]) for product in package["products"]
    }

    def modules(dependency):
        kind, name = dependency.split(":")
        if kind == "product" and name in products:
            return products[name]
        return {name}

    dependencies = {}
    for target in package["targets"]:
        direct = set()
        for dependency in target.get("dependencies", []):
            if "product" in dependency:
                direct.update(modules("product:" + dependency["product"][0]))
            elif "target" in dependency:
                direct.add(dependency["target"][0])
            elif "byName" in dependency:
                direct.add(dependency["byName"][0])
            else:
                raise ValueError(f"unsupported dependency for {target['name']}")
        dependencies["package:" + target["name"]] = direct

    for project in projects:
        helper = _unit_test_dependencies(_without_comments(project))
        targets = declarations(project)
        if not targets:
            raise ValueError("Project.swift has no target declarations")
        for name, window in targets.items():
            node = "target:" + name
            if node in dependencies:
                raise ValueError(f"duplicate target {name} across projects")
            direct = _dependencies(_array(window, "dependencies"))
            if window.startswith("unitTests("):
                product = re.search(r'productDependency:\s*"(\w+)"\s*[,)]', window)
                if not product:
                    raise ValueError(f"{name}: missing literal productDependency")
                direct |= helper | {"product:" + product[1]}
                direct.update(
                    "product:" + extra
                    for extra in _strings(_array(window, "extraPackageProducts"))
                )
            dependencies[node] = set().union(*(modules(dep) for dep in direct))
    return dependencies


def snapshot_bundles(project_text: str) -> list[str]:
    return sorted(
        name for name in declarations(project_text) if name.endswith("SnapshotTests")
    )
