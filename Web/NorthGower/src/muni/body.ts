import type { Group, Material } from 'three';
import { block, sides, surface, trim, type XYZ } from '../car/parts.ts';
import { type Carbody, sideWidth } from './dimensions.ts';
import type { Finishes } from './finish.ts';

// Draw outward-facing lettering on each side with the same reading order.
export function placard(g: Group, m: Material, x: number, y: number, d: number, width: number, height: number) {
    const span = Math.sign(x) * width / 2;
    const row = (v: number): XYZ[] => [[x, v, -d + span], [x, v, -d - span]];
    surface(g, m, [row(y + height / 2), row(y - height / 2)]);
}

function side(g: Group, m: Finishes, c: Carbody, s: number) {
    const x = c.width / 2;
    const old = c.id === 'boeing';
    const red = c.id === 'breda';
    const { bottom: stripe, top: belt } = c.band;
    const low = old ? 0.546 : stripe;
    const sideAt = (d: number, relief = 0) => s * (sideWidth(c, d) + relief);

    function panel(material: Material, from: number, to: number, bottom: number, top: number, inset = 0, thick = 0.056) {
        const taper = sideAt(from) - sideAt(to);
        const mid = (from + to) / 2;
        const piece = block(g, material, [sideAt(mid, -inset - thick / 2), (bottom + top) / 2, -mid],
            [thick, top - bottom, Math.hypot(taper, to - from)]);
        piece.rotation.y = Math.atan2(taper, to - from);
    }
    // A rounded inlay needs a curve in the plane of the door. Rounding
    // a thin box instead limits its corner radius to half its thickness.
    function inlay(material: Material, mid: number, width: number, bottom: number, top: number, radius: number, rise: number) {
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
        surface(g, material, rows);
    }
    function livery(a: number, b: number, inset: number) {
        if (old) {
            panel(m.skin, a, b, low, stripe, inset);
            panel(m.belt, a, b, stripe, 1.191, inset);
            panel(m.stripe, a, b, 1.191, 1.235, inset);
            panel(m.belt, a, b, 1.235, belt, inset);
        } else {
            panel(m.belt, a, b, low, belt, inset);
        }
    }
    function door(d: number, width: number, leaves: number, split = false) {
        const edge = width / 2;
        const glassTop = c.lintel - (old ? 0.041 : 0.115);
        panel(m.seal, d - edge, d + edge, 0.255, c.lintel + 0.024, 0.062);
        panel(m.steel, d - edge, d + edge, 0.228, 0.285, 0.009);
        panel(m.rail, d - edge, d + edge, 0.278, 0.297, 0);
        for (let i = 0; i < leaves; i++) {
            const unit = (width - 0.058) / leaves;
            const mid = d + (i - (leaves - 1) / 2) * unit;
            const a = mid - unit / 2 + 0.012, b = mid + unit / 2 - 0.012;
            const rim = red ? 0.021 : 0.008;
            panel(m.skin, a, b, 0.3, low, rim);
            livery(a, b, rim);
            panel(m.skin, a, b, belt, c.lintel - 0.028, rim);
            const pane = (bottom: number, top: number) => {
                const w = old ? 0.366 : red ? b - a - 0.164 : 0.383;
                const r = old ? 0.099 : red ? 0.082 : 0.017;
                inlay(m.seal, mid, w + 0.054, bottom, top, r + 0.027, 0.005);
                inlay(m.mask, mid, w, bottom + 0.027, top - 0.027, r, 0.01);
                inlay(m.glass, mid, w, bottom + 0.027, top - 0.027, r, 0.016);
            };
            if (split) pane(0.837, 1.544);
            pane(old || red ? 1.638 : 1.152, glassTop);
            if (old) {
                const latch = mid + (i ? 1 : -1) * (unit / 2 - 0.05);
                block(g, m.seal, [sideAt(latch, 0.053), 1.565, -latch], [0.127, 0.108, 0.068], 0.019);
            }
        }
        for (const edgeSign of sides) {
            const seam = d + edgeSign * (edge - 0.019);
            panel(m.seal, seam - 0.019, seam + 0.019, 0.29, c.lintel, 0);
        }
        if (!old) {
            const top = c.lintel + 0.063;
            block(g, m.iron, [s * (x + 0.036), top, -d], [0.072, 0.067, width]);
            block(g, m.amber, [s * (x + 0.084), top, -d], [0.027, 0.044, 0.132]);
        }
    }
    function bay(a: number, b: number, count: number) {
        if (b <= a) return;
        livery(a, b, 0);
        const edge = old ? 0.12 : red ? 0.094 : 0.036;
        const left = a + edge, right = b - edge;
        const bottom = c.sill + 0.032;
        const top = c.lintel - 0.022;
        panel(m.skin, a, b, belt, bottom);
        panel(m.skin, a, b, top, c.lintel + 0.024);
        panel(m.skin, a, left, bottom, top);
        panel(m.skin, right, b, bottom, top);
        panel(m.seal, left, right, bottom, bottom + 0.058, 0.003);
        panel(m.seal, left, right, top - 0.056, top, 0.003);
        inlay(m.glass, (left + right) / 2, right - left - 0.048, bottom + 0.03, top - 0.03, 0.04, -0.012);
        for (let i = 0; i <= count; i++) {
            const d = left + (right - left) * i / count;
            const w = i === count || !i ? 0.041 : old ? 0.033 : 0.049;
            panel(m.seal, d - w, d + w, bottom, top, -0.01, 0.091);
            if (red) panel(m.steel, d - 0.012, d + 0.012, bottom, top, -0.014, 0.013);
        }
        if ((old || red) && count > 1) panel(m.seal, left, right, top - 0.318, top - 0.286, 0.002, 0.039);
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
    bay(c.gap, innerStart, 1);
    door(c.inner, c.door, 2);
    bay(innerEnd, bayEnd, 3);
    if (entry) {
        door(end + entry / 2, entry, entry > 1.1 ? 2 : 1, old || (red && s > 0));
        panel(m.skin, c.cab - 0.06, c.cab, belt, c.lintel + 0.024);
        livery(c.cab - 0.06, c.cab, 0);
    } else {
        bay(shoulder, c.cab, 1);
    }
    const skirt = old || red ? m.skirt : m.skin;
    for (const [a, b] of [[1.44, innerStart], [innerEnd, c.truck - 1.341], [c.truck + 1.326, end]]) {
        if (b <= a) continue;
        panel(skirt, a, b, 0.233, low, 0.048, 0.085);
        panel(m.iron, a, b, 0.23, 0.259, 0.036);
        for (let d = a + 0.83; d < b; d += 0.98) panel(m.iron, d, d + 0.012, 0.245, low, 0.042);
    }
    panel(m.skin, c.gap, shoulder, c.lintel + 0.024, 3.119);
    panel(m.skin, shoulder, c.cab, c.lintel + 0.024, 3.119);
    for (let d = c.gap + 0.074; d < c.cab; d += 1.978) {
        panel(m.steel, d, d + 0.012, c.lintel + 0.05, 3.103, -0.002, 0.01);
    }
}

function interior(g: Group, m: Finishes, c: Carbody) {
    const depth = c.cab - c.gap;
    const clear = 2 * sideWidth(c, c.cab) - 0.151;
    const d = (c.cab + c.gap) / 2;
    block(g, m.rubber, [0, c.floor - 0.073, -d], [clear, 0.146, depth]);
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
            block(g, m.seats, [s * 0.855, 1.255, -6.202], [0.548, 0.119, 3.967]);
            block(g, m.seats, [s * 1.132, 1.534, -6.202], [0.131, 0.535, 3.967]);
        } else {
            for (let i = 0; i < 5; i++) {
                const z = -4.697 - i * 0.812;
                block(g, m.seats, [s * 0.855, 1.255, z], [0.787, 0.119, 0.488]);
                block(g, m.seats, [s * 0.855, 1.534, z + 0.19], [0.787, 0.535, 0.101]);
                block(g, m.steel, [s * 0.849, 1.801, z + 0.19], [0.704, 0.043, 0.066]);
            }
        }
    }
}

export function saloon(g: Group, m: Finishes, c: Carbody) {
    for (const s of sides) side(g, m, c, s);
    interior(g, m, c);
    // End walls travel with the coach and conceal the clearance between
    // its flat sides and the circular turntable when seen obliquely.
    const half = c.width / 2 - 0.013;
    for (const s of sides) {
        block(g, m.rubber, [s * (half + 0.696) / 2, 1.935, -c.gap - 0.011],
            [half - 0.696, 2.372, 0.036]);
        block(g, m.rubber, [s * (half - 0.056), 2.141, -c.gap - 0.31], [0.02, 1.461, 0.584]);
    }
    block(g, m.seal, [0, 3.126, -c.gap - 0.043], [c.width - 0.154, 0.167, 0.121]);
    block(g, m.iron, [0, 0.601, -4.977], [1.77, 0.271, 7.971]);
    block(g, m.rubber, [0, 0.406, -4.378], [2.21, 0.212, 2.252]);
}
