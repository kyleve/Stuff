"""Fixed display outlines. The app still chooses detail for the interactive map."""

from dataclasses import dataclass
import math
import re

from .. import tiny_wkb


def views(region):
    """Validate every output name before the builder starts staging files."""
    result = {}
    for name, tolerance, west in _views(region):
        if (
            not re.fullmatch("[a-z0-9]+(?:-[a-z0-9]+)*", name)
            or name == "full"
            or name in result
        ):
            raise ValueError(f"Invalid or duplicate artwork name for {region}: {name}")
        result[name] = tolerance, west
    return result


def _views(region):
    """File stem, relative detail and optional western cutoff, in catalog order."""
    iberia = region in ("pt", "es")
    west = -11 if iberia else None
    yield "medium", 1 / 600, west
    if iberia:
        yield "medium-wide", 1 / 600, None
    yield "micro", 1 / 60, west
    yield "small", 1 / 240, west
    if region == "us-HI":
        yield "small-main-islands", 1 / 240, -161


def _longitude_span(intervals):
    """Use the complement of the widest unoccupied gap across the antimeridian."""
    intervals.sort()
    start, end = intervals[0]
    gap = start + 360 - max(east for _, east in intervals)
    for west, east in intervals[1:]:
        if west - end > gap:
            gap = west - end
            start = west
        end = max(end, east)
    width = 360 - gap
    center = start + width / 2
    return (center - 360 if center > 180 else center), width


def _intervals(exterior):
    longitudes = [lon for lon, _ in exterior]
    low, high = min(longitudes), max(longitudes)
    if high - low <= 180:
        return [(low, high)]
    center, width = _longitude_span([(lon, lon) for lon in longitudes])
    west = center - width / 2
    if west < -180:
        west += 360
    east = west + width
    if east > 180:
        return [(west, 180), (-180, east - 360)]
    return [(west, east)]


@dataclass(frozen=True)
class Frame:
    center: float
    latitude: float
    width: float
    height: float

    @classmethod
    def enclosing(cls, polygons):
        if not polygons:
            raise ValueError("No visible polygons in artwork frame")
        exteriors = [rings[0] for rings in polygons]
        west, east, south, north = 180, -180, 90, -90
        for exterior in exteriors:
            for lon, lat in exterior:
                west, east = min(west, lon), max(east, lon)
                south, north = min(south, lat), max(north, lat)
        center, width = (west + east) / 2, east - west
        if width > 180:
            center, width = _longitude_span(
                [pair for ring in exteriors for pair in _intervals(ring)]
            )
        return cls(center, (south + north) / 2, width, north - south)

    def descriptor(self):
        return dict(
            centerLongitude=self.center,
            height=self.height,
            midLatitude=self.latitude,
            width=self.width,
        )

    @property
    def correction(self):
        return max(math.cos(self.latitude * math.pi / 180), 0.1)

    @property
    def extent(self):
        return max(self.height, self.width * self.correction)

    def project(self, ring, scale=1):
        correction = self.correction
        for lon, lat in ring:
            delta = (lon - self.center + 540) % 360 - 180
            yield delta * correction / scale, (lat - self.latitude) / scale

    def visible(self, ring, extent):
        points = self.project(ring)
        left, bottom = right, top = next(points)
        for x, y in points:
            left, right = min(left, x), max(right, x)
            bottom, top = min(bottom, y), max(top, y)
            if right - left >= extent or top - bottom >= extent:
                return True
        return False


def _simplify(ring, frame, tolerance):
    vertices = []
    for point in ring:
        if not vertices or vertices[-1] != point:
            vertices.append(point)
    if len(vertices) <= 4:
        return vertices
    points = list(frame.project(vertices, max(0.0001, frame.extent)))
    x0, y0 = points[0]
    split = max(
        range(len(points)),
        key=lambda i: (points[i][0] - x0) ** 2 + (points[i][1] - y0) ** 2,
    )
    # Split the closed ring at its farthest point, then simplify both arcs
    # with iterative Ramer-Douglas-Peucker. Keep original coordinates and order.
    last = len(points) - 1
    keep = {0, split, last}
    pending = [(0, split), (split, last)]
    while pending:
        first, end = pending.pop()
        ax, ay = points[first]
        bx, by = points[end]
        dx, dy = bx - ax, by - ay
        length = dx * dx + dy * dy
        limit = tolerance * tolerance
        farthest = None
        for i in range(first + 1, end):
            x, y = points[i]
            t = ((x - ax) * dx + (y - ay) * dy) / length if length else 0
            t = max(0, min(1, t))
            vx, vy = x - (ax + t * dx), y - (ay + t * dy)
            distance = vx * vx + vy * vy
            if distance > limit:
                limit, farthest = distance, i
        if farthest is not None:
            keep.add(farthest)
            pending.extend(((first, farthest), (farthest, end)))

    # A very small island can collapse to a line. Keep three source vertices
    # in traversal order, even when that triangle has the opposite signed area.
    if len(keep) < 4:
        keep = {0, last // 3, (2 * last) // 3, last}
    return [vertices[i] for i in sorted(keep)]


def _reduce(polygons, frame, tolerance):
    # Frame the drawing and filter small islands at the original scale.
    # Simplification uses the surviving land, so remote specks don't erase detail.
    extent = frame.extent * tolerance
    visible = [p for p in polygons if frame.visible(p[0], extent)]
    scale = Frame.enclosing(visible)
    for exterior, *holes in visible:
        result = [_simplify(exterior, scale, tolerance)]
        for hole in holes:
            reduced = _simplify(hole, scale, tolerance)
            if frame.visible(reduced, extent):
                result.append(reduced)
        yield result


def draw(views, directory):
    """Read the staged display geometry and return the index entries for its outlines."""
    polygons = tiny_wkb.decode((directory / "full.twkb").read_bytes())
    grouped = {}
    for name, (tolerance, west) in views.items():
        # The cutoffs run through water. Keep entire polygons, including holes.
        selected = (
            polygons
            if west is None
            else [p for p in polygons if any(lon >= west for lon, _ in p[0])]
        )
        frame = Frame.enclosing(selected)
        reduced = list(_reduce(selected, frame, tolerance))
        data = tiny_wkb.encode({"type": "MultiPolygon", "coordinates": reduced})
        (directory / f"{name}.twkb").write_bytes(data)
        grouped.setdefault(frame, []).append(name)
    return [
        dict(sizes=sizes, projection=frame.descriptor())
        for frame, sizes in grouped.items()
    ]
