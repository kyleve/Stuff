import { rectangle } from '../../rendering/geometry.ts';
import { captionInk } from '../caption.ts';
import { eighthWalls, type EighthWall } from './eighth-catalog.ts';
import { indSquare as pitch, type WallContext } from './geometry.ts';

export function marker({ fired, badge }: WallContext, id: EighthWall, center: number, top: number) {
    const text = badge || eighthWalls[id].badge;
    const left = center - text.length * pitch / 2;
    Array.from(text).forEach((key, i) => {
        const x = left + i * pitch;
        fired(rectangle(x, top, pitch, pitch), '#100e10', captionInk(key, { style: 'ind' }), '#ede7cf');
    });
}
