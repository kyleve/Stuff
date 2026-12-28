import type { Polygon } from '../../rendering/geometry.ts';

// A small curved fragment can be entirely grout after beveling.
// Pass the measured area to faces that use a wider joint.
type Fragment = (tile: Polygon, area: number) => void;

// Keep the section of the contour on one side of a grout line.
function clip(shape: Polygon, axis: 0 | 1, value: number, side: number) {
    const out: Polygon = [];
    let prev = shape[shape.length - 1];
    for (const point of shape) {
        const d = (point[axis] - value) * side;
        const start = (prev[axis] - value) * side;
        if (start * d < 0) {
            const t = start / (start - d);
            const i = 1 - axis;
            const v = prev[i] + t * (point[i] - prev[i]);
            out.push(axis === 0 ? [value, v] : [v, value]);
        }
        if (d >= 0) out.push(point);
        prev = point;
    }
    return out;
}

// A concave letter can enter one square twice. The clipping boundary
// then runs back over itself. Split at that contact before the renderer
// nudges each corner, or the return path can cross the face of the tile.
function fragments(shape: Polygon, place: Fragment) {
    const near = (a: number, b: number) => Math.abs(a - b) < 1e-8;
    const tile = [...shape];
    // Clipping can leave a point twice or a spur that doubles back
    // along the joint. Removing a spur can expose a second one.
    while (tile.length >= 3) {
        const straight = tile.findIndex(([x, y], i) => {
            const [a, b] = tile[(i + tile.length - 1) % tile.length];
            const [c, d] = tile[(i + 1) % tile.length];
            return near(x, c) && near(y, d)
                || near(x, a) && near(x, c) || near(y, b) && near(y, d);
        });
        if (straight < 0) break;
        tile.splice(straight, 1);
    }
    if (tile.length < 3) return;
    let area = 0;
    for (let i = 0; i < tile.length; i++) {
        const a = tile[i], b = tile[(i + 1) % tile.length];
        area += a[0] * b[1] - a[1] * b[0];
        const axis = near(a[0], b[0]) ? 0 : near(a[1], b[1]) ? 1 : undefined;
        if (axis === undefined) continue;
        const along = 1 - axis;
        for (let j = 2; j < tile.length; j++) {
            const p = tile[(i + j) % tile.length];
            if (!near(p[axis], a[axis]) || (p[along] - a[along]) * (p[along] - b[along]) >= 0) continue;
            const ring = [...tile.slice(i), ...tile.slice(0, i)];
            fragments(ring.slice(1, j + 1), place);
            fragments([...ring.slice(j), a], place);
            return;
        }
    }
    // Anything smaller than a thousandth of a square disappears
    // under the joint. Don't make that sliver a separate paint target.
    const size = Math.abs(area) / 2;
    if (size > .001) place(tile, size);
}

// The near lip of a stairwell hides the lower steps. Clip at
// that fixed edge even if the user crops further down the platform.
export function cutAbove(shape: Polygon, bottom: number, place: Fragment) {
    const face = clip(shape, 1, bottom, -1);
    if (face.length >= 3) fragments(face, place);
}

// The valleys of W and the apex of A also meet on vertical joints.
// Trim the sloping glass at that seam without rotating its other edges.
export function cutColumns(shape: Polygon, left: number, right: number, place: Fragment) {
    const tile = clip(clip(shape, 0, left, 1), 0, right, -1);
    if (tile.length >= 3) fragments(tile, place);
}

// A square grid runs through both the letters and the field. Cut after
// positioning the lettering so a scaled subtitle keeps the same joints.
export function cutSquares(contour: Polygon, place: Fragment, tolerance = .004) {
    // Treat a curve that grazes the edge within a small fraction of
    // a grout joint as a contact, avoiding hairline slivers at tangents.
    const snap = (x: number) => Math.abs(x - Math.round(x)) < tolerance ? Math.round(x) : x;
    const shape: Polygon = contour.map(([x, y]) => [snap(x), snap(y)]);
    const first = (axis: number) => Math.floor(Math.min(...shape.map(p => p[axis])));
    const last = (axis: number) => Math.ceil(Math.max(...shape.map(p => p[axis])));
    const left = first(0), right = last(0), bottom = last(1);
    for (let y = first(1); y < bottom; y++) {
        const row = clip(clip(shape, 1, y, 1), 1, y + 1, -1);
        for (let x = left; x < right; x++) cutColumns(row, x, x + 1, place);
    }
}
