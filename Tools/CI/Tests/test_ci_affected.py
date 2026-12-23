"""Check proposed module obligations independently of live CI selection."""

from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

from Tools.CI.Sources.ci_affected import AffectedModules
from Tools.CI.Sources.ci_declarations import Declarations, load_declarations
from Tools.CI.Sources.ci_inventory import Inventory
from Tools.CI.Tests.Support.isolated import export_group
from Tools.Testing.Selection.Sources.test_selection import Graph
from Tools.Tests.Support.git_repository import GitRepository
from Tools.Tests.Support.native_manifests import manifests
from Tools.repository import git_changes


def select_tools(resolver, *paths, unsafe=()):
    """The Mac has verified that these tool edits have no native consumers."""
    native = {path: {"kind": "independent"} for path in paths}
    return resolver.select(paths, native=native, unsafe=unsafe)


class AffectedModuleTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        temporary = tempfile.TemporaryDirectory(prefix="Proposed modules ü ")
        cls.addClassCleanup(temporary.cleanup)
        cls.seed = GitRepository(temporary.name)

    def setUp(self):
        self.repo = self.seed.copy_for(self)

    def case(self, group, source=""):
        path = f"Tools/{group}/Tests/test_case.py"
        self.repo.write(path, source)
        return path

    def resolver(self, history=None, *, unverified_readers=()):
        roles = {**(history or {}), "worktree": ":worktree"}
        inventory = Inventory(self.repo.root)
        additions = load_declarations(
            self.repo.root, *roles.values(), inventory=inventory
        )
        return AffectedModules(
            inventory,
            roles,
            "worktree",
            additions,
            unverified_readers=unverified_readers,
        )

    def test_private_helpers_and_examples_stay_local_but_shared_imports_propagate(self):
        shared = "Tools/Tests/Support/payload.py"
        self.repo.write(shared, "data = 42")
        self.repo.write("Tools/Tests/Support/wrapper.py", "from .payload import data")
        self.repo.write("Tools/Tests/Support/other.py", "")
        for group in ("First", "Second", "Third"):
            self.case(group, "from Tools.Tests.Support.wrapper import data")
        helper = "Tools/Fourth/Tests/Support/helper.py"
        self.repo.write(helper, "from Tools.Tests.Support import payload")
        private = self.case("Fourth", "from .Support import helper")
        self.case(
            "Other",
            "from Tools.Tests.Support import other\n"
            "from pathlib import Path\n"
            "from tempfile import TemporaryDirectory\n"
            "with TemporaryDirectory() as tmp:\n"
            f"    example = Path(tmp) / {private!r}\n"
            "    example.parent.mkdir(parents=True)\n"
            "    example.write_text('example')",
        )
        result = select_tools(self.resolver(), private, helper, shared)
        self.assertFalse(result.violations)
        self.assertEqual(result.json()["widen"], {})
        for path in (private, helper):
            self.assertEqual(result.reasons[path].keys(), {"group:Fourth"})
        self.assertEqual(
            result.reasons[shared].keys(),
            {"group:First", "group:Second", "group:Third", "group:Fourth"},
        )

    def test_cycle_reaches_downstream_products_and_stops_at_a_test_reader(self):
        for group, provider in (
            ("Ledger", "Rates"),
            ("Prices", "Ledger"),
            ("Rates", "Prices"),
            ("Invoice", "Rates"),
            ("Archive", "Preview"),
        ):
            self.case(group)
            self.repo.write(f"Tools/{group}/Sources/value.py", "")
            self.repo.write(
                f"Tools/{group}/Sources/reader.py",
                f"from Tools.{provider}.Sources import value",
            )
        self.repo.write("Tools/Preview/Sources/value.py", "")
        self.case("Preview", "from Tools.Invoice.Sources import value")
        # The file being edited is in the same product as the imported module.
        changed = "Tools/Ledger/Sources/rounding.py"
        self.repo.write(changed, "")
        second = "Tools/Invoice/Sources/value.py"
        resolver = self.resolver()
        single = select_tools(resolver, changed)
        result = select_tools(resolver, changed, second)
        self.assertEqual(
            result.reasons[changed].keys(),
            {
                "group:Ledger",
                "group:Prices",
                "group:Rates",
                "group:Invoice",
                "group:Preview",
            },
        )
        self.assertEqual(
            result.reasons[second].keys(), {"group:Invoice", "group:Preview"}
        )
        self.assertEqual(result.reasons[changed], single.reasons[changed])
        self.assertEqual(
            result.json(), select_tools(resolver, second, changed, second).json()
        )
        self.assertEqual(result.json()["widen"], {})

    def test_only_changed_modules_reach_consumers_and_both_languages_still_run(self):
        first = "Tools/Family/Registry/Sources/load.py"
        second = "Tools/Family/Signing/Sources/load.py"
        for path in (first, second):
            self.repo.write(path, "")
        self.case("Family/Registry")
        self.repo.write("Tools/Family/Signing/Tests/profile_test.rb", "")
        self.case("Icons", "from Tools.Family.Registry.Sources import load")
        self.case("Archive", "from Tools.Family.Signing.Sources import load")
        resolver = self.resolver()
        self.assertEqual(resolver.groups["Family"], {"python", "ruby"})
        result = select_tools(resolver, first, second)
        self.assertEqual(result.reasons[first].keys(), {"group:Family", "group:Icons"})
        self.assertEqual(
            result.reasons[second].keys(), {"group:Family", "group:Archive"}
        )
        self.assertFalse(result.violations or result.json()["widen"])

    def test_private_helpers_are_isolated_even_when_siblings_share_a_job(self):
        helper = "Tools/Apple/A/Tests/Support/payload.py"
        self.repo.write(helper, "")
        self.repo.write("Tools/Apple/A/Tests/Support/payload.rb", "")
        self.case("Apple/A")
        reader = self.case("Apple/B", "from Tools.Apple.A.Tests.Support import payload")
        ruby = "Tools/Apple/B/Tests/profile_test.rb"
        self.repo.write(ruby, 'require_relative "../../A/Tests/Support/payload"')
        self.repo.commit()
        self.assertEqual(
            {line.split(":")[0] for line in self.resolver().violations}, {reader, ruby}
        )
        with tempfile.TemporaryDirectory() as root:
            destination = Path(root) / "isolated"
            export_group(self.repo.root, "Apple/B", destination)
            self.assertTrue((destination / reader).exists())
            self.assertFalse((destination / helper).exists())
            family = Path(root) / "all"
            export_group(self.repo.root, "Apple", family)
            self.assertTrue((family / helper).exists())
            self.assertIn(
                "group:Apple", select_tools(self.resolver(), reader).reasons[reader]
            )

    def test_a_ruby_import_selects_every_current_language_of_its_group(self):
        provider = "Tools/Ledger/Sources/amount.rb"
        self.repo.write(provider, "")
        self.repo.write("Tools/Ledger/Tests/amount_test.rb", "")
        self.repo.write(
            "Tools/Prices/Tests/reader_test.rb",
            'require_relative "../../Ledger/Sources/amount"',
        )
        old = self.case("Ledger")
        base = self.repo.commit()
        self.repo.git("rm", old)
        self.case("Prices")
        resolver = self.resolver({"ancestor": base})
        result = select_tools(resolver, provider)
        self.assertEqual(result.json()["widen"], {})
        self.assertEqual(
            result.reasons[provider].keys(), {"group:Ledger", "group:Prices"}
        )
        self.assertEqual(resolver.groups["Ledger"], {"ruby"})
        self.assertEqual(resolver.groups["Prices"], {"ruby", "python"})

    def test_only_the_index_and_an_untracked_reader_complete_the_chain(self):
        provider = "Tools/Ledger/Sources/value.py"
        bridge = "Tools/Prices/Sources/reader.py"
        self.repo.write(provider, "")
        self.case("Ledger")
        self.case("Prices")
        base = self.repo.commit()
        self.repo.write(bridge, "from Tools.Ledger.Sources import value")
        self.repo.git("add", bridge)
        self.repo.write(bridge, "")
        reader = self.case("Invoice", "from Tools.Prices.Sources import reader")
        resolver = self.resolver({"ancestor": base, "head": base, "index": ":index"})
        result = select_tools(resolver, provider)
        self.assertEqual(result.json()["widen"], {})
        self.assertEqual(
            result.reasons[provider].keys(),
            {"group:Ledger", "group:Prices", "group:Invoice"},
        )
        chain = result.reasons[provider]["group:Invoice"]
        self.assertEqual(
            [
                (link["source"], link["roles"])
                for link in chain
                if link["rule"] == "import"
            ],
            [(bridge, ["index"]), (reader, ["worktree"])],
        )
        self.assertEqual(
            set(chain[0]["roles"]), {"ancestor", "head", "index", "worktree"}
        )

    def test_staged_rename_preserves_the_deleted_group_and_its_old_consumer(self):
        old = self.case("Old")
        provider = "Tools/Old/Sources/value.py"
        self.repo.write(provider, "")
        self.case("Reader", "from Tools.Old.Sources import value")
        base = self.repo.commit()
        self.repo.git("mv", "Tools/Old", "Tools/New")
        self.case("Reader", "")
        self.repo.git("add", "Tools/Reader")
        paths, _, error = git_changes(self.repo.root, base, None)
        self.assertFalse(error)
        after = "Tools/New/Sources/value.py"
        resolver = self.resolver({"ancestor": base, "index": ":index"})
        result = select_tools(resolver, *paths)
        self.assertEqual(result.reasons[old].keys(), {"group:Old"})
        self.assertEqual(result.reasons[provider].keys(), {"group:Old", "group:Reader"})
        self.assertEqual(result.reasons[after].keys(), {"group:New"})
        self.assertIn("Old", " ".join(result.widen["tools"]))
        self.assertFalse(result.widen.get("full"), result.widen)

    def test_a_green_isolated_optional_read_cannot_clear_the_boundary(self):
        private = self.case("Ledger", "# data")
        reader = self.case(
            "Preview",
            "from pathlib import Path\n"
            "try:\n"
            f"    print(Path({private!r}).read_text())\n"
            "except FileNotFoundError:\n"
            "    print('missing')",
        )
        self.repo.git("add", "Tools")
        with tempfile.TemporaryDirectory() as folder:
            checkout = Path(folder) / "isolated"
            export_group(self.repo.root, "Preview", checkout)
            # The reader tolerates a missing file. Observe the attempt separately
            # so the successful process status cannot count as boundary evidence.
            audit = """
import runpy, sys
reader, private = sys.argv[1:]
def observe(event, args):
    if event == "open" and args[0] == private:
        print(reader, file=sys.stderr)
sys.addaudithook(observe)
runpy.run_path(reader)
"""
            process = subprocess.run(
                [sys.executable, "-I", "-B", "-c", audit, reader, private],
                cwd=checkout,
                check=True,
                capture_output=True,
                text=True,
            )
            self.assertEqual(process.stdout, "missing\n")
        observed = set(process.stderr.splitlines())
        self.assertEqual(observed, {reader})
        resolver = self.resolver(unverified_readers=observed)
        result = select_tools(resolver, private)
        self.assertIn(reader, " ".join(result.widen["tools"]))
        self.assertFalse(result.violations)

    def test_a_prohibited_import_blocks_even_when_the_reader_would_be_omitted(self):
        target = self.case("Ledger")
        reader = self.case("Preview", "from Tools.Ledger.Tests import test_case")
        base = self.repo.commit()
        blocked = self.resolver().select(
            ["README.md"], native={"README.md": {"kind": "documentation"}}
        )
        self.assertIn(reader, " ".join(blocked.violations))
        self.assertIn(target, " ".join(blocked.violations))
        self.case("Preview", "")
        repaired = select_tools(self.resolver({"ancestor": base}), target)
        self.assertFalse(repaired.violations)
        self.assertIn(reader, " ".join(repaired.widen["tools"]))

    def test_full_coverage_retains_known_reasons_and_distinguishes_policy_from_docs(
        self,
    ):
        case = self.case("Ledger")
        self.case("Preview")
        config = "Tools/Ledger/Tests/.ciconfig"
        self.repo.write(config, '{"version":2,"alsoSuites":["group:Preview"]}')
        resolver = self.resolver()
        docs = resolver.select(
            ["README.md"], native={"README.md": {"kind": "documentation"}}
        )
        self.assertEqual(docs.reasons["README.md"], {})
        self.assertEqual(docs.json()["widen"], {})
        self.assertTrue(resolver.select([], native={}).widen["full"])
        for cause in (config, "unknown.bin"):
            with self.subTest(cause=cause):
                result = select_tools(resolver, case, cause)
                self.assertIn(cause, " ".join(result.widen["full"]))
                self.assertEqual(
                    result.reasons[case].keys(), {"group:Ledger", "group:Preview"}
                )

    def test_removing_the_declaration_and_hiding_a_load_cannot_erase_a_reader(self):
        provider = "Tools/Ledger/Sources/value.py"
        config = "Tools/Ledger/Sources/.ciconfig"
        self.repo.write(provider, "")
        self.repo.write(config, '{"version":2,"alsoSuites":["group:Preview"]}')
        self.case("Ledger")
        reader = self.case("Preview")
        base = self.repo.commit()
        self.repo.git("rm", config)
        self.case("Preview", "from importlib import import_module\nimport_module(name)")
        result = select_tools(self.resolver({"ancestor": base}), provider)
        proof = result.reasons[provider]["group:Preview"][-1]
        self.assertEqual(proof["source"], config)
        self.assertEqual(proof["roles"], ["ancestor"])
        self.assertIn(reader, " ".join(result.widen["tools"]))
        self.assertFalse(result.violations)

    def test_a_declaration_and_an_import_retain_both_explanations_for_one_suite(self):
        provider = "Tools/Ledger/Sources/value.py"
        config = "Tools/Ledger/Sources/.ciconfig"
        self.repo.write(provider, "")
        self.case("Ledger")
        reader = self.case("Preview", "from Tools.Ledger.Sources import value")
        base = self.repo.commit()
        self.repo.write(config, '{"version":2,"alsoSuites":["group:Preview"]}')
        result = select_tools(self.resolver({"ancestor": base}), provider)
        suite = "group:Preview"
        chains = [result.reasons[provider][suite], *result.also[provider][suite]]
        self.assertCountEqual(
            [(chain[-1]["source"], chain[-1]["roles"]) for chain in chains],
            [(config, ["worktree"]), (reader, ["ancestor", "worktree"])],
        )
        self.assertEqual(result.json()["widen"], {})

    def test_a_native_declaration_is_not_evidence_of_an_owner(self):
        path, config = "Mystery/input.bin", "Mystery/.ciconfig"
        self.repo.write(path, "")
        additions = Declarations(
            {config: frozenset({"CoreTests"})},
            origins={(config, "CoreTests"): frozenset({":worktree"})},
        )
        trace = {}
        Graph.read(*manifests()).select([path], additions=additions, trace=trace)
        resolver = AffectedModules(
            Inventory(self.repo.root), {"worktree": ":worktree"}, "worktree", additions
        )
        result = resolver.select([path], native=trace)
        self.assertIn("CoreTests", result.reasons[path])
        self.assertIn(path, " ".join(result.widen["full"]))
        self.assertIn(path, " ".join(result.widen["native"]))

    def test_launcher_host_fixture_and_catalog_readers_survive_full_coverage(self):
        launcher = "flyover"
        shell = "Apple/Shared/Flyover/Tools/Tests/flyover_test.sh"
        host = "Apple/Shared/CreditKit/Tools/Tests/"
        fixture = host + "Fixtures/BinaryPins.json"
        catalog = "Tools/CI/ci-validation-jobs.json"
        reader = "Tools/Reports/Sources/ci_cost_selection.py"
        self.case("Reports")
        self.case("CI")
        self.repo.write(launcher, "#!/bin/bash")
        (self.repo.root / launcher).chmod(0o755)
        self.repo.write(shell, '#!/bin/bash\n"$ROOT/flyover" export')
        self.repo.write(host + "generate_attribution_test.rb", "")
        self.repo.write(fixture, "{}")
        self.repo.write(catalog, "{}")
        self.repo.write(reader, f'path = root / "{catalog}"')
        result = select_tools(self.resolver(), launcher, fixture, catalog)
        self.assertTrue(result.widen["full"])
        self.assertIn("flyover:command", result.reasons[launcher])
        self.assertIn("attribution:generator", result.reasons[fixture])
        self.assertEqual(result.reasons[catalog]["group:Reports"][0]["source"], reader)

    def test_boundary_conversion_keeps_the_standalone_gis_environment(self):
        path = "Apple/Apps/Where/RegionKit/Tools/Boundaries/Sources/europe.py"
        self.repo.write(path, "")
        result = select_tools(self.resolver(), path)
        self.assertEqual(result.reasons[path].keys(), {"region:gis"})

    def test_missing_index_blob_keeps_positive_evidence_from_the_working_tree(self):
        case = self.case("Ledger")
        self.repo.git(
            "update-index", "--add", "--cacheinfo", f"100644,{'f' * 40},{case}"
        )
        result = select_tools(self.resolver({"index": ":index"}), case)
        self.assertIn("index", " ".join(result.widen["full"]))
        self.assertEqual(result.reasons[case].keys(), {"group:Ledger"})

    def test_working_tree_edit_after_inventory_capture_invalidates_the_comparison(self):
        case = self.case("Ledger")
        inventory = Inventory(self.repo.root)
        additions = load_declarations(self.repo.root, ":worktree", inventory=inventory)
        self.case("Ledger", "import changed_during_read")
        resolver = AffectedModules(
            inventory, {"worktree": ":worktree"}, "worktree", additions
        )
        result = select_tools(resolver, case)
        self.assertIn("Working copy changed", " ".join(result.widen["full"]))

    def test_an_unsafe_staged_mode_cannot_be_cleared_by_the_working_copy(self):
        case = self.case("Ledger")
        base = self.repo.commit()
        self.repo.git("update-index", "--chmod=+x", case)
        paths, _, error = git_changes(self.repo.root, base, None)
        self.assertFalse(error)
        self.assertEqual(paths, {case: False})
        resolver = self.resolver({"ancestor": base, "index": ":index"})
        result = select_tools(
            resolver, *paths, unsafe={p for p in paths if not paths[p]}
        )
        self.assertIn(case, " ".join(result.widen["full"]))
        self.assertEqual(result.reasons[case].keys(), {"group:Ledger"})

    def test_a_changed_manifest_still_requires_native_fallback_with_mac_evidence(self):
        changed = "Apple/Library/Sources/Thing.swift"
        self.repo.write(changed, "")
        self.repo.write("Package.swift", 'fatalError("Historical package")')
        base = self.repo.commit()
        self.repo.write("Package.swift", "// new manifest")
        current = self.resolver()
        for evidence in (None, {}):
            with self.subTest(evidence=evidence):
                result = current.select([changed], native=evidence)
                self.assertIn("Mac", " ".join(result.widen["native"]))
        resolver = self.resolver({"ancestor": base})
        native = {changed: {"chains": {"LibraryTests": ["Library", "LibraryTests"]}}}
        result = resolver.select([changed], native=native)
        self.assertIn("LibraryTests", result.reasons[changed])
        self.assertIn("Package.swift", " ".join(result.widen["native"]))
        self.assertFalse(result.widen.get("full"), result.widen)
