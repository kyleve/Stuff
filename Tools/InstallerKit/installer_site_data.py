"""Run the installed producer once for each batch of local catalogs."""

from contextlib import contextmanager
from dataclasses import dataclass
import json
from pathlib import Path
from subprocess import run
import tempfile
from typing import Optional

from Tools.InstallerKit.catalog_project import installed_python
from Tools.InstallerKit.installer_apps import REGISTRY
from Tools.repository import repository_root
from Tools.Web.astro_site import build_environment


SOURCE_ROOT = repository_root(__file__)


@dataclass(frozen=True)
class PreparedSite:
    """Only web is an Astro input. Installation files are joined after rendering."""

    web: Path
    install: Optional[Path]


def display_registrations(path):
    """Signing fields may change independently of what is shown on the site."""
    values = json.loads(path.read_bytes())
    if not isinstance(values, list) or not values:
        raise ValueError("Expected installer app registrations")
    registrations = []
    for app in values:
        fields = {key: app[key] for key in ("id", "name", "bundleIdentifier")}
        if "site" in app:
            site = app["site"]
            if not isinstance(site, dict):
                raise ValueError("Expected app site presentation")
            fields["site"] = {
                key: site[key]
                for key in ("subtitle", "icon", "darkIcon")
                if key in site
            }
        registrations.append(fields)
    return registrations


@contextmanager
def prepared_sites(
    catalogs,
    repository,
    feed_url,
    *,
    install=False,
    bootstrap=False,
    registry=REGISTRY,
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
        args = [
            "--catalogs",
            inputs,
            "--repository",
            repository,
            "--feed-url",
            feed_url,
            "--artwork-root",
            SOURCE_ROOT,
            "--web",
            web,
        ]
        if registry is not None:
            display = root / "registrations.json"
            display.write_bytes(json.dumps(display_registrations(registry)).encode())
            args.extend(["--registrations", display])
        if install:
            args.extend(["--install", public])
        with installed_python(bootstrap=bootstrap) as python:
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
