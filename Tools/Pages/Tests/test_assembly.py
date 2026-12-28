"""Exercise the final Pages boundary without any product sources or build tools."""

from dataclasses import replace
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from Tools.Pages.assembly import CheckedSite, Site, assemble
from Tools.Web.site_files import read_tree, write_site


BASE = "https://example.org/Stuff/"
DIRECTORY = b'<a href="../apps/">Library</a>'
LIBRARY = Site(
    "library",
    ("catalog",),
    root_paths=("apps/", "updates.json"),
    required=("apps/index.html", "updates.json"),
)
DOCS = Site("docs", ("revision",), mount="docs/")


class AssemblyTests(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory(prefix="private build ")
        self.addCleanup(work.cleanup)
        self.work = Path(work.name)
        self.output = self.work / "site"
        self.library = CheckedSite.from_bytes(
            "library",
            ("catalog",),
            self.work / "library",
            {"apps/index.html": b"Library", "updates.json": b"{}"},
        )

    def docs(self, page=b"Documentation", **extra):
        root = self.work / f"docs-{self.output.name}"
        files = {"index.html": page, **extra}
        write_site(files, root)
        return CheckedSite.from_directory("docs", ("revision",), root, list(files))

    def publish(self, *others, base=BASE, layout=(LIBRARY, DOCS)):
        assemble(
            layout,
            [self.library, *others],
            base=base,
            directory_page=DIRECTORY,
            output=self.output,
        )

    def test_a_new_mount_can_link_to_other_products_from_each_site_base(self):
        for number, base in enumerate(
            (BASE, "https://example.org/a/project/", "https://example.org/")
        ):
            with self.subTest(base=base):
                self.output = self.work / f"result-{number}"
                page = (
                    '<a href="../apps/">Library</a>'
                    f'<a href="{base}docs/../apps/?q=1#anchor">Absolute</a>'
                    f'<a href="{base.removeprefix("https://example.org")}updates.json">Feed</a>'
                    '<a href="#intro">Section</a><a href="https://external.example">External</a>'
                    '<a href="itms-services://?action=download-manifest">Install</a>'
                ).encode()
                self.publish(self.docs(page), base=base)
                self.assertEqual(
                    read_tree(self.output),
                    {
                        **read_tree(self.library.directory),
                        "docs/index.html": page,
                        ".nojekyll": b"",
                        "flyover/index.html": DIRECTORY,
                    },
                )

    def test_navigation_must_resolve_inside_the_deployment(self):
        for number, link in enumerate(
            (
                "../appz/",
                "../apps/index.html;",
                "../apps/index.html/.",
                "/apps/",
                "../../Stuff2/apps/",
                "https://example.org/outside",
                "https://example.org:bad/Stuff/apps/",
                "https://%65xample.org/Stuff/appz/",
                "/Stuff/%2e%2e/apps/",
            )
        ):
            result = CheckedSite.from_bytes(
                "docs",
                DOCS.inputs,
                self.work / str(number),
                {"index.html": f'<a href="{link}">Link</a>'.encode()},
            )
            with (
                self.subTest(link=link),
                self.assertRaisesRegex(ValueError, "docs/index.html") as error,
            ):
                self.publish(result)
            self.assertIn(link, str(error.exception))
            self.assertFalse(self.output.exists())

    def test_the_browser_spelling_of_a_custom_domain_still_refers_to_this_site(self):
        docs = self.docs(b'<a href="https://xn--fa-hia.example/Stuff/appz/">Apps</a>')
        with self.assertRaisesRegex(ValueError, "docs/index.html.*appz"):
            self.publish(docs, base="https://faß.example/Stuff/")

    def test_membership_inputs_and_required_entries_are_independent_of_inventory(self):
        docs = self.docs()
        for results in (
            (),
            (docs, docs),
            (replace(docs, key="other"),),
            (replace(docs, inputs=("older",)),),
        ):
            with self.subTest(results=results), self.assertRaises(ValueError):
                self.publish(*results)
            self.assertFalse(self.output.exists())
        partial = CheckedSite.from_bytes(
            "docs", DOCS.inputs, self.work / "partial", {"notes.txt": b"not an index"}
        )
        with self.assertRaisesRegex(ValueError, "Missing entry point"):
            self.publish(partial)
        self.assertFalse(self.output.exists())

    def test_an_unused_claim_still_prevents_a_second_owner(self):
        docs = self.docs()
        for mount in (
            "apps/other/",
            "Apps/",
            "updates.json/",
            "flyover/index.html/",
            ".nojekyll/",
            "index.html/",
            "../elsewhere/",
        ):
            with self.subTest(mount=mount), self.assertRaises(ValueError):
                self.publish(docs, layout=(LIBRARY, replace(DOCS, mount=mount)))
            self.assertFalse(self.output.exists())

    def test_sibling_mounts_can_share_a_prefix(self):
        first = replace(DOCS, mount="flyover/where/")
        other = Site("other", ("previous",), mount="flyover/where2/")
        self.publish(
            self.docs(),
            CheckedSite.from_bytes(
                "other", other.inputs, self.work / "other", {"index.html": b"Second"}
            ),
            layout=(LIBRARY, first, other),
        )
        self.assertEqual(
            (self.output / "flyover/where2/index.html").read_bytes(), b"Second"
        )

    def test_the_catalog_cannot_add_a_route_and_a_mount_cannot_publish_hidden_files(
        self,
    ):
        docs = self.docs(**{"assets/.private": b"secret"})
        with self.assertRaisesRegex(ValueError, "Hidden"):
            self.publish(docs)
        self.library = CheckedSite.from_bytes(
            "library",
            LIBRARY.inputs,
            self.work / "more",
            {**read_tree(self.library.directory), "unknown/index.html": b"new"},
        )
        with self.assertRaisesRegex(ValueError, "does not own"):
            self.publish(layout=(LIBRARY,))
        self.assertFalse(self.output.exists())

    def test_a_directory_must_still_match_its_inventory_at_copy_time(self):
        docs = self.docs()
        page = docs.directory / "index.html"
        with self.assertRaisesRegex(ValueError, "Unexpected"):
            CheckedSite.from_directory("docs", DOCS.inputs, docs.directory, [])
        page.write_bytes(b"x" * page.stat().st_size)
        with self.assertRaisesRegex(ValueError, "Content changed"):
            self.publish(docs)
        page.unlink()
        with self.assertRaisesRegex(ValueError, "Missing output"):
            self.publish(docs)
        with self.assertRaisesRegex(ValueError, "Missing output"):
            CheckedSite.from_directory(
                "docs", DOCS.inputs, docs.directory, ["index.html"]
            )
        page.write_bytes(b"Documentation")
        (docs.directory / "extra").touch()
        with self.assertRaisesRegex(ValueError, "Unexpected"):
            self.publish(docs)
        self.assertFalse(self.output.exists())

    def test_links_and_special_files_cannot_replace_checked_output(self):
        docs = self.docs()
        path = docs.directory / "index.html"
        outside = self.work / "private"
        path.rename(outside)
        for link in (
            lambda: path.symlink_to(outside),
            lambda: path.symlink_to(self.work),
            lambda: os.link(outside, path),
            lambda: os.mkfifo(path),
        ):
            link()
            with self.assertRaises(ValueError):
                self.publish(docs)
            self.assertFalse(self.output.exists())
            path.unlink()

    def test_the_budget_includes_shared_files_and_is_inclusive(self):
        docs = self.docs()
        total = len(DIRECTORY) + sum(
            f.size for unit in (self.library, docs) for f in unit.files.values()
        )
        with (
            patch("Tools.Pages.assembly.MAX_BYTES", total - 1),
            self.assertRaisesRegex(ValueError, "budget"),
        ):
            self.publish(docs)
        self.assertFalse(self.output.exists())
        with patch("Tools.Pages.assembly.MAX_BYTES", total):
            self.publish(docs)
        self.assertTrue(self.output.is_dir())

    def test_failed_rename_and_occupied_destination_preserve_the_other_files(self):
        docs = self.docs()
        before = set(self.work.iterdir())
        with (
            patch("os.rename", side_effect=OSError("unavailable")),
            self.assertRaises(OSError),
        ):
            self.publish(docs)
        self.assertEqual(set(self.work.iterdir()), before)
        self.output.mkdir()
        with self.assertRaisesRegex(ValueError, "must not exist"):
            self.publish(docs)
        self.assertEqual(list(self.output.iterdir()), [])
