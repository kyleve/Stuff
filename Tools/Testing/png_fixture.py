"""Small compressed images with real dimensions for file and command tests."""

from functools import lru_cache
import struct
import zlib


def chunk(kind, payload):
    return (
        struct.pack(">I", len(payload))
        + kind
        + payload
        + struct.pack(">I", zlib.crc32(kind + payload))
    )


@lru_cache(maxsize=16)
def png_fixture(width=1206, height=2622, value=0):
    return (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 0, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress((b"\x00" + bytes([value]) * width) * height))
        + chunk(b"IEND", b"")
    )
