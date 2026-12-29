"""Run Astro with the deterministic catalogs used by the install-site snapshots."""

import argparse
from subprocess import CalledProcessError
import sys
from urllib.parse import urlsplit

from Tools.InstallerKit.installer_files import assemble
from Tools.InstallerKit.installer_installation import site_url
from Tools.InstallerKit.installer_site_data import prepared_sites
from Tools.InstallerKit.installer_update_site import (
    ASTRO_ROOT,
    render_site,
    stage_input,
)
from Tools.Web.astro_preview import serve_astro
from Tools.Web.site_files import join_files, read_tree, write_site

from Tools.InstallerKit.Examples.installer_update_fixtures import (
    example_branding,
    site_scenarios,
)
from Tools.InstallerKit.Examples.releases import FEED_URL, REPO


def prepare_fixture(workspace, mode, catalog):
    # The producer discards its output on leaving prepared_sites. The server
    # must own every path in its environment until the last child has stopped.
    with prepared_sites(
        [catalog], REPO, FEED_URL, branding=example_branding(), install=True
    ) as (prepared,):
        web = read_tree(prepared.web)
        install = read_tree(prepared.install)
        if mode == "preview":
            write_site(
                assemble(render_site(prepared.web), install, FEED_URL),
                workspace / "site",
            )
        else:
            # The development server has no post-build step.
            web = join_files(
                web, {f"public/{name}": data for name, data in install.items()}
            )
        write_site(web, workspace / "web")
        (workspace / "web/public").mkdir(exist_ok=True)
    return stage_input(workspace / "web", workspace)


def main(argv=None):
    scenarios = site_scenarios()
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("dev", "preview"))
    parser.add_argument("--fixture", choices=scenarios, default="full")
    parser.add_argument("--port", type=int, default=4321)
    args = parser.parse_args(argv)
    if not 1 <= args.port <= 65535:
        parser.error("--port must be between 1 and 65535")
    try:
        catalog = scenarios[args.fixture]

        def prepare(workspace):
            environment = prepare_fixture(workspace, args.mode, catalog)
            print(
                f"Fixture: {args.fixture}. Preview: http://localhost:{args.port}{urlsplit(site_url(FEED_URL)).path}apps/",
                flush=True,
            )
            print("Install links use synthetic fixture releases.", flush=True)
            return environment

        return serve_astro(ASTRO_ROOT, args.mode, prepare=prepare, port=args.port)
    except KeyboardInterrupt:
        return 130
    except (OSError, ValueError, KeyError, TypeError, CalledProcessError) as error:
        print(f"error: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
