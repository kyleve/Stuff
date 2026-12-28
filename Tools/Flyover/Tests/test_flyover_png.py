import struct
from pathlib import Path
import tempfile
import unittest
import zlib

from Tools import png
from Tools.Flyover.flyover_png import validate_png
from Tools.Flyover.flyover_schema_values import FlyoverArtifactError
from Tools.Testing.png_fixture import chunk


class FlyoverPNGTests(unittest.TestCase):
    def test_non_native_encodings_remain_valid_for_other_consumers(self):
        palette = chunk(b"PLTE", b"\x00\x00\x00")
        # Each 8x8 example has zero-valued pixels and one filter byte per
        # row. Adam7 divides the same pixels across 15 shorter rows.
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "other.png"
            for depth, color, interlace, extra, length in (
                (8, 3, 0, palette, 64 + 8),
                (1, 0, 0, b"", 8 + 8),
                (8, 0, 1, b"", 64 + 15),
            ):
                with self.subTest(depth=depth, color=color, interlace=interlace):
                    path.write_bytes(
                        b"\x89PNG\r\n\x1a\n"
                        + chunk(
                            b"IHDR",
                            struct.pack(
                                ">IIBBBBB", 8, 8, depth, color, 0, 0, interlace
                            ),
                        )
                        + extra
                        + chunk(b"IDAT", zlib.compress(bytes(length)))
                        + chunk(b"IEND", b"")
                    )
                    png.validate_png(path, 8, 8)
                    with self.assertRaisesRegex(
                        FlyoverArtifactError, "unsupported native"
                    ):
                        validate_png(path, 8, 8)
