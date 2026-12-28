"""The local capture inventory shared by Pages staging and post-deploy retention."""

import json

from Tools.Flyover.flyover_bundle import Capture


def decode_selection(data):
    def unique(pairs):
        result = dict(pairs)
        if len(result) != len(pairs):
            raise ValueError("Repeated Flyover app selection")
        return result

    return json.loads(data, object_pairs_hook=unique)


def checked_selection(selection: dict, app_ids: set[str]) -> dict[str, str]:
    """A missing key is not confirmation that the app lacks a published capture."""
    if not isinstance(selection, dict) or set(selection) != app_ids:
        raise ValueError("Incomplete Flyover app selection")
    present = {}
    for app, tag in selection.items():
        if tag is not None:
            if Capture.from_tag(tag).app_id != app:
                raise ValueError("Mismatched Flyover app selection")
            present[app] = tag
    return present
