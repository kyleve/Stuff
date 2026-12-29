import { glassTile, random, rectangle, type Material, type PlaceTile } from '../../rendering/geometry.ts';
import type { Design } from '../design.ts';
import { nameLine, placeLine } from '../lines.ts';
import { surround } from '../surround.ts';

const pitch = 9 / 7;
const cap = 11.6;
const edge = 7.5;

// The outside squares are exactly half the size of the white wall
// tiles. A thin buff line separates the mixed border from the field.
function frame(width: number, height: number, tile: PlaceTile) {
    let inset = 0;
    function course(depth: number, length: number, color: Material) {
        surround(width, height, inset, depth, length, color, tile);
        inset += depth;
    }
    course(.76, 1.02, 'accent');
    course(1.08, 1.25, 'rim');
    course(1.08, 1.09, 'trim');
    course(1.08, 1.3, 'rim');
    course(3.5, 3.5, 'outer');
}

export function sheridanTablet(design: Design, place: PlaceTile) {
    const first = nameLine(design.text, design);
    const second = design.line2 ? nameLine(design.line2, design) : undefined;
    const subtitle = !!second && design.layout === 'subtitle';
    const scale = cap / 16, small = subtitle ? 7.4 / 16 : scale;
    const run = Math.max(first.width * scale, second ? second.width * small : 0);
    const width = 7 * Math.ceil((Math.max(18, run) + 7 + 2 * edge) / 7) - 2 * edge;
    const height = (second ? 49 : 35) - 2 * edge;
    const glass = { glass: glassTile(pitch, .071) };
    const tile: PlaceTile = (shape, material) =>
        place(shape.map(([x, y]) => [x * pitch, y * pitch]), material, 0, material === 'outer' ? undefined : glass);
    frame(width, height, tile);
    const roll = random(133);
    for (let y = 0; y < height; y++) {
        for (let x = 0; x < width;) {
            const step = !x && y % 2 ? .55 : .98 + .35 * roll();
            const end = x + step + .46 > width ? width : x + step;
            tile(rectangle(x, y, end - x, 1), 'field');
            x = end;
        }
    }
    placeLine(first, width / 2, second ? (subtitle ? 10.25 : 9.12) : height / 2, scale, tile);
    if (second) placeLine(second, width / 2, 24.57, small, tile);
    return { width: width * pitch, height: height * pitch, inset: edge * pitch };
}
