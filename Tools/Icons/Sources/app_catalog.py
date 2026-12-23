"""Find the selectable icon catalog in a literal Tuist app target."""

from pathlib import Path
import sys

from Tools.InstallerKit.Registry.Sources.installer_apps import load_app
from Tools.Testing.NativeGraph.Sources.native_graph import (
    declarations,
    target_resources,
)
from Tools.repository import APP_PROJECT_MANIFEST, repository_root


def icon_resources(root: Path, product: str) -> list[Path]:
    targets = declarations((root / APP_PROJECT_MANIFEST).read_text())
    if product not in targets:
        raise ValueError(f"No app target for {product} in this checkout")
    catalogs = set()
    icons = set()
    for pattern in target_resources(targets[product]):
        for resource in root.glob(pattern):
            if resource.resolve() != resource:
                raise ValueError(f"Linked icon resource: {resource}")
            if resource.name == "icon.json" and resource.parent.suffix == ".icon":
                icons.add(resource.parent)
            elif resource.suffix == ".xcassets" and resource.is_dir():
                catalogs.add(resource)
            elif resource.suffix == ".appiconset":
                catalogs.add(resource.parent)
            elif resource.is_dir() and pattern.endswith("/**"):
                catalogs.update(resource.glob("*.xcassets"))
    candidates = icons | {path for path in catalogs if any(path.glob("*.appiconset"))}
    if not candidates or any(path.resolve() != path for path in candidates):
        raise ValueError(f"Missing or linked icon resources for {product}")
    return sorted(path.relative_to(root) for path in candidates)


def catalog(root: Path, product: str) -> str:
    candidates = icon_resources(root, product)
    if len(candidates) != 1 or candidates[0].suffix != ".xcassets":
        raise ValueError(f"Expected one unlinked icon catalog for {product}")
    return candidates[0].as_posix()


def main(app_id, mode="list"):
    try:
        root = repository_root(__file__)
        product = load_app(app_id).product
        if mode == "picker":
            print(catalog(root, product))
        else:
            for path in icon_resources(root, product):
                print(path)
    except (OSError, ValueError, TypeError, KeyError) as error:
        print(f"icons: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(*sys.argv[1:]))
