"""Cross-group dependencies must fail even when CI would omit the reader."""

import ast
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

from Tools.CI.Sources import ci_changes, ci_inventory, tool_consumers
from Tools.CI.Sources.ci_declarations import ownership_input
from Tools.CI.Sources.ci_inventory import Inventory
from Tools.CI.Sources.ci_test_boundaries import (
    declared_inputs,
    python_imports,
    ruby_imports,
)
from Tools.CI.Tests.Support.ci_repository import ci_repository


class TestBoundaries(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="Import checks ü ")
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        subprocess.run(["git", "init", "-q"], cwd=self.root, check=True)

    def write(self, path, source):
        file = self.root / path
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(source)

    def imports(self, check=python_imports):
        inventory = Inventory(self.root)
        return check(inventory, inventory.tree(":worktree"))

    def test_shared_package_reexports_retain_actual_files_and_ignore_examples(self):
        reader = "Tools/Fourth/Tests/test_case.py"
        package = "Tools/Tests/Support/example/__init__.py"
        helper = "Tools/Tests/Support/example/helper.py"
        self.write(reader, "from Tools.Tests.Support.example import value as item")
        self.write(package, "from .helper import *")
        self.write(helper, 'raise RuntimeError("must never execute")')
        self.write("Tools/First/Tests/test_other.py", "")
        self.write(
            "Tools/Fourth/Tests/example.py",
            'example = "from Tools.First.Tests import test_other"\n'
            "from . import test_case",
        )
        result = self.imports()
        self.assertEqual(result.errors, ())
        self.assertEqual(result.gaps, ())
        self.assertEqual(
            result.edges,
            {
                (reader, package),
                (package, helper),
                ("Tools/Fourth/Tests/example.py", reader),
            },
        )

    def test_private_helpers_and_cases_reject_all_other_readers(self):
        helper = "Tools/First/Tests/Support/fake.py"
        case = "Tools/First/Tests/test_first.py"
        self.write(helper, "")
        self.write(case, "from .Support import fake")
        readers = {
            "Tools/Second/Tests/test_case.py": "from ...First.Tests.Support import fake",
            "Tools/Tests/Support/common.py": "import Tools.First.Tests.Support.fake as f",
            "Tools/Tests/test_case.py": "from Tools.First.Tests import test_first",
            ".circleci/Tests/test_case.py": "import Tools.First.Tests.test_first",
            "Apple/Apps/Example/Tools/Tests/Commands/helper.py": "from Tools.First.Tests.test_first import *",
            "Tools/First/Sources/main.py": "from ..Tests import test_first",
        }
        for reader, source in readers.items():
            self.write(reader, source)
        self.write(
            "Tools/Second/.ciconfig", '{"version":2,"alsoSuites":["group:First"]}'
        )
        result = self.imports()
        self.assertEqual(len(result.errors), len(readers))
        for reader in readers:
            with self.subTest(reader=reader):
                message = next(
                    error for error in result.errors if error.startswith(reader)
                )
                self.assertIn(helper if "fake" in readers[reader] else case, message)
                self.assertIn("Tools/Tests/Support", message)

    def test_production_cannot_import_shared_support_or_private_packages(self):
        self.write("Tools/Tests/Support/fake.py", "")
        self.write("Tools/First/Tests/test_first.py", "")
        self.write("Tools/First/Sources/other.py", "from Tools.First import Tests")
        self.write("Tools/Second/Tests/check.py", "from Tools.First.Tests import *")
        self.write(
            "command", "#!/usr/bin/env python3\nfrom Tools.Tests.Support import fake"
        )
        (self.root / "command").chmod(0o755)
        errors = self.imports().errors
        self.assertEqual(len(errors), 3)
        self.assertIn("Tools/First/Tests/ is private", errors[0])
        self.assertIn("Tools/First/Tests/ is private", errors[1])
        self.assertIn("command: production code cannot use test support", errors[2])
        self.assertIn("Tools/Tests/Support/fake.py", errors[2])

    def test_declared_copies_obey_private_ownership_without_adding_imports(self):
        target = "Tools/First/Tests/Fixtures/example.txt"
        self.write(target, "private")
        for module in (
            "Tools/First/Tests",
            "Tools/Second/Tests",
            "Tools/Tests/Support",
        ):
            self.write(f"{module}/checkout.py", "")
            self.write(f"{module}/checkout.inputs.txt", target + "\n")
        self.assertEqual(self.imports().edges, set())
        _, errors = declared_inputs(Inventory(self.root).tree(":worktree"))
        self.assertEqual(len(errors), 2)
        self.assertIn("Tools/Second/Tests/checkout.py", errors[0])
        self.assertIn("Tools/Tests/Support/checkout.py", errors[1])
        for error in errors:
            self.assertIn(target, error)

    def test_unresolved_loads_are_gaps_not_proven_imports(self):
        self.write(
            "Tools/Dynamic/Tests/reader.py",
            "from importlib import import_module as read\nread(name)",
        )
        self.write("Tools/Dynamic/Tests/broken.py", "from . import (")
        self.write("Tools/Dynamic/Tests/unknown.py", "from . import missing")
        result = self.imports()
        self.assertEqual(result.errors, ())
        self.assertEqual(result.edges, set())
        self.assertEqual(
            result.gaps,
            (
                "Tools/Dynamic/Tests/broken.py: cannot parse Python imports",
                "Tools/Dynamic/Tests/reader.py: dynamic Python import",
                "Tools/Dynamic/Tests/unknown.py: unresolved Python import Tools/Dynamic/Tests/missing",
            ),
        )

    def test_live_selector_and_boundaries_share_one_parse_and_resolve_per_tree(self):
        reader = "Tools/Second/Tests/test_case.py"
        self.write(reader, "from Tools.First import child")
        self.write("Tools/First.py", "child = 1")
        subprocess.run(["git", "add", "."], cwd=self.root, check=True)
        (self.root / "Tools/First.py").unlink()
        self.write("Tools/First/child.py", "")
        inventory = Inventory(self.root)
        with (
            patch.object(ast, "parse", wraps=ast.parse) as parse,
            patch.object(
                ci_inventory, "read_sources", wraps=ci_inventory.read_sources
            ) as scan,
        ):
            tool_consumers.tool_comparison(
                self.root, [reader], ":index", ":worktree", inventory=inventory
            )
            staged = python_imports(inventory, inventory.tree(":index"))
            local = python_imports(inventory, inventory.tree(":worktree"))
        self.assertEqual(scan.call_count, 2)
        self.assertEqual(parse.call_count, 3)
        self.assertEqual(staged.edges, {(reader, "Tools/First.py")})
        self.assertEqual(local.edges, {(reader, "Tools/First/child.py")})

    def test_pinned_ruby_require_prefers_the_file_even_with_a_sibling_directory(self):
        reader = "Tools/Other/Tests/bad_test.rb"
        target = "Tools/First/Tests/Support/fake.rb"
        self.write(target, "")
        self.write(target[:-3] + "/other.rb", "")
        self.write(reader, 'self.require_relative "../../First/Tests/Support/fake"')
        subprocess.run(["git", "add", "."], cwd=self.root, check=True)
        tree = subprocess.check_output(
            ["git", "write-tree"], cwd=self.root, text=True
        ).strip()
        inventory = Inventory(self.root)
        actual = ruby_imports(inventory, inventory.tree(tree))
        self.assertIn((reader, target), actual.edges)
        self.assertIn("private to First", " ".join(actual.errors))

    def test_ruby_checks_literal_loads_and_reports_dynamic_calls_without_loading(self):
        private = "Tools/First/Tests/Support/fake.rb"
        self.write(private, 'raise "must never execute"')
        self.write(
            "Tools/First/Tests/good_test.rb",
            'require_relative "Support/fake"\nrequire "json"',
        )
        self.write(
            "Tools/Second/Tests/bad_test.rb",
            'Kernel.require_relative("../../First/Tests/Support/fake")',
        )
        self.write("Tools/Tests/Support/shared.rb", f'load "./{private}"')
        self.write(
            "fastlane/Fastfile", 'require_relative "../Tools/Tests/Support/shared"'
        )
        self.write(
            "command", '#!/usr/bin/env ruby\nrequire "Tools/Tests/Support/shared"'
        )
        (self.root / "command").chmod(0o755)
        self.write("dynamic.rb", "require feature")
        result = self.imports(ruby_imports)
        self.assertIn(("Tools/First/Tests/good_test.rb", private), result.edges)
        self.assertEqual(len(result.errors), 4)
        self.assertIn(private, result.errors[0])
        self.assertIn(private, result.errors[1])
        self.assertIn("production code", result.errors[2])
        self.assertIn("fastlane/Fastfile: production code", result.errors[3])
        self.assertEqual(result.gaps, ("dynamic.rb: dynamic Ruby require",))

    def test_only_group_discovery_can_load_the_inventory_dynamically(self):
        for prefix in ("Tools/Testing/Sources", "Tools/Testing/ToolRunner/Sources"):
            self.write(f"{prefix}/tool_tests.py", "importlib.import_module(name)")
            self.write(f"{prefix}/tool_tests.rb", "file = ARGV.first\nrequire file")
        other = "Tools/Other/ToolRunner/Sources/tool_tests"
        self.write(other + ".py", "importlib.import_module(name)")
        self.write(other + ".rb", "file = ARGV.first\nrequire file")
        self.assertEqual(self.imports().gaps, (other + ".py: dynamic Python import",))
        self.assertEqual(
            self.imports(ruby_imports).gaps, (other + ".rb: dynamic Ruby require",)
        )

    def test_an_incomplete_ruby_scan_cannot_clear_private_loads(self):
        self.write("program.rb", 'require_relative "Tools/Tests/Support/helper"')
        inventory = Inventory(self.root)
        tree = inventory.tree(":worktree")
        with patch.object(subprocess, "run") as process:
            process.return_value.stdout = "{}"
            with self.assertRaisesRegex(ValueError, "Incomplete Ruby"):
                ruby_imports(inventory, tree)

    def test_verification_rejects_an_omitted_reader_on_the_pinned_checkout(self):
        repo = ci_repository(self.root)
        self.assertTrue(ownership_input("Tools/CI/Sources/ci_test_boundaries.py"))
        self.assertTrue(ownership_input("Tools/CI/Sources/ci_test_boundaries.rb"))
        case = "Tools/First/Tests/test_first.py"
        reader = "Tools/Second/Tests/test_case.py"
        repo.write(case, "raise RuntimeError()")
        repo.write(reader, "from Tools.First.Tests import test_first")
        repo.write(
            "Tools/Second/Tests/second_test.rb",
            'require_relative "../../First/Tests/first_test"',
        )
        repo.write("Tools/First/Tests/first_test.rb", 'raise "must never execute"')
        base = repo.commit()
        repo.write("README.md", "Revised documentation")
        head = repo.commit()
        decision = ci_changes.classify_diff(
            repo.root, base, head, pull_request=True, checkout=head
        )
        self.assertFalse(decision.run_tools)
        # Removing the import from disk cannot clear the verified commit.
        repo.write(reader, "")
        outputs = decision.outputs() | {"tree": repo.git("rev-parse", "HEAD^{tree}")}
        result = subprocess.run(
            [sys.executable, "-m", "Tools.CI.Sources.ci_changes", "--verify"],
            cwd=repo.root,
            env={
                "PATH": os.environ["PATH"],
                "CI_DECISION": json.dumps(outputs),
                "CI_MODEL_RESULT": "skipped",
                "GITHUB_EVENT_NAME": "pull_request",
            },
            capture_output=True,
            text=True,
        )
        self.assertEqual(result.returncode, 1)
        self.assertEqual(result.stdout, "")
        self.assertIn(reader, result.stderr)
        self.assertIn(case, result.stderr)
        self.assertIn("Tools/First/Tests/first_test.rb", result.stderr)
        self.assertIn("Tools/Tests/Support", result.stderr)
