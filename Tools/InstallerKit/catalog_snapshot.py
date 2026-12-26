"""The private catalog input for one Pages build. Its revision belongs to the source file."""

from dataclasses import dataclass
import json
import os
from pathlib import Path
import re
import tempfile
from typing import Optional

from Tools.InstallerKit.Catalog.src.installer_catalog.catalog import read_catalog


FIRST_USE = "first-use"


def checked_revision(value):
    if (
        not isinstance(value, str)
        or not re.fullmatch(r"[0-9a-f]{40}", value)
        or value == "0" * 40
    ):
        raise ValueError("Invalid Git object revision")
    return value


@dataclass(frozen=True)
class CatalogSnapshot:
    repository: str
    catalog: dict
    revision: Optional[str]  # Only a confirmed first publication has no blob.

    @property
    def source(self) -> str:
        """An absent workflow output must never be mistaken for first use."""
        return FIRST_USE if self.revision is None else self.revision

    def write(self, output: Path):
        source = (
            {"firstUse": True} if self.revision is None else {"revision": self.revision}
        )
        record = {"repository": self.repository, "catalog": self.catalog, **source}
        # Keep the input private, and never replace another attempt's file.
        with tempfile.NamedTemporaryFile(dir=output.parent, mode="w") as temporary:
            json.dump(record, temporary)
            temporary.flush()
            os.link(temporary.name, output)

    @classmethod
    def read(cls, path: Path, repository: str):
        record = json.loads(path.read_bytes())
        if not isinstance(record, dict) or record.get("repository") != repository:
            raise ValueError("Expected a catalog snapshot for the current repository")
        catalog = read_catalog(record.get("catalog"))
        if set(record) == {"repository", "catalog", "revision"}:
            return cls(repository, catalog, checked_revision(record["revision"]))
        if (
            set(record) == {"repository", "catalog", "firstUse"}
            and record["firstUse"] is True
            and catalog == {"schemaVersion": 3, "apps": []}
        ):
            return cls(repository, catalog, None)
        raise ValueError("Expected a published revision or an empty first-use catalog")
