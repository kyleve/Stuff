"""RegionKit's 2D TWKB MultiPolygon format. Coordinates are (longitude, latitude)."""

DECIMALS = 7
_SCALE = 10**DECIMALS
_HEADER = b"\xe6\x00"


def encode(geometry):
    """Encode a GeoJSON Polygon or MultiPolygon with explicitly closed rings."""
    polygons = geometry["coordinates"]
    if geometry["type"] == "Polygon":
        polygons = [polygons]
    elif geometry["type"] != "MultiPolygon":
        raise ValueError("Expected polygon geometry")
    if not polygons:
        raise ValueError("Empty polygon collection")

    data = bytearray(_HEADER)

    def unsigned(value):
        while value >= 128:
            data.append((value & 127) | 128)
            value >>= 7
        data.append(value)

    # Delta state spans all rings and polygons. TWKB omits the closing vertex.
    x = y = 0
    unsigned(len(polygons))
    for polygon in polygons:
        if not polygon:
            raise ValueError("Missing exterior ring")
        unsigned(len(polygon))
        for ring in polygon:
            if (
                len(ring) < 4
                or ring[0] != ring[-1]
                or not all(type(v) in (float, int) for v in ring[-1])
            ):
                raise ValueError("Expected a closed ring with at least three vertices")
            unsigned(len(ring) - 1)
            for lon, lat in ring[:-1]:
                if (
                    type(lon) not in (int, float)
                    or type(lat) not in (int, float)
                    or not -180 <= lon <= 180
                    or not -90 <= lat <= 90
                ):
                    raise ValueError("Coordinate outside WGS84 bounds")
                nx, ny = round(lon * _SCALE), round(lat * _SCALE)
                if abs(nx / _SCALE - lon) >= 1e-12 or abs(ny / _SCALE - lat) >= 1e-12:
                    raise ValueError("Coordinate exceeds seven decimal places")
                dx, dy = nx - x, ny - y
                unsigned((dx << 1) ^ (dx >> 63))
                unsigned((dy << 1) ^ (dy >> 63))
                x, y = nx, ny
    return bytes(data)


def decode(data):
    """Return polygons of closed rings, exterior first. Match TinyWKB.swift's limits."""
    if not data.startswith(_HEADER):
        raise ValueError("Unexpected TWKB header")
    offset = len(_HEADER)

    def unsigned():
        nonlocal offset
        value = 0
        for shift in range(0, 29, 7):
            if offset == len(data):
                raise ValueError("Truncated TWKB")
            byte = data[offset]
            offset += 1
            value |= (byte & 127) << shift
            if byte < 128:
                return value
        raise ValueError("Oversized TWKB integer")

    def count(kind, minimum, bytes_per_item):
        value = unsigned()
        if not minimum <= value <= (len(data) - offset) // bytes_per_item:
            raise ValueError(f"Invalid TWKB {kind} count")
        return range(value)

    x = y = 0
    polygons = []
    for _ in count("polygon", 1, 8):
        rings = []
        for _ in count("ring", 1, 7):
            ring = []
            for _ in count("vertex", 3, 2):
                dx, dy = unsigned(), unsigned()
                x += (dx >> 1) ^ -(dx & 1)
                y += (dy >> 1) ^ -(dy & 1)
                if abs(x) > 180 * _SCALE or abs(y) > 90 * _SCALE:
                    raise ValueError("TWKB outside WGS84 bounds")
                ring.append((x / _SCALE, y / _SCALE))
            ring.append(ring[0])
            rings.append(ring)
        polygons.append(rings)
    if offset != len(data):
        raise ValueError("Trailing bytes in TWKB")
    return polygons
