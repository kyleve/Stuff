import { rectangle, type PlaceTile, type Point } from '../../rendering/geometry.ts';
import { rosette, scroll } from '../bleecker.ts';
import { placeLine, typeset } from '../lines.ts';
import { disc, type WallTile } from './geometry.ts';

const { sin, cos, PI } = Math;
const gold = '#dba741', buff = '#e8d5a3', bronze = '#84612d', blue = '#344b61';

// This panel is measured in courses of blue tile. The same ribbons
// wrap both an inscription and the round seal in the following bay.
// https://commons.wikimedia.org/wiki/File:116th_Street_Columbia_University_IRT_004.JPG
// https://commons.wikimedia.org/wiki/File:116th_Street_Columbia_University_IRT_007.JPG
export function universityPlaque(tile: WallTile, badge?: string) {
    tile(rectangle(-4, 0, 8, 7.5), '#494c44', 1);
    tile(rectangle(-3.66, .11, 7.32, 7.01), blue, 1.22);
    const raised: PlaceTile = shape => tile(shape, gold, 2.13);
    for (const side of [-1, 1]) {
        for (let i = 0; i < 19; i++) {
            const a = i * .15;
            const at = (u: number, v: number): Point => [
                side * ((3.16 + v) * sin(a) + u * cos(a)), 3.66 + (2.75 + v) * cos(a) - u * sin(a),
            ];
            for (const j of [-1, 1]) {
                tile([at(-.39, 0), at(-.26, .34 * j), at(.07, .51 * j), at(.67, .47 * j),
                    at(.46, .18 * j), at(.06, 0)], i % 3 === 1 ? '#bf8e32' : '#d6aa45', 1.56);
                tile([at(-.19, .03 * j), at(.12, .29 * j), at(.48, .38 * j)], buff, 1.8);
            }
            tile(disc(...at(.04, 0), .12), gold, 1.95);
        }
        for (const a of [.06, .97, 1.83, 2.45]) {
            const ribbon: Point[] = [];
            for (let i = 0; i < 9; i++) {
                const b = a + .17 - .34 * i / 8, t = -.63 + i * .16;
                ribbon.push([side * (3.16 + t) * sin(b), 3.66 + (2.75 + t) * cos(b)]);
            }
            const edge = ribbon.map(([x, y]): Point => [x + .24 * side * cos(a), y - .24 * sin(a)]);
            tile([...ribbon, ...edge.reverse()], buff, 2.13);
        }
        scroll(raised, side * 1.12, .48, .67, -.78, side);
        scroll(raised, side * 3.28, .48, .38, .82, -side);
    }
    if (badge) {
        const shield = [[-2.67, 1.52], [-1.51, 1.29], [0, .98], [1.51, 1.29], [2.67, 1.52],
            [2.67, 4.54], [2.01, 5.17], [.67, 5.58], [0, 5.93], [-.67, 5.58], [-2.01, 5.17], [-2.67, 4.54]];
        tile(shield.map(([x, y]) => [x, y]), '#18243d', 1.53);
        const line = typeset(badge, 'irt', true);
        placeLine(line, 0, 3.39, Math.min(2.64 / 16, 4.59 / line.width), raised);
    } else {
        seal(tile);
    }
    tile(rectangle(-.33, .04, .66, .95), '#264156', 1.9);
    rosette((shape, color) => tile(shape, color === 'rim' ? blue : '#9d9776', 2.1), 0, .42, .42, 6);
}

// The central figure holds the book to the left. On the right,
// the rays of the rising sun pass behind the two smaller figures.
function seal(tile: WallTile) {
    function oval(x: number, y: number, rx: number, ry: number, color: string, depth: number) {
        tile(Array.from({ length: 36 }, (_, i): Point =>
            [x + rx * cos(i * PI / 18), y + ry * sin(i * PI / 18)]), color, depth);
    }
    oval(0, 3.43, 2.83, 2.52, '#1d2329', 1.83);
    oval(0, 3.37, 2.72, 2.43, '#324766', 2);
    for (let i = 0; i < 16; i++) {
        const a = 3.42 + i * .181;
        const ray = (t: number): Point => [2 + .83 * cos(t), 4.23 + .99 * sin(t)];
        tile([[2, 4.23], ray(a), ray(a + .038)], gold, 2.11);
    }
    oval(2, 4.16, .37, .17, '#c88136', 2.22);
    tile([[-1.23, 1.83], [.96, 1.78], [1.48, 2.07], [2.24, 2.25], [2.02, 2.56], [1.62, 2.53],
        [.86, 2.08], [-.61, 2.08]], '#be8735', 2.14);
    oval(-.03, 2.15, .79, .51, bronze, 2.24);
    oval(-.03, 2.1, .61, .43, '#c3a365', 2.41);
    tile([[-1.43, 1.74], [-.97, 1.98], [.29, 2.54], [1.31, 1.68], [.92, 1.91], [.09, 2.33]], buff, 2.48);
    oval(-.04, 2.14, .27, .32, '#ead8b2', 2.6);
    tile([[-.62, 2.47], [.41, 2.41], [.96, 3.41], [.43, 3.67], [.75, 4.92],
        [-1.1, 4.92], [-1.02, 4.39], [-.64, 3.56], [-.84, 3.25], [-.93, 2.83]], '#efdeb8', 2.5);
    tile([[-.42, 2.51], [-.09, 3.25], [-.57, 3.4], [-.83, 4.47], [-.52, 3.25]], bronze, 2.61);
    tile([[-.81, 3.66], [.53, 3.44], [.39, 3.73], [.67, 4.36], [.24, 3.64]], '#b69562', 2.57);
    tile([[-1.1, 4.89], [-.49, 4.42], [.19, 4.71], [.78, 4.45], [.28, 4.94]], buff, 2.64);
    tile([[-.54, 2.57], [-1.22, 2.97], [-2.08, 3.08], [-1.98, 3.28], [-1.03, 3.2], [-.48, 2.84]], buff, 2.63);
    tile([[-2.48, 2.82], [-1.92, 2.87], [-1.96, 3.35], [-2.53, 3.45]], buff, 2.61);
    tile([[-2.48, 3.06], [-1.92, 2.98], [-1.95, 3.14], [-2.49, 3.17]], bronze, 2.79);
    tile([[.36, 2.46], [.77, 2.55], [1.21, 3.52], [.93, 3.48]], buff, 2.58);
    for (const x of [-1.56, .84, 1.53]) {
        const side = x > 0 ? 1 : -1;
        const child = [[-.21, .1], [-.57, -.23], [-.53, .08], [-.13, .38], [-.23, 1.19], [-.08, 1.19],
            [0, .73], [.19, 1.19], [.35, 1.19], [.16, .49], [.26, .28], [.15, .02]];
        tile(child.map(([u, v]) => [x + u * side, 3.7 + v]), buff, 2.62);
        oval(x, 3.61, .19, .21, '#f2dda7', 2.77);
    }
}
