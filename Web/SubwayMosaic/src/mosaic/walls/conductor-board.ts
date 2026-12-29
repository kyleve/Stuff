import { rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { cutColumns } from '../ind/grid.ts';
import { ribbonLine } from '../ribbon-letters.ts';
import { indSquare as pitch, type WallContext, type WallSubject } from './geometry.ts';

// The 8-car board above the 34 Av exit at Steinway is fixed to the wall.
// Its label is offset to the left of the name and stays the same size
// even when the replacement tablet is shorter than the board.
// https://commons.wikimedia.org/wiki/File:Steinway_Street_Station_Mosaic_Tile_001.jpg
// https://commons.wikimedia.org/wiki/File:Steinway_Street_Mosaic_Tile.jpg
const span = 23.7, edge = span / 2;
const fold = 1.18;

export function conductorBoard({ sign, bounds }: WallSubject) {
    const center = sign.x + sign.width / 2 - 5 * pitch;
    const top = sign.y - 1.22 * pitch;
    const x = Math.min(bounds.x, center - edge * pitch);
    const right = Math.max(bounds.x + bounds.width, center + edge * pitch);
    return {
        bounds: { ...bounds, x, width: right - x },
        draw({ overhang, fired }: WallContext) {
            const board = rectangle(center - edge * pitch, top, span * pitch, fold * pitch);
            overhang(board, '#211d20', .34, { kind: 'ledge', reach: .36 * pitch });
            const front: Polygon[] = [], lip: Polygon[] = [];
            // Each diagonal continues around the lower bend of the sheet.
            for (let i = -11; i <= 11; i++) {
                const a = .12 + 1.15 * i, b = a - .94;
                cutColumns([[a, 0], [a + .44, 0], [b + .44, 1], [b, 1]], -edge, edge, p => front.push(p));
                cutColumns([[b, 1], [b + .44, 1], [b + .6, fold], [b + .16, fold]], -edge, edge, p => lip.push(p));
            }
            const layer = (color: string, marks: Polygon[]) => ({
                color,
                marks: marks.map(poly => poly.map(([u, v]): Point => [(u + edge) / span, v / fold])),
            });
            const { backing, label } = placard();
            fired(board, '#ebeaeb', [
                layer('#262529', front),
                layer('#645e61', [rectangle(-edge, 1, span, fold - 1)]),
                layer('#1d1921', lip),
                layer('#ede9da', backing),
                layer('#292623', label),
                layer('#d86332', [roundel()]),
                layer('#f7edd9', [route]),
                // The last white stripe covers the right side of the M.
                layer('#ebeaeb', [[[2.82, 0], [3.57, 0], [2.63, 1], [2.60, 1]]]),
            ], .46);
        },
    };
}

function placard() {
    const label: Polygon[] = [], backing: Polygon[] = [];
    // The two groups of decals leave a diagonal exposed between them.
    function group(text: string, left: number, width: number) {
        const line = ribbonLine(text);
        const scale = width / line.width;
        for (const letter of line.letters) {
            const x = left + letter.x * scale, w = letter.width * scale;
            const heights = letter.face.flatMap(mark => mark.map(([, b]) => .145 + b * .0142));
            const top = Math.min(...heights) - .05, bottom = Math.max(...heights) + .05;
            backing.push([[x, top + .06], [x + .06, top], [x + w - .06, top], [x + w, top + .06],
                [x + w, bottom - .06], [x + w - .06, bottom], [x + .06, bottom], [x, bottom - .06]]);
            for (const mark of letter.face) {
                label.push(mark.map(([a, b]) => [x + (letter.bearing + a) * scale, .145 + b * .0142]));
            }
        }
    }
    group('8-CAR', -3.06, 2.61);
    group('R160', -.19, 2.26);
    return { backing, label };
}

function roundel(): Polygon {
    return Array.from({ length: 32 }, (_, i) => {
        const t = i * Math.PI / 16;
        return [2.54 + .425 * Math.cos(t), .5 + .425 * Math.sin(t)];
    });
}

const route: Polygon = [
    [2.29, .75], [2.29, .25], [2.44, .25], [2.54, .56], [2.64, .25], [2.79, .25], [2.79, .75],
    [2.69, .75], [2.69, .42], [2.58, .75], [2.5, .75], [2.39, .42], [2.39, .75],
];
