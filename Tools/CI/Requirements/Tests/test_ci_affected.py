"""Check proposed module obligations independently of live CI selection."""

from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

from Tools.CI.Requirements.Sources import ci_affected
from Tools.CI.Requirements.Sources.ci_affected import AffectedModules
from Tools.CI.Sources.ci_inventory import Inventory
from Tools.Tests.Support.isolated import export_group
from Tools.Tests.Support.git_repository import GitRepository
from Tools.Tests.Support.model_fixture import write_model
from Tools.Tests.Support.native_manifests import APP, manifests
from Tools.repository import git_changes


def select_tools(resolver, *paths, unsafe=()):
    return resolver.select(paths, unsafe=unsafe)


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

    def resolver(self, history=None):
        roles = {**(history or {}), "worktree": ":worktree"}
        return AffectedModules(Inventory(self.repo.root), roles, "worktree")

    def projects(self):
        package, project = manifests()
        self.repo.write("Apps/Project.swift", APP)
        self.repo.write("Tests/Project.swift", project)
        return package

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
        (error,) = result.violations
        for name in ("Ledger", "Rates", "Prices"):
            self.assertIn("tool:" + name, error)
            self.assertIn(f"Tools/{name}/Sources/reader.py", error)
        # Damage confined to old history must retain its readers, not block repair.
        base = self.repo.commit()
        self.repo.write("Tools/Ledger/Sources/reader.py", "")
        repaired = select_tools(self.resolver({"ancestor": base}), changed)
        self.assertFalse(repaired.violations)
        self.assertIn("cycle", " ".join(repaired.widen["full"]))
        self.assertIn("group:Invoice", repaired.reasons[changed])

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

    def test_a_chain_split_across_versions_never_reaches_invoice(self):
        provider = "Tools/Ledger/Sources/value.py"
        bridge = "Tools/Prices/Sources/reader.py"
        self.repo.write(provider, "")
        self.case("Ledger")
        self.case("Prices")
        base = self.repo.commit()
        self.repo.write(bridge, "from Tools.Ledger.Sources import value")
        self.repo.git("add", bridge)
        self.repo.write(bridge, "")
        self.repo.write(provider, "value = 12")
        reader = self.case("Invoice", "from Tools.Prices.Sources import reader")
        resolver = self.resolver({"ancestor": base, "head": base, "index": ":index"})
        result = select_tools(resolver, provider)
        self.assertEqual(result.json()["widen"], {})
        self.assertEqual(
            result.reasons[provider].keys(), {"group:Ledger", "group:Prices"}
        )
        self.assertEqual(
            result.reasons[provider]["group:Prices"][0]["roles"], ["index"]
        )
        self.assertIn("index", result.notes[0])
        changes, _, failure = git_changes(self.repo.root, base, None)
        self.assertFalse(failure)
        diff = resolver.select(changes)
        self.assertIn("group:Invoice", diff.reasons[reader])
        self.assertNotIn("group:Invoice", diff.reasons[provider])

        # Here the two imports really do coexist, but only in a prospective merge.
        self.repo.git("rm", "-f", bridge)
        head = self.repo.commit()
        self.repo.git("switch", "--detach", base)
        self.repo.write(bridge, "from Tools.Ledger.Sources import value")
        target = self.repo.commit()
        merge = self.repo.git("merge-tree", "--write-tree", head, target)
        roles = {"ancestor": base, "head": head, "target": target, "merge": merge}
        result = AffectedModules(Inventory(self.repo.root), roles, "head").select(
            [provider]
        )
        proof = result.reasons[provider]["group:Invoice"]
        self.assertEqual(
            [edge["source"] for edge in proof if edge["rule"] == "import"],
            [bridge, reader],
        )
        self.assertTrue(all(edge["roles"] == ["merge"] for edge in proof))

    def test_parallel_inputs_keep_their_own_paths_and_roles(self):
        provider = "Tools/Ledger/Sources/value.py"
        reader = "Tools/Prices/Sources/convert.py"
        inputs = "Tools/Prices/Sources/load.inputs.txt"
        self.repo.write(provider, "")
        self.repo.write(reader, "from Tools.Ledger.Sources import value")
        self.repo.write("Tools/Prices/Sources/load.py", "")
        self.case("Ledger")
        self.case("Prices")
        base = self.repo.commit()
        self.repo.write(inputs, provider)
        result = self.resolver({"ancestor": base}).select([provider])
        self.assertFalse(result.violations or result.json()["widen"])
        proof = result.reasons[provider]["group:Prices"]
        self.assertEqual(proof[1]["source"], reader)
        self.assertEqual(proof[1]["roles"], ["ancestor", "worktree"])
        (other,) = result.json()["joins"][provider]
        self.assertEqual(
            other[-1],
            dict(reader="tool:Prices", source=inputs, rule="input", roles=["worktree"]),
        )

    def test_reversing_an_import_across_history_does_not_create_a_cycle(self):
        ledger, prices = "Tools/Ledger/Sources/x.py", "Tools/Prices/Sources/y.py"
        self.case("Ledger")
        self.case("Prices")
        self.repo.write(ledger, "")
        self.repo.write(prices, "from Tools.Ledger.Sources import x")
        base = self.repo.commit()
        self.repo.write(ledger, "from Tools.Prices.Sources import y")
        self.repo.write(prices, "")
        result = self.resolver({"ancestor": base}).select([ledger, prices])
        self.assertFalse(result.violations or result.json()["widen"])
        self.assertEqual(
            result.reasons[ledger]["group:Prices"][0]["roles"], ["ancestor"]
        )
        self.assertEqual(
            result.reasons[prices]["group:Ledger"][0]["roles"], ["worktree"]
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
        self.case("Ledger")
        private = "Tools/Ledger/Resources/rate.md"
        self.repo.write(private, "42")
        reader = self.case(
            "Preview",
            "from pathlib import Path\n"
            "try:\n"
            "    print(Path('Tools', 'Led' + 'ger', 'Resources', ''.join(['ra', 'te.md'])).read_text())\n"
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

            def run(folder, expected):
                process = subprocess.run(
                    [sys.executable, "-I", "-B", "-c", audit, reader, private],
                    cwd=folder,
                    check=True,
                    capture_output=True,
                    text=True,
                )
                self.assertEqual(process.stdout.strip(), expected)
                self.assertEqual(set(process.stderr.splitlines()), {reader})

            run(self.repo.root, "42")
            run(checkout, "42")
            (checkout / private).unlink()
            run(checkout, "missing")
        result = self.resolver().select([private])
        self.assertIn(private, " ".join(result.widen["tools"]))
        self.assertFalse(result.violations)

    def test_source_extensions_do_not_make_fixture_data_private_code(self):
        self.case("Ledger")
        self.case("Preview")
        for relative in (
            "Resources/rate.py",
            "Tests/Fixtures/rate.rb",
            "Sources/rate.json",
        ):
            path = f"Tools/Ledger/{relative}"
            self.repo.write(path, "42")
            result = self.resolver().select([path])
            self.assertIn("group:Ledger", result.suites(path))
            self.assertIn(path, " ".join(result.widen["tools"]))

    def test_a_prohibited_import_blocks_even_when_the_reader_would_be_omitted(self):
        target = self.case("Ledger")
        reader = self.case("Preview", "from Tools.Ledger.Tests import test_case")
        base = self.repo.commit()
        blocked = self.resolver().select(["README.md"])
        self.assertIn(reader, " ".join(blocked.violations))
        self.assertIn(target, " ".join(blocked.violations))
        self.case("Preview", "")
        repaired = select_tools(self.resolver({"ancestor": base}), target)
        self.assertFalse(repaired.violations)
        self.assertIn(reader, " ".join(repaired.widen["full"]))

    def test_full_coverage_retains_known_reasons_and_distinguishes_policy_from_docs(
        self,
    ):
        case = self.case("Ledger")
        self.case("Preview")
        config = "Tools/Ledger/Tests/.ciconfig"
        self.repo.write(config, '{"version":2,"alsoSuites":["group:Preview"]}')
        resolver = self.resolver()
        docs = resolver.select(["README.md"])
        self.assertEqual(docs.reasons["README.md"], {})
        self.assertEqual(docs.json()["widen"], {})
        self.assertTrue(resolver.select([]).widen["full"])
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
        self.projects()
        self.repo.write(config, '{"version":1,"alsoTests":["CoreTests"]}')
        result = self.resolver().select([path])
        self.assertIn("CoreTests", result.reasons[path])
        self.assertIn(path, " ".join(result.widen["full"]))
        self.assertIn("Unknown owner", " ".join(result.widen["full"]))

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
        inputs = reader.removesuffix(".py") + ".inputs.txt"
        self.repo.write(inputs, catalog)
        self.repo.write(shell + ".inputs.txt", launcher)
        result = select_tools(self.resolver(), launcher, fixture, catalog)
        self.assertTrue(result.widen["full"])
        self.assertIn("flyover:command", result.reasons[launcher])
        self.assertIn("attribution:generator", result.reasons[fixture])
        self.assertEqual(result.reasons[catalog]["group:Reports"][0]["source"], inputs)
        base = self.repo.commit()
        self.repo.git("rm", shell, shell + ".inputs.txt")
        deleted = self.resolver({"ancestor": base}).select([launcher])
        self.assertIn("flyover:command", deleted.suites(launcher))
        self.assertIn(
            "Missing host reader: flyover:command", " ".join(deleted.widen["full"])
        )

    def test_boundary_conversion_keeps_the_standalone_gis_environment(self):
        path = "Apple/Apps/Where/RegionKit/Tools/Boundaries/Sources/europe.py"
        self.repo.write(path, "")
        result = select_tools(self.resolver(), path)
        self.assertEqual(result.reasons[path].keys(), {"region:gis"})

    def test_removing_a_model_input_keeps_all_remaining_concerns(self):
        directory = write_model(self.repo.root, "Lifecycle")
        write_model(self.repo.root, "Counter")
        extra = directory / "Optional.tla"
        extra.write_text("---- MODULE Optional ----\n====")
        name = extra.relative_to(self.repo.root).as_posix()
        base = self.repo.commit()
        self.repo.git("rm", name)
        result = self.resolver({"ancestor": base, "index": ":index"}).select([name])
        self.assertIn("tla:Lifecycle", result.reasons[name])
        self.assertIn("tla:Counter", result.policy[name])
        (proof,) = result.policy[name]["tla:Counter"]
        self.assertIn("Removed model input", proof["rule"])
        self.assertEqual(proof["roles"], ["ancestor"])

    def test_damaged_neighbors_do_not_erase_imports_or_declarations(self):
        path = "Tools/Ledger/Sources/data.py"
        config = "Tools/Ledger/Sources/.ciconfig"
        broken = "Tools/Other/.ciconfig"
        binary = "Tools/Other/Sources/broken.py"
        self.repo.write(path, "")
        self.case("Ledger")
        self.case("Reader")
        self.case("Import", "from Tools.Ledger.Sources import data")
        self.repo.write(config, '{"version":2,"alsoSuites":["group:Reader"]}')
        self.repo.write(broken, "invalid")
        directory = "Tools/Invalid/.ciconfig/bad.txt"
        self.repo.write(directory, "")
        self.repo.write(binary, "")
        (self.repo.root / binary).write_bytes(b"\xff")
        base = self.repo.commit()
        self.repo.git("rm", broken, binary, config, directory)
        self.case("Import")
        for role in ("ancestor", "head"):
            result = self.resolver({role: base}).select([path])
            self.assertEqual(bool(result.violations), role == "head")
            self.assertIn(binary, " ".join(result.widen["full"]))
            self.assertIn(
                "directory",
                " ".join(result.violations if role == "head" else result.widen["full"]),
            )
            for suite in ("group:Import", "group:Reader"):
                self.assertEqual(result.reasons[path][suite][-1]["roles"], [role])

    def test_missing_index_blob_keeps_other_staged_readers(self):
        path = "Tools/Ledger/Sources/data.py"
        self.repo.write(path, "")
        self.case("Ledger")
        self.case("Reader", "from Tools.Ledger.Sources import data")
        self.repo.git("add", "Tools")
        self.case("Reader")
        self.repo.git(
            "update-index",
            "--add",
            "--cacheinfo",
            f"100644,{'f' * 40},Tools/Another/Tests/test_unavailable.py",
        )
        result = self.resolver({"index": ":index"}).select([path])
        self.assertIn("index", " ".join(result.widen["full"]))
        self.assertEqual(result.reasons[path]["group:Reader"][-1]["roles"], ["index"])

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
        inventory.tree(":worktree")
        self.case("Ledger", "import changed_during_read")
        resolver = AffectedModules(inventory, {"worktree": ":worktree"}, "worktree")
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

    def test_only_verified_execution_package_runs_even_during_manifest_drift(self):
        package = self.projects()
        changed = "Shared/Core/Sources/Thing.swift"
        self.repo.write(changed, "")
        self.repo.write("Package.swift", 'fatalError("Historical package")')
        base = self.repo.commit()
        self.repo.write("Package.swift", "// current manifest")
        with (
            patch.object(ci_affected.sys, "platform", "darwin"),
            patch.object(ci_affected, "read_package", return_value=package) as dump,
        ):
            result = self.resolver({"ancestor": base}).select([changed])
        dump.assert_called_once()
        self.assertIn("CoreTests", result.reasons[changed])
        self.assertIn("Package.swift", " ".join(result.widen["native"]))
        self.assertEqual(result.reasons[changed]["CoreTests"][0]["roles"], ["worktree"])

    def test_working_copy_mode_is_checked_even_if_git_ignores_it(self):
        case = self.case("Ledger")
        base = self.repo.commit()
        self.repo.git("config", "core.filemode", "false")
        (self.repo.root / case).chmod(0o755)
        result = self.resolver({"head": base, "index": ":index"}).select([case])
        self.assertIn("worktree", " ".join(result.widen["full"]))
        self.assertIn("group:Ledger", result.reasons[case])

    def test_deleted_input_gets_inherited_declarations_and_repaired_ancestors_widen(
        self,
    ):
        path = self.case("Ledger")
        self.case("Reader")
        config = "Tools/.ciconfig"
        self.repo.write(config, "bad")
        base = self.repo.commit()
        self.repo.git("rm", path)
        self.repo.write(config, '{"version":2,"alsoSuites":["group:Reader"]}')
        history = {"ancestor": base, "target": base}
        result = self.resolver(history).select([path])
        self.assertFalse(result.violations)
        self.assertIn(config, " ".join(result.widen["full"]))
        self.assertEqual(result.reasons[path]["group:Reader"][0]["roles"], ["worktree"])
        self.assertIn("group:Ledger", result.reasons[path])
        for role in ("head", "index", "merge"):
            with self.subTest(role=role):
                version = ":index" if role == "index" else base
                self.assertTrue(self.resolver({**history, role: version}).violations)
        self.repo.write(config, "bad")
        self.assertTrue(self.resolver().violations)

    def test_invalid_and_private_command_inputs_are_diagnostics(self):
        foreign = self.case("Foreign")
        self.case("Caller")
        reader = "Tools/Caller/Sources/read.py"
        self.repo.write(reader, "")
        config = reader.removesuffix(".py") + ".inputs.txt"
        unsafe = "Tools/missing.json"
        self.repo.write(config, f"{foreign}\n{unsafe}")
        for symlink in (False, True):
            if symlink:
                (self.repo.root / unsafe).symlink_to("README.md")
            errors = " ".join(self.resolver().violations)
            self.assertIn("private", errors)
            self.assertIn(unsafe, errors)

    def test_missing_parser_keeps_command_inputs_and_production_privacy(self):
        script = "Tools/Caller/Sources/run.py"
        config = "Tools/Caller/Sources/run.inputs.txt"
        shared = "Tools/Tests/Support/common.py"
        self.case("Caller")
        self.repo.write("install", "")
        self.repo.write(shared, "")
        self.repo.write(script, "")
        self.repo.write(config, f"install\n{shared}\nmissing.json")
        with patch.object(ci_affected, "ruby_imports", side_effect=OSError("no ruby")):
            result = self.resolver().select(["install"])
        self.assertIn("no ruby", " ".join(result.widen["full"]))
        self.assertIn(
            "production code cannot use test support", " ".join(result.violations)
        )
        self.assertIn("missing.json", " ".join(result.violations))
        self.assertEqual(result.reasons["install"]["group:Caller"][0]["source"], config)

    def test_one_owner_list_connects_a_new_cross_language_generator(self):
        script = "Tools/Export/Sources/emit.py"
        data = "Tools/Catalog/Resources/catalog.json"
        ruby = "Tools/Viewer/Tests/display_test.rb"
        inputs = script.removesuffix(".py") + ".inputs.txt"
        test_inputs = ruby.removesuffix(".rb") + ".inputs.txt"
        self.case("Catalog")
        self.case("Export")
        self.repo.write(data, "42")
        self.repo.write(
            script,
            """from pathlib import Path
name = Path(__file__).with_suffix('.inputs.txt').read_text().strip()
print(Path(name).read_text())
""",
        )
        self.repo.write(inputs, data)
        self.repo.write(
            ruby,
            """file = File.read(__FILE__.sub(/\\.rb$/, '.inputs.txt')).strip
abort unless IO.popen(['python3', file], &:read).strip == '42'
""",
        )
        self.repo.write(test_inputs, script)
        subprocess.run(["ruby", ruby], cwd=self.repo.root, check=True)
        result = self.resolver().select([data, script])
        self.assertEqual(result.suites(script), {"group:Export", "group:Viewer"})
        self.assertEqual(
            result.suites(data), {"group:Catalog", "group:Export", "group:Viewer"}
        )
        self.assertEqual(
            [e["source"] for e in result.reasons[data]["group:Viewer"]],
            [data, inputs, test_inputs],
        )
        self.assertFalse(result.violations)
        (self.repo.root / inputs).unlink()
        dropped = self.resolver().select([data], unsafe={data})
        self.assertTrue(dropped.widen["full"])
        self.assertNotIn("group:Viewer", dropped.suites(data))

    def test_consumers_of_a_generated_example_also_require_its_imports(self):
        module = "Tools/Export/Sources/prepare.py"
        script = "Tools/Export/Fixtures/__main__.py"
        config = "Tools/Export/Fixtures/.ciconfig"
        self.repo.write(module, "def prepare(): return 42")
        self.repo.write(
            script, "from Tools.Export.Sources.prepare import prepare\nprint(prepare())"
        )
        self.case("Export")
        self.repo.write("package.json", '{"workspaces":["Web/One"]}')
        self.repo.write(
            "Web/One/package.json",
            '{"name":"one","scripts":{"check":"true","test:unit":"true"}}',
        )
        self.repo.write(config, '{"version":2,"alsoSuites":["site:one"]}')
        result = self.resolver().select([module, script])
        self.assertFalse(result.violations or result.json()["widen"])
        for path in (module, script):
            self.assertEqual(result.suites(path), {"group:Export", "site:one"})
        self.assertEqual(
            [edge["source"] for edge in result.reasons[module]["site:one"]],
            [module, script, config],
        )
