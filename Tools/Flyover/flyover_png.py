"""Flyover publishes only non-interlaced RGB or grayscale captures."""

from pathlib import Path

from Tools.Flyover.flyover_schema_values import FlyoverArtifactError
from Tools import png


def validate_png(path: Path, width: int, height: int) -> None:
    try:
        encoding = png.validate_png(path, width, height)
    except ValueError as error:
        raise FlyoverArtifactError(str(error)) from error
    if encoding.interlaced or encoding.color == 3 or encoding.depth < 8:
        raise FlyoverArtifactError(
            f"invalid PNG {path.name}: unsupported native capture encoding"
        )
