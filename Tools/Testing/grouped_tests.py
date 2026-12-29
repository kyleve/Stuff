"""Logical test modules compiled into the grouped iOS test bundle."""

from dataclasses import dataclass
import json
from pathlib import Path
import re
from typing import Iterable, Optional
import subprocess

from Tools.repository import TEST_PROJECT_MANIFEST, TEST_SUITES
from Tools.Testing.test_targets import declarations, target_sources


GROUPED_BUNDLE = "GroupedLibraryTests"


def scanner_command():
    swift = Path(
        subprocess.check_output(["xcrun", "--find", "swift"], text=True).strip()
    )
    modules = swift.parents[1] / "lib/swift/host"
    return [
        swift,
        "-I",
        modules,
        "-L",
        modules,
        Path(__file__).with_name("GroupedTestSuites.swift"),
    ]


def only_expectations(before, after, paths):
    if not paths or not all(
        p.endswith(".swift") and (before / p).is_file() and (after / p).is_file()
        for p in paths
    ):
        return False
    files = [tree / path for path in paths for tree in (before, after)]
    return (
        subprocess.check_output(
            [*scanner_command(), "--expectations", *files], text=True
        ).strip()
        == "isolated"
    )


def grouped_bundles(root: Path) -> set[str]:
    suites = (root / TEST_SUITES).read_text()
    names = re.search(
        r"let groupedLibraryTestNames: Set<String> = \[(.*?)\]", suites, re.S
    )
    if not names:
        raise ValueError(f"{TEST_SUITES} has no groupedLibraryTestNames declaration")
    return set(re.findall(r'"(\w+)"', names[1]))


@dataclass
class GroupedTestSuites:
    bundles: set[str]
    owners: dict[str, str]

    @classmethod
    def from_repository(cls, root: Path) -> "GroupedTestSuites":
        members = grouped_bundles(root)
        targets = declarations((root / TEST_PROJECT_MANIFEST).read_text())
        paths = {}
        for name in sorted(members):
            if name not in targets:
                raise ValueError(
                    f"{TEST_PROJECT_MANIFEST} has no grouped target {name}"
                )
            paths[name] = [
                str(path)
                for glob in target_sources(targets[name])
                for path in sorted(
                    root.glob(glob + "/*.swift" if glob.endswith("/**") else glob)
                )
                if path.suffix == ".swift"
            ]
            if not paths[name]:
                raise ValueError(f"no Swift test files found for {name}")

        parsed = subprocess.run(
            scanner_command(),
            input=json.dumps(paths),
            stdout=subprocess.PIPE,
            text=True,
            check=True,
        )
        owners = {}
        for name, suites in json.loads(parsed.stdout).items():
            for suite in suites:
                if suite in owners:
                    raise ValueError(
                        f"{suite} belongs to both {owners[suite]} and {name}"
                    )
                owners[suite] = name
        return cls(members, owners)

    @classmethod
    def from_manifest_or_repository(
        cls,
        root: Path,
        manifest_path: Optional[Path] = None,
        *,
        require_manifest: bool = False,
    ) -> "GroupedTestSuites":
        if manifest_path is not None and manifest_path.is_file():
            manifest = json.loads(manifest_path.read_text())
            if not isinstance(manifest, dict):
                raise ValueError(f"invalid artifact manifest {manifest_path}")
            if "groupedSuiteOwners" in manifest:
                return cls.from_manifest(manifest)
        if require_manifest:
            raise ValueError(
                "the test artifact manifest must supply groupedSuiteOwners"
            )
        return cls.from_repository(root)

    @classmethod
    def from_manifest(cls, manifest: dict) -> "GroupedTestSuites":
        # The checkout can contain a different set of suites than the binary.
        # Only its builder can attest to grouped ownership.
        if "groupedSuiteOwners" not in manifest:
            raise ValueError(
                "the test artifact manifest must supply groupedSuiteOwners"
            )
        owners = manifest["groupedSuiteOwners"]
        if (
            not isinstance(owners, dict)
            or not owners
            or not all(
                isinstance(suite, str)
                and suite
                and "/" not in suite
                and isinstance(bundle, str)
                and re.fullmatch(r"\w+Tests", bundle)
                and bundle != GROUPED_BUNDLE
                for suite, bundle in owners.items()
            )
        ):
            raise ValueError("invalid groupedSuiteOwners in artifact manifest")
        return cls(set(owners.values()), owners)

    def filters(self, identifiers: Iterable[str]) -> list[str]:
        """Translate logical module selectors for a grouped build without widening coverage."""
        selected = []
        for identifier in identifiers:
            bundle, separator, test = identifier.partition("/")
            if bundle not in self.bundles:
                selected.append(identifier)
            elif separator:
                suite = test.partition("/")[0]
                if self.owners.get(suite.partition(".")[0]) != bundle:
                    raise ValueError(
                        f"{bundle} has no grouped test suite named {suite!r}"
                    )
                selected.append(f"{GROUPED_BUNDLE}/{test}")
            else:
                names = sorted(
                    name for name, owner in self.owners.items() if owner == bundle
                )
                if not names:
                    raise ValueError(f"{bundle} has no grouped test suites")
                selected.extend(f"{GROUPED_BUNDLE}/{name}" for name in names)
        return list(dict.fromkeys(selected))

    def logical_bundle(self, identifier: str) -> str:
        """Resolve an Xcode case or suite identifier independently of its display name."""
        outer = (
            identifier.removeprefix(GROUPED_BUNDLE + "/")
            .split("/", 1)[0]
            .split(".", 1)[0]
        )
        if outer not in self.owners:
            raise ValueError(
                f"no logical test module for {GROUPED_BUNDLE}/{identifier}"
            )
        return self.owners[outer]
