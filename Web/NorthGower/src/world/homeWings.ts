import { Color } from 'three';
import { facade, type Building } from './buildings.ts';
import { profile } from './roofs.ts';
import { frontDoor, pictureWindow } from './courtHomes.ts';
import { charcoal, stone, trim, type Exterior } from './exterior.ts';

const green = new Color(0x314640), stucco = new Color(0xebebdd);
const dark = new Color(0x2e3034), red = new Color(1.19, 0.88, 0.72);

// The drive cuts and front walks belong to the ground-floor parts.
// When a roof crosses the boundary between living space and garage,
// draw the complete roof from the house frame.
export function crossGable(h: Building, b: Exterior, eave: number, paint: Color, roof: Color) {
    const { width, depth, height } = h;
    const { walls, pitched, sash, canopy, box } = b;
    const front = depth / 2;
    walls({ x: 0, z: 0, width, depth, eave, tint: paint });
    canopy(0, 3.01, front - 0.04, width + 0.11, 0.91, 0.39, roof);
    if (h.drive) {
        pitched({ x: 0, z: 0, width, depth, peak: height, eave, tint: paint, roof });
        for (const x of [-1.13, 1.13]) sash(x, 3.82, front, 1.04, 1.23);
        for (const z of [-2.2, 1.4]) sash(width / 2, 3.73, z, 1.16, 1.34, Math.PI / 2);
        return;
    }
    pitched({ x: 1.42, z: 0, width: width + 2.84, depth, roof, tint: paint, across: true, eave, peak: height,
        ridgeOffset: h.style?.ridgeOffset });
    const { door } = facade(h);
    frontDoor(b, door, 0.43, front, green);
    box(door, -0.5, front + 0.55, 2.31, 0.93, 1.21, stone);
    b.steps(door, 0.27, front + 1.16, 2.22);
    for (const x of [-3.29, 3.29]) pictureWindow(b, x, front, 2.24, 0.94, 1.56);
    for (const x of [-3.29, 0, 3.29]) {
        sash(x, 3.83, front, 1.38, 1.21);
        sash(x, 3.83, -front, 1.39, 1.23, Math.PI);
        for (const side of [-1, 1]) box(x + side * 0.94, 3.76, front + 0.07, 0.35, 1.36, 0.074, dark);
    }
    for (const z of [-3, 0.5, 3.5]) sash(-width / 2, 1.13, z, 1.04, 1.35, -Math.PI / 2);
}

// On the inner bend the street side has only one storey. The rear
// wall reaches the upper floor and the ridge is well behind centre.
export function saltbox(h: Building, b: Exterior, eave: number, paint: Color, roof: Color) {
    const { width, depth, height } = h, front = depth / 2;
    const { v, solid, tiles, boards, sash, box } = b;
    b.walls({ x: 0, z: 0, width, depth, eave, tint: paint });
    if (h.drive) return;
    const left = -12, right = width / 2;
    const ridge = h.style?.ridgeOffset ?? 0, back = 5.99;
    for (const [edge, y] of [[front + 0.32, eave], [-front - 0.32, back]]) {
        tiles.quad(v(left - 0.34, y, edge), v(right + 0.34, y, edge),
            v(right + 0.34, height, ridge), v(left - 0.34, height, ridge), roof,
            (right - left) / 2.1, Math.hypot(ridge - edge, height - y) / 2.4);
        box((left + right) / 2, y - 0.18, edge - Math.sign(edge) * 0.16, right - left + 0.74, 0.2, 0.39, trim);
        for (const x of [left, right]) {
            const end = Math.sign(edge) * front;
            boards.quad(v(x, eave, end), v(x, eave, ridge), v(x, height, ridge), v(x, y, end), paint, 1, 3.71);
            const lip = x + Math.sign(x) * 0.34;
            solid.quad(v(lip, y - 0.19, edge), v(lip, height - 0.19, ridge),
                v(lip, height, ridge), v(lip, y, edge), trim);
            solid.quad(v(lip, y - 0.19, edge), v(lip, height - 0.19, ridge),
                v(x, height - 0.19, ridge), v(x, y - 0.19, edge), trim);
        }
    }
    boards.quad(v(left, eave, -front), v(right, eave, -front), v(right, back, -front), v(left, back, -front),
        paint, 12.4, 2.7);
    // The little peak in the returns just ahead of the long ridge
    // corresponds to a dormer and a pair of skylights in the aerial.
    const dormer = { x: 2.87, z: -1.34, width: 3.21, depth: 1.99, tint: paint, eave: 7.13 };
    b.walls({ ...dormer, base: { storey: 5.91 } });
    b.pitched({ ...dormer, roof, peak: 7.94, joinedRear: true, overhang: 0.16 });
    for (const x of [2.24, 3.49]) {
        sash(x, 6.29, -0.34, 0.84, 0.63);
        const pane = (w: number, offset: number, tint: Color) => {
            const point = (dx: number, z: number) =>
                v(x + dx, height + (eave - height) * (z - ridge) / (front + 0.32 - ridge) + offset, z);
            solid.quad(point(-w, 1.99 + w), point(w, 1.99 + w), point(w, 1.99 - w), point(-w, 1.99 - w), tint);
        };
        pane(0.53, 0.055, dark);
        pane(0.43, 0.069, new Color(0x445360));
    }
    for (const x of [-9.5, -6.1, -2.3, 1.4, 4.1]) sash(x, 3.74, -front, 1.25, 1.34, Math.PI);
    for (const x of [left, right]) sash(x, 3.73, ridge, 1.27, 1.34, Math.sign(x) * Math.PI / 2);
    const { door } = facade(h);
    frontDoor(b, door, 0.47, front, charcoal);
    b.steps(door, 0.37, front, 2.26);
    for (const x of [-3.28, 3.28]) pictureWindow(b, x, front, 2.63, 0.96, 1.46);
    for (const z of [-2.8, 0.34, 3.21]) sash(right, 1.1, z, 1.19, 1.4, Math.PI / 2);
}

export function splitLevel(h: Building, b: Exterior, eave: number, roof: Color) {
    const { width, depth, height } = h;
    const { pitched, walls, sash, box } = b;
    const front = depth / 2;
    if (h.drive) {
        walls({ x: 0, z: 0, width, depth, eave: 2.74, tint: red, masonry: 'brick' });
        pitched({ x: -1.67, z: 0, width: 3.17, depth, eave: 2.76, peak: 4.09, across: true, tint: stucco, roof });
        const high = { x: 4.51, z: -1.5, width: 9.98, depth: 11.4, eave, tint: stucco };
        walls({ ...high, base: { storey: 2.73 } });
        pitched({ ...high, across: true, peak: height, roof });
        box(3.89, 2.66, -5.64, 9.05, 0.11, 3.22, charcoal);
        for (const x of [1.48, 4.6, 7.68]) {
            sash(x, 3.5, 4.2, 1.42, 1.22);
            sash(x, 3.5, -7.2, 1.42, 1.22, Math.PI);
        }
        return;
    }
    if (h.style?.role === 'wing') {
        walls({ x: 0, z: 0, width, depth, eave, tint: stucco });
        pitched({ x: 0, z: 0, width, depth, eave, peak: height, across: true, tint: stucco, roof });
        return;
    }
    // The high roof above the double door extends into this part of
    // the house. The lower ridge starts just to the left of the entry.
    const lower = { x: 3.2, z: 0, width: 7.8, depth, eave, tint: stucco };
    walls({ x: 0, z: 0, width, depth, eave: 2.74, tint: red, masonry: 'brick' });
    walls({ ...lower, base: { storey: 2.73 }, masonry: 'brick', tint: red });
    pitched({ ...lower, peak: height, across: true, roof, ridgeOffset: h.style?.ridgeOffset });
    const { door } = facade(h);
    frontDoor(b, door, 1.24, front, green);
    box(door, -0.61, front + 0.54, 2.74, 1.85, 1.21, stone);
    b.steps(door, 1.07, front + 1.13, 2.19);
    b.canopy(door, 3.56, front - 0.12, 3.23, 1.54, 0.49, roof);
    pictureWindow(b, 4.82, front, 2.86, 1.69, 1.69);
    for (const x of [-5.28, -2.52]) sash(x, 1.28, front, 1.33, 0.92);
    for (const z of [-3, 0.2, 3.4]) sash(width / 2, 1.8, z, 1.44, 1.38, Math.PI / 2);
}

// The front garage projects from the long hip beside Danbury.
// Its roof carries back to the main slope above a pair of offset doors.
export function staggered(h: Building, b: Exterior, eave: number, tint: Color, roof: Color) {
    const { width, depth, height, style } = h;
    const front = depth / 2;
    const wing = { x: 0, z: 0, width, depth, eave, tint };
    b.walls({ ...wing, eave: 1.08, masonry: 'limestone', tint: new Color(0xd7c3a8) });
    b.walls({ ...wing, base: { storey: 1.08 } });
    if (style?.role === 'garage') {
        b.pitched({ ...wing, z: -2.65, depth: depth + 5.3, roof, peak: height, joinedRear: true });
        b.entrance(2.67, 0.04, front, trim);
        return;
    }
    b.pitched({ ...wing, across: true, hip: style?.hip, ridgeOffset: style?.ridgeOffset, roof, peak: height });
    for (const z of [-4.36, 0, 4.36]) {
        b.sash(width / 2, 1.82, z, 1.2, 0.63, Math.PI / 2);
        b.sash(-width / 2, 1.22, z, 1.32, 1.37, -Math.PI / 2);
    }
    const { door } = facade(h);
    frontDoor(b, door, 0.45, front, dark);
    pictureWindow(b, -10.27, front, 2.86, 1.15, 1.56);
    b.box(door, -0.54, front + 0.66, 4.9, 0.99, 1.44, stone);
    b.steps(door, 0.29, front + 1.38, 2.75);
    b.pitched({ x: door, z: front - 2.32, width: 5.16, depth: 7.73, eave: 3.42,
        roof, peak: 5.17, tint, joinedRear: true });
    for (const s of [-1, 1]) {
        const x = door + s * 2.13;
        b.box(x, 0.45, front + 1.16, 0.44, 0.86, 0.44, stone);
        b.box(x, 1.31, front + 1.16, 0.25, 2.12, 0.25, trim);
        for (const d of [2.26, 7.41, 10.61]) b.sash(s * d, 1.19, -front, 1.54, 1.36, Math.PI);
    }
}

// Opposite the barns the driveway climbs to the end gable before
// descending to a lower garage. Use the garage threshold as the datum
// for the whole house, including the uphill foundation and window sills.
export function hillside(h: Building, b: Exterior, tint: Color, roof: Color) {
    const { width, depth, height, style } = h, half = width / 2, front = depth / 2;
    const wing = { x: 0, z: 0, width, depth, tint, ...profile(h) };
    const uphill = style?.roof === 'endGable';
    const sill = uphill ? 2.81 : h.drive ? 0.19 : 1.24;
    b.walls({ ...wing, base: { foundation: sill } });
    b.pitched({ ...wing, roof, peak: height });
    if (uphill) {
        for (const side of [-1, 1]) {
            const x = half * side;
            for (const z of [-3.65, 0.27, 4.64]) {
                b.sash(x, 3.45, z, 1.61, 1.54, side * Math.PI / 2);
                b.box(x, 3.2, z, 0.39, 0.15, 2.06, stone);
            }
            pictureWindow(b, 3.34 * side, front, 3.05, 3.32, 1.84);
            b.sash(wing.ridgeOffset + 1.12 * side, 6.23, front, 1.26, 1.45);
        }
        b.entrance(0, 2.66, front, green);
        b.canopy(0, 5.23, front - 0.12, 3.08, 1.8, 0.51, roof);
        b.box(0, 1.31, front + 0.72, 2.91, 1.35, 1.63, stone);
        b.steps(0, 2.49, front + 1.38, 2.36);
        for (const x of [-1.29, 1.29]) b.box(x, 2.64, front + 1.37, 0.19, 2.63, 0.19, trim);
    } else if (style?.role === 'home') {
        const { door } = facade(h);
        frontDoor(b, door, 1.14, front, dark);
        b.canopy(door, 3.99, front - 0.14, 3.78, 1.89, 0.43, roof);
        b.box(door, -0.23, front + 0.67, 3.31, 1.37, 1.42, stone);
        b.steps(door, 0.99, front + 1.32, 2.34);
        b.sash(1.27, 2.1, front, 1.32, 1.45);
        b.box(1.22, 4.87, -2.45, 0.86, 2.86, 0.68, red);
        b.box(1.22, 7.71, -2.45, 0.94, 0.14, 0.77, charcoal);
    } else if (h.drive) {
        for (const z of [-2.05, 2.11]) b.sash(-half, 1.22, z, 1.09, 0.98, -Math.PI / 2);
    } else if (depth > 5) {
        for (const z of [-1.91, 1.96]) b.sash(half, 2.43, z, 1.19, 1.26, Math.PI / 2);
        for (const x of [-1.98, 1.99]) b.sash(x, 1.89, -front, 1.51, 1.44, Math.PI);
    }
}

// The Russvern ridge carries through to the middle of the hip. The
// small diagonal roof behind the chimney sits on its own rotated walls.
export function bungalow(h: Building, b: Exterior, eave: number, tint: Color, roof: Color) {
    const { width, depth, height } = h;
    const front = depth / 2;
    const wing = { x: 0, z: 0, width, depth, eave, tint };
    b.walls({ ...wing, masonry: 'brick', base: { foundation: 0.16 } });
    if (h.drive || h.style?.role === 'wing') {
        b.pitched({ ...wing, roof, peak: height, hip: h.drive ? 5.11 : 3.1, overhang: 0.45 });
        if (h.drive) for (const z of [-3.87, 0.23, 4.4]) b.sash(width / 2, 1.56, z, 1.32, 0.72, Math.PI / 2);
        else b.sash(0, 0.72, -front, 2.35, 1.38, Math.PI);
        return;
    }
    b.pitched({ ...wing, x: 2.52, width: width + 5.04, across: true, ridgeOffset: h.style?.ridgeOffset,
        peak: height, roof, overhang: 0.43 });
    const { door } = facade(h);
    frontDoor(b, door, 0.16, front, dark);
    b.box(door, -0.54, front + 0.65, 2.71, 0.7, 1.33, stone);
    for (const x of [-7.21, -4.21, -1.21]) b.sash(x, 1.16, front, 1.61, 1.09);
    pictureWindow(b, 3.21, front, 3.73, 0.64, 1.62);
    for (const x of [-6.74, 6.76]) b.sash(x, 1.05, -front, 1.26, 1.17, Math.PI);
    for (const z of [-2.65, 2.65]) b.sash(-width / 2, 1.18, z, 1.36, 1.08, -Math.PI / 2);
    b.box(2.47, 2.78, 2.49, 0.71, 2.06, 0.65, red);
    b.box(2.47, 4.84, 2.49, 0.81, 0.12, 0.77, dark);
}

// On Stillwood the main hip reaches well above the front garage.
// Its long street slope is interrupted by the entrance dormer and
// the lower gable over the right-hand bay.
export function dormers(h: Building, b: Exterior, eave: number, tint: Color, roof: Color) {
    const { width, depth, height } = h;
    const front = depth / 2;
    const wing = { x: 0, z: 0, width, depth, eave, tint };
    b.walls({ ...wing, masonry: 'brick' });
    if (h.drive) {
        b.pitched({ ...wing, roof, peak: height, across: true, hip: 3.66, overhang: 0.45 });
        for (const z of [-1.67, 1.3]) b.sash(-width / 2, 1.61, z, 1.08, 0.88, -Math.PI / 2);
        return;
    }
    if (h.style?.role === 'wing') {
        b.pitched({ ...wing, roof, peak: height, joinedRear: true });
        pictureWindow(b, 0, front, 3.53, 0.87, 1.71);
        b.sash(0, 3.79, front, 1.17, 0.91);
        return;
    }
    b.pitched({ ...wing, x: 0.38, z: 0.22, depth: 13.23, ridgeOffset: 0.87,
        across: true, hip: 6.42, roof, peak: height, overhang: 0.52 });
    for (const x of [-7.02, -3.39, 0.23, 4.01, 7.2]) b.sash(x, 1.05, -front, 1.78, 1.45, Math.PI);
    for (const side of [-1, 1]) for (const z of [-4.28, -1.97]) {
        b.sash(side * width / 2, 1.2, z, 1.08, 1.42, side * Math.PI / 2);
    }
    const { door } = facade(h);
    frontDoor(b, door, 0.49, front, green);
    const porch = front + 2.06;
    b.box(door, -0.54, front + 1.04, 3.58, 1.03, 2.08, stone);
    b.steps(door, 0.34, porch, 2.31);
    for (const side of [-1, 1]) {
        const x = door + side * 1.56;
        b.box(x, 0.49, porch - 0.17, 0.47, 0.62, 0.45, stone);
        b.box(x, 1.11, porch - 0.17, 0.25, 2.12, 0.25, trim);
    }
    b.box(door, 3.08, front + 1.27, 3.84, 0.26, 2.55, trim);
    const dormer = { x: door, z: front - 0.28, width: 3.54, depth: 4.47, eave: 5.14, tint: stucco };
    b.walls({ ...dormer, base: { storey: 3.31 } });
    b.pitched({ ...dormer, roof, peak: 6.81, joinedRear: true });
    b.sash(door, 3.67, dormer.z + dormer.depth / 2, 1.76, 1.25);
}
