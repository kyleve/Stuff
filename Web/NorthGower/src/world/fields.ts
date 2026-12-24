import survey from './data/fields.json' with { type: 'json' };
import type { Point } from './roads.ts';

// Degrees clockwise from east. Keep the row axes and their spacing in
// step with the ground texture so the furrows continue into the distance.
export const fields = survey.map(({ crop, direction, rings }) => {
    const angle = direction * Math.PI / 180;
    const code = crop === 'corn' ? 240 : crop === 'soy' ? 180 : crop === 'wheat' ? 120 : 60;
    return { crop, code, direction, dx: Math.cos(angle), dz: Math.sin(angle), rings };
});

type Field = typeof fields[number];

export function fieldRows(field: Field) {
    const { dx, dz, rings, crop } = field;
    const rows: { a: Point; b: Point }[] = [];
    if (crop !== 'corn' && crop !== 'soy') return rows;
    const spacing = crop === 'corn' ? 0.78 : 0.66;
    const point = (u: number, v: number) => ({ x: u * dx - v * dz, z: u * dz + v * dx });
    const crossings = new Map<number, number[]>();
    for (const ring of rings) {
        // Scan in the local coordinates of the field. Each pair of
        // intersections clips a planted row, also around holes and bends.
        const outline = ring.map(([x, z]) => ({ u: x * dx + z * dz, v: z * dx - x * dz }));
        let a = outline[outline.length - 1];
        for (const b of outline) {
            const first = Math.ceil(Math.min(a.v, b.v) / spacing);
            const end = Math.ceil(Math.max(a.v, b.v) / spacing);
            for (let i = first; i < end; i++) {
                const line = crossings.get(i) ?? [];
                line.push(a.u + (b.u - a.u) * (i * spacing - a.v) / (b.v - a.v));
                crossings.set(i, line);
            }
            a = b;
        }
    }
    for (const [index, cuts] of crossings) {
        cuts.sort((a, b) => a - b);
        for (let i = 1; i < cuts.length; i += 2) {
            const v = index * spacing;
            if (cuts[i] - cuts[i - 1] < 0.8) continue;
            rows.push({ a: point(cuts[i - 1], v), b: point(cuts[i], v) });
        }
    }
    return rows;
}
