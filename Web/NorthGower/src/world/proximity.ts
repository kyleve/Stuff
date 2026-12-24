import type { Point } from './roads.ts';

// Index each fixed obstacle in every cell its clearance reaches. A test
// point then needs one lookup, even at the corner of four cells.
export function proximity<T extends Point>(items: T[], reach: (item: T) => number) {
    const cells = new Map<string, T[]>();
    const cell = (value: number) => Math.floor(value / 32);
    for (const item of items) {
        const radius = reach(item);
        for (let x = cell(item.x - radius); x <= cell(item.x + radius); x++) {
            for (let z = cell(item.z - radius); z <= cell(item.z + radius); z++) {
                const key = x + ',' + z;
                const entries = cells.get(key) ?? [];
                entries.push(item);
                cells.set(key, entries);
            }
        }
    }
    return (p: Point): readonly T[] => cells.get(cell(p.x) + ',' + cell(p.z)) ?? [];
}
