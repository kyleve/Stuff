"""Comparison keys for names that may be stored with different Unicode spellings."""

from unicodedata import normalize


def caseless_key(value: str) -> str:
    # Some combining marks become letters when folded. Order the marks
    # before folding and normalize the result, without changing stored text.
    return normalize("NFD", normalize("NFD", value).casefold())
