import { firedNumber } from './eighth-marker.ts';
import { indSquare as pitch, type Column, type WallContext, type WallSubject } from './geometry.ts';

export interface SquarePlaques {
    badge: string;
    plaques: readonly {
        at: Column | 'center';
        repair?: { missing: readonly number[]; above: number; color: string };
    }[];
}

// A short name can sit between the stripe and the tablet, or beside
// it. Keep a shorter edit on the joints inside the original run.
export function squarePlaques(
    { sign, bounds }: WallSubject, { badge, plaques }: SquarePlaques, foot: (x: number) => number,
) {
    const span = badge.length;
    const across = sign.width / pitch;
    const positions = plaques.map(({ at, repair }) => {
        const column = at === 'center' ? Math.round((across - span) / 2)
            : 'before' in at ? -at.before - span : Math.ceil(across - 1e-6) + at.after;
        const left = sign.x + column * pitch;
        return { left, column, top: foot(left) + pitch, repair };
    });
    // At Vandam, cool white tiles replace three letters and the
    // course above them. Relettering hides the lower row of repairs.
    const patches = positions.flatMap(({ column, top, repair }) => {
        if (!repair) return [];
        const row = Math.round((top - sign.y) / pitch);
        const stock = { color: repair.color, surface: 'satin' } as const;
        return repair.missing.map(i => ({ at: column + i, first: row - repair.above, last: row, stock }));
    });
    const starts = positions.map(p => p.left);
    const left = Math.min(...starts);
    const right = Math.max(...starts) + span * pitch;
    return {
        left, right,
        margin: {
            left: bounds.x - left + pitch,
            right: right + pitch - bounds.x - bounds.width,
        },
        replacement: patches.length ? (x: number, y: number) =>
            patches.find(p => p.at === x && y >= p.first && y <= p.last)?.stock : undefined,
        draw(context: WallContext) {
            const text = context.badge || badge;
            const offset = Math.floor((span - text.length) / 2);
            for (const { left, top, repair } of positions) {
                const center = left + (offset + text.length / 2) * pitch;
                firedNumber(context, text, center, top, 'indCrosstownCaption', context.badge ? undefined : repair?.missing);
            }
        },
    };
}
