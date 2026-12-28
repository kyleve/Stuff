"""Check the dimensions, chunk integrity and complete compressed scanlines of a PNG."""

from dataclasses import dataclass
from itertools import chain
from pathlib import Path
import os
import stat
import struct
import zlib


MAX_FILE_BYTES = 128 * 1024 * 1024
MAX_DECODED_BYTES = 512 * 1024 * 1024


@dataclass(frozen=True)
class Encoding:
    depth: int
    color: int
    interlaced: bool


def validate_png(path: Path, width: int, height: int) -> Encoding:
    try:
        return _validate(path, width, height)
    except (OSError, ValueError, zlib.error, struct.error) as error:
        raise ValueError(f"invalid PNG {path.name}: {error}") from error


def _scanlines(width, height, bits_per_pixel, interlaced):
    # An interlaced PNG stores seven smaller images (Adam7). Each pass
    # starts at (x, y) and samples every (dx, dy) pixels. Empty passes
    # have no filter bytes. A packed scanline ends at a byte boundary.
    passes = (
        (
            (0, 0, 8, 8),
            (4, 0, 8, 8),
            (0, 4, 4, 8),
            (2, 0, 4, 4),
            (0, 2, 2, 4),
            (1, 0, 2, 2),
            (0, 1, 1, 2),
        )
        if interlaced
        else ((0, 0, 1, 1),)
    )
    start = 0
    for x, y, dx, dy in passes:
        if x < width and y < height:
            pixels = len(range(x, width, dx))
            stride = 1 + (pixels * bits_per_pixel + 7) // 8
            stop = start + len(range(y, height, dy)) * stride
            yield range(start, stop, stride)
            start = stop


def _validate(path: Path, width: int, height: int) -> Encoding:
    descriptor = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    with os.fdopen(descriptor, "rb") as source:
        status = os.fstat(source.fileno())
        if not stat.S_ISREG(status.st_mode) or status.st_size > MAX_FILE_BYTES:
            raise ValueError("image is not a bounded regular file")

        def read(count):
            data = source.read(count)
            if len(data) != count:
                raise ValueError("truncated image")
            return data

        if read(8) != b"\x89PNG\r\n\x1a\n":
            raise ValueError("missing PNG signature")
        decoder = zlib.decompressobj()
        encoding = None
        palette = False
        expected = 0
        decoded = 0
        saw_data = False
        data_ended = False
        while True:
            length, kind = struct.unpack(">I4s", read(8))
            if not kind.isalpha():
                raise ValueError("invalid PNG chunk name")
            if length > MAX_FILE_BYTES:
                raise ValueError("chunk exceeds the size limit")
            payload = read(length)
            checksum = struct.unpack(">I", read(4))[0]
            if zlib.crc32(payload, zlib.crc32(kind)) != checksum:
                raise ValueError("chunk checksum mismatch")
            if encoding is None and kind != b"IHDR":
                raise ValueError("missing image header")
            if kind == b"IHDR":
                if encoding is not None or length != 13:
                    raise ValueError("invalid image header")
                (
                    actual_width,
                    actual_height,
                    depth,
                    color,
                    compression,
                    filtering,
                    interlace,
                ) = struct.unpack(">IIBBBBB", payload)
                if (
                    (actual_width, actual_height) != (width, height)
                    or width <= 0
                    or height <= 0
                ):
                    raise ValueError(
                        f"expected dimensions {width}x{height}, got {actual_width}x{actual_height}"
                    )
                channels = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}.get(color)
                if (
                    channels is None
                    or depth not in (1, 2, 4, 8, 16)
                    or (color == 3 and depth == 16)
                    or (color not in (0, 3) and depth < 8)
                    or compression
                    or filtering
                    or interlace not in (0, 1)
                ):
                    raise ValueError("invalid PNG encoding")
                encoding = Encoding(depth, color, bool(interlace))
                passes = list(_scanlines(width, height, channels * depth, interlace))
                expected = passes[-1].stop
                filters = chain.from_iterable(passes)
                offset = next(filters)
                if expected > MAX_DECODED_BYTES:
                    raise ValueError("decoded image exceeds the size limit")
            elif kind == b"IDAT":
                if encoding.color == 3 and not palette:
                    raise ValueError("missing palette")
                if data_ended:
                    raise ValueError("non-consecutive image data")
                saw_data = True
                pending = payload
                while pending:
                    block = decoder.decompress(
                        pending, min(64 * 1024, expected - decoded + 1)
                    )
                    while offset < decoded + len(block):
                        if block[offset - decoded] > 4:
                            raise ValueError("invalid scanline filter")
                        offset = next(filters, expected + 1)
                    decoded += len(block)
                    if decoded > expected or decoder.unused_data:
                        raise ValueError("extra image data")
                    pending = decoder.unconsumed_tail
            elif kind == b"IEND":
                if (
                    length
                    or not saw_data
                    or not decoder.eof
                    or decoded != expected
                    or source.read(1)
                ):
                    raise ValueError("incomplete or trailing image data")
                return encoding
            else:
                if saw_data:
                    data_ended = True
                if kind == b"PLTE":
                    if (
                        palette
                        or saw_data
                        or not 0 < length <= 768
                        or length % 3
                        or encoding.color in (0, 4)
                        or (encoding.color == 3 and length // 3 > 2**encoding.depth)
                    ):
                        raise ValueError("invalid palette")
                    palette = True
                elif not kind[0] & 32:
                    raise ValueError("unsupported critical chunk")
