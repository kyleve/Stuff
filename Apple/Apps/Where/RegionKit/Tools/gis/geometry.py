"""Geometry and serialization shared by both publisher adapters."""

import json

import numpy as np
import shapely

from .tracking_accuracy import DECIMALS


def require(condition, message):
    if not condition:
        raise ValueError(message)


def write_json(path, value):
    path.write_text(
        json.dumps(value, ensure_ascii=False, sort_keys=True, indent=2) + "\n"
    )


def counts(geometry):
    parts = shapely.get_parts(geometry)
    return {
        "parts": len(parts),
        "holes": int(shapely.get_num_interior_rings(parts).sum()),
        "vertices": int(shapely.get_num_coordinates(geometry)),
    }


def canonical(geometry):
    geometry = shapely.set_precision(geometry, 10**-DECIMALS)
    require(geometry.is_valid and not geometry.is_empty, "Invalid normalized geometry")
    # GEOS normalizes component order, hole order and ring starting vertices. RFC 7946 uses CCW exteriors.
    geometry = shapely.orient_polygons(shapely.normalize(geometry))
    xy, ring = shapely.get_coordinates(
        shapely.get_rings(shapely.get_parts(geometry)), return_index=True
    )
    require(
        np.isfinite(xy).all()
        and (abs(xy[:, 0]) <= 180).all()
        and (abs(xy[:, 1]) <= 90).all(),
        "Non-finite or out-of-range longitude/latitude",
    )
    require(
        (abs(np.diff(xy[:, 0]))[np.diff(ring) == 0] <= 180).all(),
        "Polygon edge crosses the antimeridian; split it before publishing",
    )
    return geometry
