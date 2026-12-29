"""Run the installed producer once for each batch of local catalogs."""

from contextlib import contextmanager
from dataclasses import dataclass
import json
from pathlib import Path
from subprocess import run
import tempfile
from typing import Optional

from Tools.InstallerKit.catalog_project import installed_python
from Tools.InstallerKit.installer_apps import (
    artwork_paths,
    checkout_file,
    checkout_reader,
    product_settings,
)
from Tools.repository import repository_root
from Tools.Web.astro_site import build_environment


SOURCE_ROOT = repository_root(__file__)


@dataclass(frozen=True)
class SiteBranding:
    """Icon paths are relative to the directory supplied with these registrations."""

    registrations: list
    artwork_root: Path


@dataclass(frozen=True)
class PreparedSite:
    """Only web is an Astro input. Installation files are joined after rendering."""

    web: Path
    install: Optional[Path]


def registered_branding(root=SOURCE_ROOT):
    """Give the installed producer only public fields and trusted artwork paths."""
    display = []
    for directory, app in product_settings(checkout_reader(root)).items():
        fields = {key: app[key] for key in ("id", "name", "bundleIdentifier")}
        if "site" in app:
            site = app["site"]
            fields["site"] = {"subtitle": site["subtitle"]}
            for key, path in artwork_paths(directory, app).items():
                checkout_file(root, path)
                fields["site"][key] = str(path)
        display.append(fields)
    return SiteBranding(display, root)


@contextmanager
def prepared_sites(
    catalogs,
    repository,
    feed_url,
    *,
    branding: Optional[SiteBranding],
    install=False,
):
    """Yield a fresh directory per input in order, only after the entire batch succeeds."""
    with tempfile.TemporaryDirectory(prefix="installer-inputs-") as temporary:
        root = Path(temporary).resolve()
        inputs = root / "catalogs.json"
        inputs.write_bytes(
            json.dumps(catalogs, ensure_ascii=False, allow_nan=False).encode()
        )
        web = root / "web"
        public = root / "install"
        if branding is None:
            artwork = root / "empty"
            artwork.mkdir()
        else:
            artwork = branding.artwork_root
        args = [
            "--catalogs",
            inputs,
            "--repository",
            repository,
            "--feed-url",
            feed_url,
            "--artwork-root",
            artwork,
            "--web",
            web,
        ]
        if branding is not None:
            display = root / "registrations.json"
            display.write_bytes(json.dumps(branding.registrations).encode())
            args.extend(["--registrations", display])
        if install:
            args.extend(["--install", public])
        with installed_python() as python:
            result = run(
                [python, "-I", "-m", "installer_catalog", *args],
                cwd=root,
                env=build_environment(),
                capture_output=True,
                text=True,
            )
            if result.returncode:
                raise ValueError(
                    f"Could not prepare installer catalog: {result.stderr.strip()}"
                )
        yield [
            PreparedSite(web / str(i), public / str(i) if install else None)
            for i in range(len(catalogs))
        ]
