import bridges from './data/bridges.json' with { type: 'json' };
import type { Point } from './roads.ts';
import { proximity } from './proximity.ts';

export { bridges };
export type Bridge = typeof bridges[number];

const nearby = proximity(bridges, b => Math.hypot(b.length / 2, Math.max(b.left, b.right)) + 1.6);

export function deckHeight(b: Bridge, across: number, along: number) {
    const t = 0.5 + along / b.length;
    return b.start + t * (b.end - b.start) + 0.09 * Math.sin(t * Math.PI) - 0.013 * Math.abs(across);
}

export function crossingAt(p: Point) {
    for (const b of nearby(p)) {
        const x = p.x - b.x, z = p.z - b.z;
        const cos = Math.cos(b.heading), sin = Math.sin(b.heading);
        const along = x * sin - z * cos;
        if (Math.abs(along) > b.length / 2 + 0.8) continue;
        const across = x * cos + z * sin;
        if (across >= -b.left - 0.8 && across <= b.right + 0.8) return { bridge: b, across, along };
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
