import unittest

from Tools.Agents.markdown import anchors, links


class MarkdownTests(unittest.TestCase):
    def test_local_destinations_references_and_line_numbers(self):
        content = r"""[multi
line](<dir/a file.md#section> "title")
[balanced](a(b).md) ![image](assets/image.png)
[full][REF] [collapsed][] [shortcut]
[ref]: ../guide.md#next "Guide"
[collapsed]: other.md
[shortcut]: #top
[escaped](path\(1\).md) [url](https://example.org?a=1&amp;b=2) [here](  )
"""
        self.assertEqual(
            list(links(content)),
            [
                (1, "dir/a file.md#section"),
                (3, "a(b).md"),
                (3, "assets/image.png"),
                (4, "../guide.md#next"),
                (4, "other.md"),
                (4, "#top"),
                (8, "path(1).md"),
                (8, "https://example.org?a=1&b=2"),
                (8, ""),
            ],
        )

    def test_examples_and_metadata_do_not_create_guidance(self):
        content = """---
description: '[fake](missing)'
---
````md
# Hidden
```
[fake](missing)
````
~~~
# Hidden
~~~
`[fake](missing)` and ``[fake](missing)``
<!-- [fake](missing) -->
# Visible
[real](#visible)
"""
        self.assertEqual(list(links(content)), [(15, "#visible")])
        self.assertEqual(anchors(content), {"visible"})

    def test_unicode_duplicate_and_explicit_anchors(self):
        content = """# Café: `Type` & API
# Same
# Same
# Same-1
# Same
Section name
------------
## [Linked title](guide.md) ##
<a
 id="explicit-anchor"
></a>
"""
        self.assertEqual(
            anchors(content),
            {
                "café-type--api",
                "same",
                "same-1",
                "same-1-1",
                "same-2",
                "section-name",
                "linked-title",
                "explicit-anchor",
            },
        )
