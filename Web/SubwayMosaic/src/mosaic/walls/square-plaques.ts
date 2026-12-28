import { rectangle } from '../../rendering/geometry.ts';
import { captionInk } from '../caption.ts';
import type { Column, WallContext, WallSubject } from './geometry.ts';

export interface SquarePlaques {
    badge: string;
    plaques: readonly {
        at: Column | 'center';
        missing?: readonly number[];
    }[];
}

// A short name can sit between the stripe and the tablet, or beside
// it. Keep every square on the wall joints, including on the larger
// passage grid. A shorter edit stays inside the original run.
export function squarePlaques(
    { sign, bounds }: WallSubject, { badge, plaques }: SquarePlaques, foot: (x: number) => number, pitch: number,
) {
    const span = badge.length;
    const across = sign.width / pitch;
    const positions = plaques.map(({ at, missing }) => {
        const column = at === 'center' ? Math.round((across - span) / 2)
            : 'before' in at ? -at.before - span : Math.ceil(across - 1e-6) + at.after;
        const left = sign.x + column * pitch;
        return { left, top: foot(left) + pitch, missing };
    });
    const starts = positions.map(p => p.left);
    return {
        margin: {
            left: bounds.x - Math.min(...starts) + pitch,
            right: Math.max(...starts) + (span + 1) * pitch - bounds.x - bounds.width,
        },
        draw({ badge: edit, fired }: WallContext) {
            const text = edit || badge;
            const offset = Math.floor((span - text.length) / 2);
            const ink = Array.from(text, key => captionInk(key, { style: 'ind', tablet: 'indCrosstownCaption' }));
            for (const { left, top, missing } of positions) {
                ink.forEach((marks, i) => {
                    if (!edit && missing?.includes(i)) return;
                    const x = left + (i + offset) * pitch;
                    fired(rectangle(x, top, pitch, pitch), '#100e10', [{ marks, color: '#ede7cf' }]);
                });
            }
        },
    };
}
