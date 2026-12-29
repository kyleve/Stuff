import { rectangle, type Point } from '../../rendering/geometry.ts';
import { curve } from '../ind/print-curves.ts';
import { indSquare as pitch, type WallContext } from './geometry.ts';

export const trainPost = 2.56;
export type ChambersBay = 'lights' | 'step' | 'ten';

// A marker hangs at an angle off a crossbeam in the 1998 view.
// Project the numeral onto the same small leaning plate as its bolts.
// https://www.nycsubway.org/perl/show?747
function tenCars({ sign, tile, fired }: WallContext) {
    const x = sign.x - 5.84 * pitch, y = sign.y - 7.55 * pitch;
    const point = (u: number, v: number): Point => [x + (u - .18 * v) * pitch, y + (.18 * u + v) * pitch];
    tile([point(-.12, -3.45), point(.12, -3.45), point(.12, 0), point(-.12, 0)], '#100d1b', .75, 'plaster');
    const half = [
        ...curve([.62, .124], [.791, .124], [.88, .227], [.88, .5]),
        ...curve([.88, .5], [.88, .773], [.791, .876], [.62, .876]),
        ...curve([.62, .788], [.739, .788], [.766, .721], [.766, .5]),
        ...curve([.766, .5], [.766, .279], [.739, .212], [.62, .212]),
    ];
    const plate = [point(-.85, -.92), point(.85, -.92), point(.85, .92), point(-.85, .92)];
    fired(plate, '#f3f0f2', [{
        color: '#09070f', marks: [
            rectangle(.163, .124, .114, .752), half, half.map(([u, v]) => [1.24 - u, 1 - v]),
            rectangle(.462, .016, .076, .064), rectangle(.462, .92, .076, .064),
        ],
    }], .89);
}

export function chambersBays(context: WallContext, bottom: number, bay: ChambersBay) {
    const { sign, tile, crop } = context;
    // Leave at least five squares between names for the metal
    // cover and its returns. A longer edit can use the whole bay,
    // or several bays, without cutting through a post.
    const width = sign.width / pitch;
    const columns = width <= 9 + 1e-6 ? 14 : 42 * Math.ceil((width + 5) / 42);
    const post = bay === 'ten' ? -2.78 : width + (bay === 'lights' ? 3.35 : trainPost);
    const period = Math.max(columns, 42) * pitch;
    const start = sign.x + post * pitch;
    const top = sign.y - 12 * pitch;
    const first = Math.floor((crop.x - start - .5 * pitch) / period);
    for (let i = first; start + i * period - .5 * pitch < crop.x + crop.width; i++) {
        const x = start + i * period;
        const strip = (offset: number, w: number, color: string, surface: 'steel' | 'plaster' = 'plaster') =>
            tile(rectangle(x + offset * pitch, top, w * pitch, bottom - top), color, .16, surface);
        // The two intermediate joints are only visible between
        // ordinary captions. They disappear behind wider ones.
        if (columns === 14) {
            const seam = bay === 'ten' ? 11.5 : 24.5;
            strip(seam - post - .042, .084, '#423a3a');
            strip(seam - post + 14.966, .068, '#453a35');
        }
        strip(-.401, .802, '#827f74');
        strip(-.377, .744, '#a49c9a', 'steel');
        strip(-.3, .612, bay === 'step' ? '#d1cccb' : '#d0c9c3', 'steel');
        strip(-.311, .052, '#e6ddd4', 'steel');
    }
    if (bay === 'ten') tenCars(context);
    return { columns, preceding: bay === 'lights' && columns === 14 ? chambersLeft(context) : undefined };
}

// On the left copy, just above the opening, the H has its bar below
// center instead of above. Turn that one tile only while the initials
// still occupy the first two squares. Other names repeat normally.
// https://commons.wikimedia.org/wiki/File:Chambers_Street_Station_003.jpg
function chambersLeft({ caption }: WallContext) {
    if (!caption || caption.keys[0] !== 'C' || caption.keys[1] !== 'H' || caption.squares.length !== caption.keys.length) return;
    const squares = [...caption.squares];
    if (!squares[1]) return;
    squares[1] = squares[1].map(stroke => stroke.map(([x, y]) => [1 - x, 1 - y]));
    return squares;
}
