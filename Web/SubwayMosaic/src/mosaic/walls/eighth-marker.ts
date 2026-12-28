import { rectangle } from '../../rendering/geometry.ts';
import { captionInk } from '../caption.ts';
import { eighthWalls, type EighthWall } from './eighth-catalog.ts';
import { indSquare as pitch, type WallContext } from './geometry.ts';

export function marker(context: WallContext, id: EighthWall, center: number, top: number) {
    firedNumber(context, context.badge || eighthWalls[id].badge, center, top);
}

// Keep the neighbors on the same wall joints through a crop or text
// edit. A suffix may share one square and a space may occupy a whole one.
// The neighboring ink and ground follow the palette, but only the central
// inscription is paintable and belongs in the transparent export.
export function repeatCaption({ sign, crop, caption, fired }: WallContext, columns: number) {
    if (!caption || caption.squares.length >= columns) return;
    const step = columns * pitch;
    const first = Math.ceil((crop.x - sign.x - sign.width) / step);
    for (let i = first; sign.x + i * step < crop.x + crop.width; i++) {
        if (!i) continue;
        caption.squares.forEach((marks, col) => {
            const x = sign.x + i * step + col * pitch;
            fired(rectangle(x, sign.y, pitch, pitch), caption.field, marks, caption.ink);
        });
    }
}

export function firedNumber(
    { fired }: WallContext, text: string, center: number, top: number,
    tablet: 'indNumber' | 'indPennNumber' | 'indCrosstownCaption' = 'indNumber',
) {
    const left = center - text.length * pitch / 2;
    Array.from(text).forEach((key, i) => {
        const x = left + i * pitch;
        fired(rectangle(x, top, pitch, pitch), '#100e10', captionInk(key, { style: 'ind', tablet }), '#ede7cf');
    });
}
