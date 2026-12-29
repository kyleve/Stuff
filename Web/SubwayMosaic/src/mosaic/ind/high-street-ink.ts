import { rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { crosstownInk } from './crosstown-ink.ts';
import { curve } from './print-curves.ts';

// The tips of the stems turn outward over a short arc. Most of
// the shaft below each flare is straight, even on the two Hs.
// https://commons.wikimedia.org/wiki/File:IND_High_Street_Tile_Caption.jpg
function stem(x: number, top = .089, foot = .913): Polygon {
    const corner = (side: number, base: number, down: number) =>
        curve([x + side * .106, base], [x + side * .09, base + .02 * down],
            [x + side * .086, base + .046 * down], [x + side * .086, base + .08 * down]);
    return [
        ...corner(1, top, 1), ...corner(1, foot, -1).reverse(),
        ...corner(-1, foot, -1), ...corner(-1, top, 1).reverse(),
    ];
}

// The G opens on a diagonal. Its short crossbar stops just inside
// the counter instead of reaching the center of the tile.
// https://commons.wikimedia.org/wiki/File:High_Street_Brooklyn_Bridge_Station_014.jpg
function arc(rx: number, ry: number, end: number): Polygon {
    return Array.from({ length: 41 }, (_, i): Point => {
        const a = (46 + (end - 46) * i / 40) * Math.PI / 180;
        return [.506 + rx * Math.cos(a), .501 - ry * Math.sin(a)];
    });
}

export function highStreetInk(key: string): Polygon[] | undefined {
    switch (key) {
        case 'H': return [stem(.238), stem(.778), rectangle(.301, .411, .411, .169)];
        case 'I': return [stem(.51, .082)];
        case 'G': {
            const outer = arc(.421, .431, 344);
            const inner = arc(.251, .265, 331);
            const bar: Polygon = [
                [.611, .482], ...curve([.927, .482], [.928, .546], [.917, .606], [.9, .651]),
                [.646, .649], [.61, .663],
            ];
            return [[...outer, ...inner.reverse()], bar];
        }
        default: return crosstownInk(key);
    }
}
