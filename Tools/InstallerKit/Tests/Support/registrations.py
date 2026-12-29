"""Make small controller checkouts with real or synthetic app records."""

import json
from pathlib import Path
import shutil

from Tools.repository import repository_root


ROOT = repository_root(__file__)
ENROLLMENT = Path(".installerkit/apps.json")


def settings(product):
    return Path("Apple/Apps") / product / ".installerkit"


def write_json(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value))


def copy_settings(root, *products):
    """Signing needs the two settings files, even without artwork or source."""
    write_json(root / ENROLLMENT, products)
    for product in products:
        directory = settings(product)
        (root / directory).mkdir(parents=True, exist_ok=True)
        for name in ("app.json", "signing.json"):
            shutil.copyfile(ROOT / directory / name, root / directory / name)
