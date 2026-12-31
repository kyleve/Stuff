import type { Group, Material } from 'three';
import { doorLeaf } from '../car/doors.ts';
import { block, sides, surface, trim, type XYZ } from '../car/parts.ts';
import { type Carbody, doorClearance, sideWidth } from './dimensions.ts';
import type { Finishes } from './finish.ts';

// Draw outward-facing lettering on each side with the same reading order.
export function placard(g: Group, m: Material, x: number, y: number, d: number, width: number, height: number) {
    const span = Math.sign(x) * width / 2;
    const row = (v: number): XYZ[] => [[x, v, -d + span], [x, v, -d - span]];
    surface(g, m, [row(y + height / 2), row(y - height / 2)]);
}

const landing = 0.642;

function side(g: Group, m: Finishes, c: Carbody, s: number, opens: boolean) {
    const x = c.width / 2;
    const old = c.id === 'boeing';
    const red = c.id === 'breda';
    const { bottom: stripe, top: belt } = c.band;
    const low = old ? 0.546 : stripe;
    const sideAt = (d: number, relief = 0) => s * (sideWidth(c, d) + relief);

    function panel(target: Group, material: Material, from: number, to: number, bottom: number, top: number, inset = 0, thick = 0.056) {
        const taper = sideAt(from) - sideAt(to);
        const mid = (from + to) / 2;
        const piece = block(target, material, [sideAt(mid, -inset - thick / 2), (bottom + top) / 2, -mid],
            [thick, top - bottom, Math.hypot(taper, to - from)]);
        piece.rotation.y = Math.atan2(taper, to - from);
    }
    // A rounded inlay needs a curve in the plane of the door. Rounding
    // a thin box instead limits its corner radius to half its thickness.
    function inlay(target: Group, material: Material, mid: number, width: number, bottom: number, top: number, radius: number, rise: number) {
        const rows: XYZ[][] = [];
        for (const end of sides) {
            const centre = end < 0 ? bottom + radius : top - radius;
            for (let j = 0; j <= 4; j++) {
                const a = Math.PI * (j / 4 - (end < 0 ? 1 : 0)) / 2;
                const y = centre + Math.sin(a) * radius;
                const span = width / 2 - radius * (1 - Math.cos(a));
                rows.push(sides.map(sign => {
                    const d = mid + sign * span;
                    return [sideAt(d, rise), y, -d];
                }));
            }
        }
        surface(target, material, rows);
    }
    function livery(target: Group, a: number, b: number, inset: number) {
        if (old) {
            panel(target, m.skin, a, b, low, stripe, inset);
            panel(target, m.belt, a, b, stripe, 1.191, inset);
            panel(target, m.stripe, a, b, 1.191, 1.235, inset);
            panel(target, m.belt, a, b, 1.235, belt, inset);
        } else {
            panel(target, m.belt, a, b, low, belt, inset);
        }
    }
    function door(d: number, width: number, leaves: number, split = false) {
        const edge = width / 2;
        const clearance = doorClearance(c, d !== c.inner);
        const glassTop = c.lintel - (old ? 0.041 : 0.115);
        panel(g, m.seal, d - edge, d + edge, c.lintel - 0.029, c.lintel + 0.024, 0.062);
        if (opens) {
            // Street stops use the lowered steps. Run each tread from
            // the curved sill to the straight edge of the high floor.
            const levels = [0.297, 0.486, 0.675, c.floor];
            for (const [index, height] of levels.entries()) {
                const line = (t: number, y: number, lip = 0): XYZ[] => [d - edge, d + edge].map(depth => {
                    const outer = sideWidth(c, depth) - 0.015;
                    return [s * (outer + (landing - outer) * t / 3 - lip), y, -depth];
                });
                const base = levels[index - 1] ?? 0.25;
                surface(g, m.iron, [line(index, base), line(index, height)]);
                surface(g, m.rail, [line(index, height + 0.002), line(index, height + 0.002, 0.031)]);
                if (index < 3) surface(g, m.rubber, [line(index, height, 0.031), line(index + 1, height)]);
            }
        } else {
            panel(g, m.seal, d - edge, d + edge, 0.255, 0.3, 0.062);
        }
        panel(g, m.steel, d - edge, d + edge, 0.228, 0.285, 0.009);
        panel(g, m.rail, d - edge, d + edge, 0.278, 0.297, 0);
        for (let i = 0; i < leaves; i++) {
            const unit = (width - 0.058) / leaves;
            const mid = d + (i - (leaves - 1) / 2) * unit;
            const a = mid - unit / 2 + 0.012, b = mid + unit / 2 - 0.012;
            const rim = red ? 0.021 : 0.008;
            // A single leaf parks along the windows behind its cab.
            // The forward pair on the Boeing must clear its tapered cheek.
            const travel = (i ? -1 : 1) * (unit - 0.018);
            const leaf = opens ? doorLeaf(g, s * clearance, travel) : g;
            panel(leaf, m.seal, a - 0.012, b + 0.012, 0.297, c.lintel, rim + 0.061, 0.012);
            panel(leaf, m.liner, a, b, 0.302, c.lintel - 0.017, rim + 0.073, 0.009);
            panel(leaf, m.steel, a, b, c.floor, 1.096, rim + 0.082, 0.005);
            panel(leaf, m.skin, a, b, 0.3, low, rim);
            livery(leaf, a, b, rim);
            panel(leaf, m.skin, a, b, belt, c.lintel - 0.028, rim);
            const pane = (bottom: number, top: number) => {
                const w = old ? 0.366 : red ? b - a - 0.164 : 0.383;
                const r = old ? 0.099 : red ? 0.082 : 0.017;
                inlay(leaf, m.seal, mid, w + 0.054, bottom, top, r + 0.027, 0.005);
                inlay(leaf, m.mask, mid, w, bottom + 0.027, top - 0.027, r, 0.01);
                inlay(leaf, m.glass, mid, w, bottom + 0.027, top - 0.027, r, 0.016);
                inlay(leaf, m.seal, mid, w + 0.054, bottom, top, r + 0.027, -rim - 0.091);
                inlay(leaf, m.iron, mid, w, bottom + 0.027, top - 0.027, r, -rim - 0.096);
            };
            if (split) pane(0.837, 1.544);
            pane(old || red ? 1.638 : 1.152, glassTop);
            panel(leaf, m.steel, a, b, 1.572, 1.608, rim + 0.097, 0.028);
            if (old) {
                const latch = mid + (i ? 1 : -1) * (unit / 2 - 0.05);
                block(leaf, m.seal, [sideAt(latch, 0.053), 1.565, -latch], [0.127, 0.108, 0.068], 0.019);
            }
        }
        for (const edgeSign of sides) {
            const seam = d + edgeSign * (edge - 0.019);
            panel(g, m.seal, seam - 0.019, seam + 0.019, 0.29, c.lintel, 0);
            if (opens) {
                const wall = sideWidth(c, seam) - 0.026;
                block(g, m.iron, [s * (wall + landing) / 2, 0.55, -seam],
                    [wall - landing, 0.62, 0.035]);
                const z = -seam + edgeSign * 0.041;
                trim(g, m.rail, 0.021, [[s * 0.742, 0.667, z], [s * 0.742, 1.812, z],
                    [s * 0.961, 2.21, z], [s * 1.059, 2.938, z]]);
                trim(g, m.rail, 0.019, [[s * 0.742, 1.679, z], [s * 0.823, 1.65, z],
                    [s * (wall - 0.136), 1.335, z], [s * (wall - 0.096), 1.315, -seam]]);
            }
        }
        if (!old) {
            const top = c.lintel + 0.063;
            block(g, m.iron, [s * (x + 0.036), top, -d], [0.072, 0.067, width]);
            block(g, m.amber, [s * (x + 0.084), top, -d], [0.027, 0.044, 0.132]);
        }
    }
    function bay(a: number, b: number, count: number) {
        if (b <= a) return;
        livery(g, a, b, 0);
        const edge = old ? 0.12 : red ? 0.094 : 0.036;
        const left = a + edge, right = b - edge;
        const bottom = c.sill + 0.032;
        const top = c.lintel - 0.022;
        panel(g, m.skin, a, b, belt, bottom);
        panel(g, m.skin, a, b, top, c.lintel + 0.024);
        panel(g, m.skin, a, left, bottom, top);
        panel(g, m.skin, right, b, bottom, top);
        panel(g, m.seal, left, right, bottom, bottom + 0.058, 0.003);
        panel(g, m.seal, left, right, top - 0.056, top, 0.003);
        inlay(g, m.glass, (left + right) / 2, right - left - 0.048, bottom + 0.03, top - 0.03, 0.04, -0.012);
        for (let i = 0; i <= count; i++) {
            const d = left + (right - left) * i / count;
            const w = i === count || !i ? 0.041 : old ? 0.033 : 0.049;
            panel(g, m.seal, d - w, d + w, bottom, top, -0.01, 0.091);
            if (red) panel(g, m.steel, d - 0.012, d + 0.012, bottom, top, -0.014, 0.013);
        }
        if ((old || red) && count > 1) panel(g, m.seal, left, right, top - 0.318, top - 0.286, 0.002, 0.039);
        if (count > 1) {
            const d = b - 0.885;
            placard(g, m.worm, s * (x + 0.009), old ? 1.209 : red ? 1.285 : 1.294, d, old ? 0.729 : 0.598, old ? 0.368 : 0.254);
            if (old) {
                placard(g, m.sideNumber, s * (x + 0.016), 2.991, b - 0.396, 0.458, 0.118);
            } else {
                placard(g, m.sign, s * (x - 0.006), top - 0.193, a + 0.92, 1.293, 0.224);
                placard(g, m.sideNumber, s * (x + 0.016), c.lintel + 0.184, b - 0.287, 0.352, 0.105);
            }
            for (const z of [a + 0.19, b - 0.19]) {
                block(g, m.amber, [s * (x + 0.016), low + 0.073, -z], [0.02, 0.044, 0.097]);
            }
        }
    }
    // When facing out of either cab, the right side opens at a street
    // stop. The Boeing has glazing in place of the left door. Breda put
    // a single leaf there and kept two on the other side of the same cab.
    const entry = s > 0 ? c.rightDoor : c.leftDoor;
    const shoulder = c.cab - c.rightDoor - 0.06;
    const end = c.cab - entry - 0.06;
    const innerStart = c.inner - c.door / 2, innerEnd = c.inner + c.door / 2;
    const bayEnd = entry ? end : shoulder;
    if (opens) {
        for (const [a, b] of [[c.gap, innerStart], [innerEnd, end], [c.cab - 0.06, c.cab]]) {
            const outer = sideWidth(c, b) - 0.075;
            block(g, m.rubber, [s * (landing + outer) / 2, c.floor - 0.073, -(a + b) / 2],
                [outer - landing, 0.146, b - a]);
        }
    }
    bay(c.gap, innerStart, 1);
    door(c.inner, c.door, 2);
    bay(innerEnd, bayEnd, 3);
    if (entry) {
        door(end + entry / 2, entry, entry > 1.1 ? 2 : 1, old || (red && s > 0));
        panel(g, m.skin, c.cab - 0.06, c.cab, belt, c.lintel + 0.024);
        livery(g, c.cab - 0.06, c.cab, 0);
    } else {
        bay(shoulder, c.cab, 1);
    }
    const skirt = old || red ? m.skirt : m.skin;
    for (const [a, b] of [[1.44, innerStart], [innerEnd, c.truck - 1.341], [c.truck + 1.326, end]]) {
        if (b <= a) continue;
        panel(g, skirt, a, b, 0.233, low, 0.048, 0.085);
        panel(g, m.iron, a, b, 0.23, 0.259, 0.036);
        for (let d = a + 0.83; d < b; d += 0.98) panel(g, m.iron, d, d + 0.012, 0.245, low, 0.042);
    }
    panel(g, m.skin, c.gap, shoulder, c.lintel + 0.024, 3.119);
    panel(g, m.skin, shoulder, c.cab, c.lintel + 0.024, 3.119);
    for (let d = c.gap + 0.074; d < c.cab; d += 1.978) {
        panel(g, m.steel, d, d + 0.012, c.lintel + 0.05, 3.103, -0.002, 0.01);
    }
}

function interior(g: Group, m: Finishes, c: Carbody, curb: number) {
    const depth = c.cab - c.gap;
    const clear = 2 * sideWidth(c, c.cab) - 0.151;
    const d = (c.cab + c.gap) / 2;
    const aisle = landing + clear / 2;
    block(g, m.rubber, [curb * (landing - aisle / 2), c.floor - 0.073, -d], [aisle, 0.146, depth]);
    block(g, m.liner, [0, 2.984, -d], [clear, 0.122, depth]);
    for (const s of sides) {
        block(g, m.tube, [s * 0.71, 2.919, -d], [0.19, 0.023, depth - 0.162]);
        trim(g, m.steel, 0.022, [[s * 0.584, 2.769, -c.gap], [s * 0.584, 2.769, -c.cab]]);
        const far = c.cab - (s > 0 ? c.rightDoor : c.leftDoor) - 0.257;
        for (const z of [c.inner - 0.8, c.inner + 0.8, far]) {
            trim(g, m.rail, 0.022, [[s * 0.78, c.floor, -z], [s * 0.78, 2.584, -z],
                [s * 0.747, 2.709, -z], [s * 0.58, 2.769, -z]]);
        }
        if (c.id === 'siemens') {
            block(g, m.iron, [s * 0.979, 1.038, -6.202], [0.341, 0.39, 3.935]);
            block(g, m.seats, [s * 0.855, 1.255, -6.202], [0.548, 0.119, 3.967]);
            block(g, m.seats, [s * 1.132, 1.534, -6.202], [0.131, 0.535, 3.967]);
        } else {
            for (let i = 0; i < 5; i++) {
                const z = -4.697 - i * 0.812;
                block(g, m.iron, [s * 0.861, 1.038, z], [0.161, 0.39, 0.195]);
                block(g, m.seats, [s * 0.855, 1.255, z], [0.787, 0.119, 0.488]);
                block(g, m.seats, [s * 0.855, 1.534, z + 0.19], [0.787, 0.535, 0.101]);
                block(g, m.steel, [s * 0.849, 1.801, z + 0.19], [0.704, 0.043, 0.066]);
            }
        }
    }
}

export function saloon(g: Group, m: Finishes, c: Carbody, curb: number) {
    for (const s of sides) side(g, m, c, s, s === curb);
    interior(g, m, c, curb);
    // End walls travel with the coach and conceal the clearance between
    // its flat sides and the circular turntable when seen obliquely.
    const half = c.width / 2 - 0.013;
    for (const s of sides) {
        block(g, m.rubber, [s * (half + 0.696) / 2, 1.935, -c.gap - 0.011],
            [half - 0.696, 2.372, 0.036]);
        block(g, m.rubber, [s * (half - 0.056), 2.141, -c.gap - 0.31], [0.02, 1.461, 0.584]);
    }
    block(g, m.seal, [0, 3.126, -c.gap - 0.043], [c.width - 0.154, 0.167, 0.121]);
    block(g, m.iron, [-curb * 0.14, 0.601, -4.977], [1.46, 0.271, 7.971]);
    block(g, m.rubber, [-curb * 0.17, 0.406, -4.378], [1.84, 0.212, 2.252]);
}
