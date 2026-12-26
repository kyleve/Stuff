import bridges from './data/bridges.json' with { type: 'json' };
import type { Point } from './roads.ts';
import { proximity } from './proximity.ts';

export { bridges };
export type Bridge = typeof bridges[number];

const nearby = proximity(bridges, b =>
    Math.hypot(b.length / 2 + Math.max(b.approach, b.exit), Math.max(b.left, b.right)) + 2);

export function deckHeight(b: Bridge, across: number, along: number) {
    const t = 0.5 + along / b.length;
    return b.start + t * (b.end - b.start) + 0.09 * Math.sin(t * Math.PI) - 0.013 * Math.abs(across);
}

// On Fourth Line the creek cuts diagonally beneath the road. The
// driveway on the northeast bank needs the opening before the left rail begins.
export function railRange(b: Bridge, side: number) {
    const half = b.length / 2;
    return {
        start: -half + (side < 0 ? b.leftInset ?? 0 : 0),
        end: half - (side > 0 ? b.rightInset ?? 0 : 0),
    };
}

// Carry the barrier out past the abutment. It flares away from the
// roadway to leave room for the walking surface at the ends.
export function railOffset(b: Bridge, side: number, along: number) {
    const edge = side < 0 ? b.left : b.right;
    const { start, end } = railRange(b, side);
    const past = Math.max(0, start - along, along - end);
    return side * (edge - 0.19 + past * 0.09);
}

export function crossingAt(p: Point) {
    for (const b of nearby(p)) {
        const x = p.x - b.x, z = p.z - b.z;
        const cos = Math.cos(b.heading), sin = Math.sin(b.heading);
        const along = x * sin - z * cos;
        const past = Math.abs(along) - b.length / 2;
        if (past > (along < 0 ? b.approach : b.exit) + 0.7) continue;
        const across = x * cos + z * sin;
        const side = across < 0 ? -1 : 1;
        const { start, end } = railRange(b, side);
        const barrier = along >= start - b.approach - 0.7 && along <= end + b.exit + 0.7 &&
            Math.abs(across - railOffset(b, side, along)) < 0.97;
        if (barrier || (past <= 0 && across >= -b.left && across <= b.right)) {
            return { bridge: b, across, along, barrier };
        }
    }
}

export function deckAt(p: Point) {
    const hit = crossingAt(p);
    if (!hit) return;
    const { bridge, across, along } = hit;
    if (Math.abs(along) <= bridge.length / 2 && across >= -bridge.left && across <= bridge.right) {
        return deckHeight(bridge, across, along);
    }
}
