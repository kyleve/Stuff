import { deckAt } from './bridges.ts';
import survey from './data/water.json' with { type: 'json' };
import { bearing, distance, mix, type Point } from './roads.ts';

export const waterways = survey.map(({ name, rings }) => {
    const banks = rings.map(ring => ring.map(([x, z, y]) => ({ x, z, y })));
    return { name, banks };
});

export const shore = waterways.flatMap(({ banks }) => banks.flatMap(ring => ring.map((a, i) => {
    const b = ring[(i + 1) % ring.length];
    return { ...mix(a, b, 0.5), a, b, length: distance(a, b), heading: bearing(a, b) };
})));

// Only edges straddling the same latitude can cross a ray cast due
// east. Index these once so each tyre check visits a few local edges.
const bucket = (z: number) => Math.floor(z / 8);
const slices = waterways.map(({ name, banks }) => {
    const rows = new Map<number, { a: Point; b: Point }[]>();
    for (const ring of banks) {
        let a = ring[ring.length - 1];
        for (const b of ring) {
            const end = bucket(Math.max(a.z, b.z));
            for (let i = bucket(Math.min(a.z, b.z)); i <= end; i++) {
                const row = rows.get(i) ?? [];
                row.push({ a, b });
                rows.set(i, row);
            }
            a = b;
        }
    }
    return { rows, name };
});

export function waterwayAt(p: Point) {
    for (const { rows, name } of slices) {
        const edges = rows.get(bucket(p.z));
        if (!edges) continue;
        let inside = false;
        for (const { a, b } of edges) {
            if ((a.z > p.z) === (b.z > p.z)) continue;
            if (p.x < (p.z - a.z) * (b.x - a.x) / (b.z - a.z) + a.x) inside = !inside;
        }
        if (inside) return name;
    }
}

export function openWater(p: Point) {
    // Unnamed tributaries and ponds still have a shoreline.
    return waterwayAt(p) !== undefined && deckAt(p) === undefined;
}
