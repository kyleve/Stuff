"""Explain existing selection chains using only evidence observed by the preview."""

from collections import defaultdict

from Tools.InstallerKit.Registry.Sources.installer_inputs import INSTALLER_HTML
from Tools.repository import INSTALLER_WORKSPACE, PROJECT_MANIFESTS

_INSTALLER = f"workspace:{INSTALLER_WORKSPACE}"
_INSTALLER_RULE = "Tools/InstallerKit/Registry/Sources/installer_inputs.py"


def _reader_links(chains, entry, trees, edges, links, mixed):
    for label, chain in chains.items():
        if chain[-1] in entry.get("suite_declarations", {}):
            continue
        pairs = list(zip(chain, chain[1:]))
        pairs.append((chain[-1], label))

        # A conservative chain may combine imports that never coexisted. Missing
        # evidence, on its own, cannot establish that no version had both.
        supports = []
        for path, reader in pairs:
            seen = set()
            for (source, kind), identities in edges.get((path, reader), {}).items():
                observed = {
                    role for role, tree in trees.items() if tree.identity in identities
                }
                links[path, reader, source, kind].update(observed)
                seen.update(observed)
            supports.append(seen)
        if supports and all(supports) and not set.intersection(*supports):
            mixed.update(pairs)
        if label == _INSTALLER and entry.get("generated") == INSTALLER_HTML:
            links[chain[0], INSTALLER_HTML, chain[-1], "renderer"].update(
                set.intersection(*supports)
            )


def _native_links(path, entry, graph, artwork, chains, current, native, links):
    for chain in (*entry["chains"].values(), *entry["products"].values()):
        if chain[0] in entry.get("declarations", {}):
            continue
        previous = path
        for node in chain:
            if node == INSTALLER_HTML:
                if path in artwork:
                    links[
                        path, node, ".github/installer-apps.json", "registration"
                    ].add(current)
                elif _INSTALLER not in chains:
                    links[path, node, _INSTALLER_RULE, "renderer"].add(current)
            elif node in graph.project_indices:
                manifest = PROJECT_MANIFESTS[graph.project_indices[node]]
                links[previous, node, manifest.as_posix(), "manifest"].add(native)
            elif node.startswith(("package:", "product:")):
                links[previous, node, "Package.swift", "manifest"].add(native)
            else:
                links[previous, node, node, "script"].add(native)
            previous = node


def origins(
    comparison,
    roles,
    inventory,
    additions,
    tools,
    trace,
    graph,
    artwork,
    *,
    edges,
    sites,
    native_matches,
):
    # The comparison head can itself be a merge commit. Describe only verified
    # roles, keeping all their names even when they share one root tree.
    versions = []
    trees = {
        role: inventory.versions[ref]
        for role, ref in roles.items()
        if ref in inventory.versions
    }
    for role, tree in trees.items():
        version = {"role": role}
        if not tree.identity.startswith(":"):
            version["tree"] = tree.identity
            if roles[role] != tree.identity:
                version["commit"] = roles[role]
        if role == "target" and comparison.get("base"):
            version["ref"] = comparison["base"]
        versions.append(version)

    current = "worktree" if "worktree" in roles else "head"
    native = current if native_matches and current in trees else "checkout"
    if native == "checkout":
        versions.append({"role": native})

    links = defaultdict(set)
    mixed = set()
    for path, entry in trace.items():
        for field in ("declarations", "suite_declarations"):
            for source, names in entry.get(field, {}).items():
                for name in names:
                    reader = graph.bundles.get(name, name)
                    revisions = additions.origins[source, name]
                    links[path, reader, source, "declaration"].update(
                        role for role in trees if roles[role] in revisions
                    )
        chains = (tools or {}).get("chains", {}).get(path, {})
        _reader_links(chains, entry, trees, edges, links, mixed)
        # A hypothetical or deleted path can belong to a registered site
        # without existing in any reader inventory.
        for site in entry.get("workspaces", ()):
            root = sites[site]["path"]
            label = "workspace:" + root
            if label not in chains and entry["kind"] != "documentation":
                links[path, label, root + "/package.json", "workspace"].add(current)
        _native_links(path, entry, graph, artwork, chains, current, native, links)

    result = []
    for (path, reader, source, kind), observed in sorted(links.items()):
        link = dict(
            input=path,
            reader=reader,
            source=source,
            kind=kind,
            roles=[v["role"] for v in versions if v["role"] in observed],
        )
        if (
            kind != "convention"
            and (path, reader) in mixed
            and not tools["uncertainty"]
            and len(trees) == len(roles)
        ):
            link["mixed"] = True
        result.append(link)
    return {"versions": versions, "links": result}


def origin_lines(info):
    """Ordinary readers need no annotation. Keep historical evidence visible."""
    if not info:
        return []
    labels = {
        "ancestor": "common ancestor",
        "head": "comparison head",
        "target": "target branch",
        "merge": "proposed merge",
        "index": "staged copy",
        "worktree": "working copy",
    }
    versions = {version["role"]: version for version in info["versions"]}
    target = versions.get("target", {})
    if target.get("ref") and target["ref"] != target.get("commit"):
        labels["target"] = target["ref"]
    current = "worktree" if "worktree" in versions else "head"
    notes = set()
    mixed = False
    for link in info["links"]:
        if link["kind"] in {"convention", "manifest", "registration", "renderer"}:
            continue
        roles = link["roles"]
        if link.get("mixed"):
            mixed = True
        elif current in roles or "checkout" in roles:
            continue
        where = ", ".join(labels[r] for r in roles) or "inferred across versions"
        source, path = link["source"], link["input"]
        if not roles:
            note = f"{link['reader']} may read {path}"
        elif link["kind"] == "declaration":
            note = f"{source} adds {link['reader']}"
        elif link["kind"] == "import":
            note = f"{source} imports {path}"
        elif link["kind"] == "workspace" and link["reader"].startswith("workspace:"):
            note = f"{path} belongs to the workspace in {source}"
        elif link["kind"] == "script" and source == path:
            note = f"{source} may invoke {link['reader']}"
        else:
            note = f"{source} may read {path}"
        notes.add(f"  {note} ({where})")
    lines = sorted(notes)
    if mixed:
        lines.append(
            "  No single version could be verified for all these links. Keeping the check as a precaution."
        )
    return lines
