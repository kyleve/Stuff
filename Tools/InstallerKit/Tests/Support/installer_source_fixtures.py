"""Nonrecursive GitHub tree responses at a single source revision."""


def source_trees(sha, *directories):
    trees = {sha: {"truncated": False, "tree": []}}
    for directory in directories:
        revision = sha
        for part in directory.split("/"):
            entries = trees[revision]["tree"]
            child = next((item for item in entries if item["path"] == part), None)
            if child is None:
                child = {"path": part, "type": "tree", "sha": f"{len(trees):040x}"}
                entries.append(child)
                trees[child["sha"]] = {"truncated": False, "tree": []}
            revision = child["sha"]
    return trees
