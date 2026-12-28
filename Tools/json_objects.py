"""Decode manifest objects without silently discarding a repeated field."""

import json


def _unique_fields(pairs):
    fields = dict(pairs)
    if len(fields) != len(pairs):
        raise ValueError("Duplicate JSON field.")
    return fields


def decode_object(data: bytes) -> dict:
    value = json.loads(data, object_pairs_hook=_unique_fields)
    if not isinstance(value, dict):
        raise ValueError("Expected a JSON object.")
    return value
