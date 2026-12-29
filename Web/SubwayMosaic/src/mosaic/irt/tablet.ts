import { glassTile, random, rectangle, type PlaceTile } from '../../rendering/geometry.ts';
import { irtExit, type Design, type IrtGlass } from '../design.ts';
import { nameLine, placeLine } from '../lines.ts';
import { universitySurround } from './columbia.ts';
import { squares, vineBorder, type VinePattern } from './border.ts';
import { rosette, springRosette } from './foliage.ts';

const frames = {
    columbiaVine: {
        scale: .75, squeeze: 1, clearance: 4.25, casing: 4.5, wing: 13.5, height: 45,
        pattern: {
            ground: 'trim', vine: 'rim', leaf: 'accent', tip: 'accent', check: 'accent', bellPitch: 6.3,
            diamond: 'accent', setting: 'ivory', inlay: 'rim', interval: 13.25,
        },
    },
    columbusVine: {
        scale: .75, squeeze: .93, clearance: 6, casing: 5, wing: 9, height: 45,
        pattern: {
            ground: 'outer', vine: 'trim', tip: 'trim', check: 'rim', bellPitch: 5.6,
            diamond: 'rim', setting: 'accent', interval: 13.5,
        },
    },
    wallVine: {
        scale: 1, squeeze: 1, clearance: 18, casing: 6.25, wing: 0, height: 49.5,
        pattern: {
            ground: 'trim', vine: 'rim', tip: 'letter', check: 'letter', bellPitch: 5.6,
            diamond: 'accent', setting: 'letter', inlay: 'trim', interval: 14.45,
        },
    },
    springVine: {
        scale: 1, squeeze: .938, clearance: 15, casing: 6.25, wing: 9, height: 49.5,
        pattern: {
            ground: 'trim', vine: 'rim', tip: 'rim', check: 'rim', sash: 'accent', bellPitch: 7.9,
            diamond: 'accent', setting: 'rim', inlay: 'trim', interval: 13.94,
        },
    },
} satisfies Record<Exclude<IrtGlass, 'springTile'>, {
    scale: number; squeeze: number; clearance: number; casing: number;
    wing: number; height: number; pattern: VinePattern;
}>;

// At the extension the glass stops against a single course of
// larger ceramic rectangles. The top courses cover the end joints.
// https://commons.wikimedia.org/wiki/File:Spring_Street_Station_Mosaic_Tile_008.jpg
function blueTiles(width: number, height: number, place: PlaceTile) {
    const tile: PlaceTile = (shape, color) => place(shape, color, 0, { ceramicJoint: .17 });
    for (const y of [0, height - 3]) squares(0, y, width, 3, 'outer', tile, Math.round(width / 6), 1);
    for (const x of [0, width - 3]) squares(x, 3, 3, height - 6, 'outer', tile, 1, Math.round((height - 6) / 5.25));
}

// Fit the capitals between the inner mosaic rails. Preserve whole
// brick courses around the two projecting shoulders, including when
// the user adds a second line or a longer direction below the tablet.
// https://commons.wikimedia.org/wiki/File:Columbus_Circle_Mosaic_Tile.jpg
// https://commons.wikimedia.org/wiki/File:Wall_Street_Mosaic_Tile.jpg
export function irtGlassTablet(id: IrtGlass, design: Design, place: PlaceTile) {
    const frame = id === 'springTile' ? undefined : frames[id];
    const { scale, squeeze, clearance, casing, wing, height: single } = frame ??
        { scale: .935, squeeze: 1, clearance: 12, casing: 3, wing: 0, height: 27 };
    const first = nameLine(design.text, design);
    const second = design.line2 ? nameLine(design.line2, design) : undefined;
    const subtitle = !!second && design.layout === 'subtitle';
    const next = subtitle ? scale * 2 / 3 : scale;
    const run = squeeze * Math.max(first.width * scale, second ? second.width * next : 0);
    const side = frame ? 7 + casing : casing;
    const course = id === 'columbiaVine' ? 4.5 : 9;
    const span = course * Math.ceil((Math.max(27, run) + clearance + 2 * side) / course);
    const height = single + (second ? 4.5 * Math.ceil(18 * next / 4.5) : 0);
    const width = span + 2 * wing;
    const w = span - 2 * side, h = height - 2 * side - (frame ? 3 : 0);
    const glass = { glass: glassTile(1, .069) };
    const stone = { glass: glassTile(1, .048) };
    const tile: PlaceTile = (shape, color) => place(shape, color, 0, color === 'field' || color === 'letter' ? glass : stone);
    const inset: PlaceTile = (shape, color) => tile(shape.map(([x, y]) => [wing + side + x, side + y]), color);
    const beds = [{ x: wing, y: 0, width: span, height }];
    if (id === 'columbiaVine') {
        for (const x of [0, width - wing]) beds.push({ x, y: 0, width: wing, height: 22.5 });
        universitySurround(width, height, tile, place);
    } else if (frame) {
        squares(wing, 0, span, casing, 'outer', tile);
        squares(wing, height - casing, span, casing, 'outer', tile);
        for (const x of [wing, wing + span - casing]) squares(x, casing, casing, height - 2 * casing, 'outer', tile);
        for (const x of wing ? [0, width - wing] : []) {
            beds.push({ x, y: 0, width: wing, height: 18 });
            squares(x, 0, wing, 18, 'outer', tile);
            const cx = x === 0 ? wing + .5 : width - wing - .5;
            const flower: PlaceTile = (shape, color) => tile(shape.map(([u, v]) => [cx + u, 9 + v]), color);
            if (id === 'springVine') springRosette(flower);
            else {
                squares(cx - 4, 5, 8, 8, 'accent', tile);
                rosette(flower);
            }
        }
    } else blueTiles(width, height, place);
    if (frame) vineBorder(w, h, inset, frame.pattern);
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
    const captionGrid = irtExit(id) ? { width: 6.75, height: 6.75, brickCourse: 4.5 } : undefined;
    return { width, height, inset: 0, beds, directionWidth: span, captionGrid };
}
