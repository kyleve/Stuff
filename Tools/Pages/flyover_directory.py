"""The Flyover landing page belongs to the assembled site, outside every viewer."""

import html
import re

from Tools.Flyover.flyover_schema_values import APP_ID


def directory_page(sites: dict[str, str]) -> bytes:
    links = []
    for app_id, title in sites.items():
        if not re.fullmatch(APP_ID, app_id) or not title.strip():
            raise ValueError("Invalid Flyover directory entry")
        links.append(f'<li><a href="./{app_id}/">{html.escape(title)}</a></li>')
    content = (
        "<ul>" + "".join(links) + "</ul>"
        if links
        else "<p>No published atlases yet.</p>"
    )
    return (
        '<!doctype html><html lang="en"><meta charset="utf-8">'
        '<meta name="viewport" content="width=device-width, initial-scale=1">'
        "<title>Flyover QA atlases</title><main><h1>Flyover QA atlases</h1>"
        + content
        + '<p><a href="../apps/">App downloads</a></p></main></html>'
    ).encode()
