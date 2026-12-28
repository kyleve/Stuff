"""Check or replace one report. Checking must work entirely offline."""

import base64
import json
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory

from ._sources import read_object, read_sources


def _present(value):
    return isinstance(value, str) and bool(value.strip().encode("utf-8"))


def _license(credit):
    endpoint = f"repos/{credit.slug}/license?ref={credit.ref}"
    response = json.loads(subprocess.check_output(["gh", "api", endpoint]))
    if not isinstance(response, dict) or not _present(response.get("content")):
        raise ValueError(f"missing notice for {credit.name}")
    # GitHub wraps the base64 payload across lines. Preserve the decoded
    # notice verbatim, including any CRLF line endings.
    encoded = "".join(response["content"].splitlines())
    text = base64.b64decode(encoded, validate=True).decode("utf-8")
    if not text.strip():
        raise ValueError(f"empty notice for {credit.name}")
    license_info = response.get("license")
    title = license_info.get("name") if isinstance(license_info, dict) else None
    return {"name": title if _present(title) else "See notice", "text": text}


def check_report(root, config):
    """Compare the ordered local fields and require a readable notice on every row."""
    output, credits = read_sources(root, config)
    rows = read_object(output).get("credits")
    if not isinstance(rows, list) or len(rows) != len(credits):
        raise ValueError(
            f"{output} is stale. Expected {len(credits)} credits. Run ./attribution"
        )
    for index, (credit, row) in enumerate(zip(credits, rows), 1):
        if not isinstance(row, dict) or any(
            row.get(k) != v for k, v in credit.fields.items()
        ):
            raise ValueError(
                f"{output} is stale. Expected {credit.name} {credit.version} ({credit.kind}) at row {index}. Run ./attribution"
            )
        notice = row.get("license")
        if not isinstance(notice, dict) or not all(
            _present(notice.get(k)) for k in ("name", "text")
        ):
            raise ValueError(
                f"missing license name or notice for {credit.name}. Run ./attribution"
            )
    return output, credits


def generate_report(root, config):
    """Fetch every notice at its pin before replacing the existing report."""
    output, credits = read_sources(root, config)
    entries = [{**credit.fields, "license": _license(credit)} for credit in credits]
    data = json.dumps({"credits": entries}, ensure_ascii=False, indent=2) + "\n"
    output.parent.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=output.parent) as staging:
        staged = Path(staging) / output.name
        staged.write_text(data, encoding="utf-8")
        if output.exists():
            staged.chmod(output.stat().st_mode & 0o777)
        staged.replace(output)
    return output, credits
