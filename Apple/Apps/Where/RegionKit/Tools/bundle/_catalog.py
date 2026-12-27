"""Validate and index the ordered geographic nodes before writing any files."""

import re

from .. import release_format as fmt
from ..release_format import require

# Other names come from the locale's country list or the publisher's spelling.
_LOCALIZATION = {
    "us-CA": "region.california",
    "us-NY": "region.newYork",
    "canada": "region.canada",
}


def _entry(feature):
    code = feature["id"]
    require(
        isinstance(code, str)
        and re.fullmatch("[A-Za-z0-9]+(?:-[A-Za-z0-9]+)*", code)
        and code != "other",
        f"Invalid region ID {code!r}",
    )
    name = feature["name"]
    require(isinstance(name, str) and name.strip(), f"Missing region name for {code}")
    kind = feature["kind"]
    require(
        kind in ("country", "province", "state", "territory", "federalDistrict"),
        f"Invalid kind for {code}",
    )
    loggable = feature["isLoggable"]
    require(type(loggable) is bool, f"Invalid logging eligibility for {code}")
    node = dict(id=code, name=name, kind=kind, isLoggable=loggable)
    if "parentID" in feature:
        require(kind != "country", f"Country cannot have a parent: {code}")
        require(isinstance(feature["parentID"], str), f"Invalid parent ID for {code}")
        node["parentID"] = feature["parentID"]
    if code in _LOCALIZATION:
        node["localizationKey"] = _LOCALIZATION[code]
    if loggable:
        if kind == "country":
            require(code in fmt.EUROPE_IDS, f"Unexpected country {code}")
        require(
            feature.get("geometry", {}).keys() == fmt.NORMALIZED.keys(),
            f"Missing geometry for {code}",
        )
        node["geometry"] = feature["geometry"]
    else:
        require(
            kind == "country" and "geometry" not in feature,
            f"Invalid grouping country {code}",
        )
    return node


def catalog(features, aliases):
    """Apply local names and check hierarchy without requiring a complete release."""
    nodes = {}
    for feature in features:
        node = _entry(feature)
        code = node["id"]
        require(code not in nodes, f"Duplicate region ID {code}")
        nodes[code] = node
    for code, node in nodes.items():
        seen = {code}
        parent = node.get("parentID")
        while parent is not None:
            require(parent in nodes, f"Missing parent {parent} of {code}")
            require(parent not in seen, f"Cyclic region hierarchy at {parent}")
            seen.add(parent)
            parent = nodes[parent].get("parentID")
    require(
        isinstance(aliases, dict),
        "Expected aliases.json to map region IDs to lists of search names",
    )
    for code, names in aliases.items():
        require(code in nodes, f"Unknown search alias region {code}")
        require(
            isinstance(names, list)
            and all(isinstance(name, str) and name.strip() for name in names),
            f"Invalid search aliases for {code}",
        )
        nodes[code]["aliases"] = names
    return list(nodes.values())
