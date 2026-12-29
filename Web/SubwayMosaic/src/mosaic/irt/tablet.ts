import { glassTile, random, rectangle, type PlaceTile } from '../../rendering/geometry.ts';
import type { Design, VineTablet } from '../design.ts';
import { nameLine, placeLine } from '../lines.ts';
import { squares, vineBorder, type VinePattern } from './border.ts';
import { rosette } from './foliage.ts';

const frames = {
    columbusVine: {
        scale: .75, squeeze: .93, clearance: 6, casing: 5, wing: 9, height: 45,
        pattern: {
            ground: 'outer', vine: 'trim', tip: 'trim', check: 'rim',
            diamond: 'rim', setting: 'accent', interval: 13.5,
        },
    },
    wallVine: {
        scale: 1, squeeze: 1, clearance: 18, casing: 6.25, wing: 0, height: 49.5,
        pattern: {
            ground: 'trim', vine: 'rim', tip: 'letter', check: 'letter',
            diamond: 'accent', setting: 'letter', inlay: 'trim', interval: 14.45,
        },
    },
} satisfies Record<VineTablet, {
    scale: number; squeeze: number; clearance: number; casing: number;
    wing: number; height: number; pattern: VinePattern;
}>;

// Fit the capitals between the inner mosaic rails. Preserve whole
// brick courses around the two projecting shoulders, including when
// the user adds a second line or a longer direction below the tablet.
// https://commons.wikimedia.org/wiki/File:Columbus_Circle_Mosaic_Tile.jpg
// https://commons.wikimedia.org/wiki/File:Wall_Street_Mosaic_Tile.jpg
export function vineTablet(id: VineTablet, design: Design, place: PlaceTile) {
    const { scale, squeeze, clearance, casing, wing, height: single, pattern } = frames[id];
    const first = nameLine(design.text, design);
    const second = design.line2 ? nameLine(design.line2, design) : undefined;
    const subtitle = !!second && design.layout === 'subtitle';
    const next = subtitle ? scale * 2 / 3 : scale;
    const run = squeeze * Math.max(first.width * scale, second ? second.width * next : 0);
    const side = 7 + casing;
    const span = 9 * Math.ceil((Math.max(27, run) + clearance + 2 * side) / 9);
    const height = single + (second ? 4.5 * Math.ceil(18 * next / 4.5) : 0);
    const width = span + 2 * wing;
    const w = span - 2 * side, h = height - 2 * side - 3;
    const glass = { glass: glassTile(1, .069) };
    const stone = { glass: glassTile(1, .048) };
    const tile: PlaceTile = (shape, color) => place(shape, color, 0, color === 'field' || color === 'letter' ? glass : stone);
    squares(wing, 0, span, casing, 'outer', tile);
    squares(wing, height - casing, span, casing, 'outer', tile);
    for (const x of [wing, wing + span - casing]) squares(x, casing, casing, height - 2 * casing, 'outer', tile);
    const beds = [{ x: wing, y: 0, width: span, height }];
    for (const x of wing ? [0, width - wing] : []) {
        beds.push({ x, y: 0, width: wing, height: 18 });
        squares(x, 0, wing, 18, 'outer', tile);
        const cx = x === 0 ? wing + .5 : width - wing - .5;
        squares(cx - 4, 5, 8, 8, 'accent', tile);
        rosette((shape, color) => tile(shape.map(([u, v]) => [cx + u, 9 + v]), color));
    }
    const inset: PlaceTile = (shape, color) => tile(shape.map(([x, y]) => [wing + side + x, side + y]), color);
    vineBorder(w, h, inset, pattern);
    const dice = random(137);
    const rows = Math.round(h);
    for (let j = 0; j < rows; j++) {
        for (let x = 0; x < w;) {
            const step = x === 0 && j % 2 ? .58 : .91 + dice() * .22;
            const end = x + step + .42 > w ? w : x + step;
            inset(rectangle(x, j * h / rows, end - x, h / rows), 'field');
            x = end;
        }
    }
    const letters: PlaceTile = (shape, color) => inset(shape.map(([x, y]) => [w / 2 + x * squeeze, y]), color);
    const gap = (h - (scale + next) * 16) / 3;
    placeLine(first, 0, second ? gap + 8 * scale : h / 2, scale, letters);
    if (second) placeLine(second, 0, h - gap - 8 * next, next, letters);
    return { width, height, inset: 0, beds, directionWidth: span };
}
