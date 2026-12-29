import { rectangle } from '../../rendering/geometry.ts';
import { captionInk } from '../caption.ts';
import { eighthWalls, type EighthWall } from './eighth-catalog.ts';
import { indSquare as pitch, type WallContext } from './geometry.ts';

export function marker(context: WallContext, id: EighthWall, center: number, top: number) {
    firedNumber(context, context.badge || eighthWalls[id].badge, center, top);
}

export function firedNumber(
    { fired }: WallContext, text: string, center: number, top: number,
    tablet: 'indNumber' | 'indPennNumber' | 'indCrosstownCaption' | 'indMuseumNumber' = 'indNumber',
    missing?: readonly number[],
) {
    const left = center - text.length * pitch / 2;
    Array.from(text).forEach((key, i) => {
        if (missing?.includes(i)) return;
        const x = left + i * pitch;
        const marks = captionInk(key, { style: 'ind', tablet });
        fired(rectangle(x, top, pitch, pitch), '#100e10', [{ marks, color: '#ede7cf' }]);
    });
}
