import { random, rectangle, type PlaceTile, type Point, type Polygon } from '../../rendering/geometry.ts';
import type { Design } from '../design.ts';
import { vintageWalls, westEndGlass, westEndReflection, woodsideBulb, woodsideSky } from './vintage-catalog.ts';
import { placeLine, typeset } from '../lines.ts';
import type { WallContext, WallSubject, WallTile } from './geometry.ts';
import type { VintageWall } from './vintage-catalog.ts';

function disc(x: number, y: number, r: number) {
    const steps = r > 5 ? 40 : 10;
    return Array.from({ length: steps }, (_, i): Point =>
        [x + r * Math.cos(2 * Math.PI * i / steps), y + r * Math.sin(2 * Math.PI * i / steps)]);
}

// The 1968 photograph has a continuous right stroke on the 9. Join
// consecutive vertical cuts and leave bridges around the crossbars.
export function stencilLine(text: string): ReturnType<typeof typeset> {
    const digits = ['abcdef', 'bc', 'abdeg', 'abcdg', 'bcfg', 'acdfg', 'acdefg', 'abc', 'abcdefg', 'abcdfg'];
    const letters = Array.from(text, (key, i) => {
        const strokes = digits[Number(key)];
        const face: Polygon[] = [];
        for (const [stroke, y] of [['a', 0], ['g', 6.9], ['d', 13.8]] as const) {
            if (!strokes.includes(stroke)) continue;
            const left = y === 13.8 && !strokes.includes('e') ? 0 : 2.9;
            const right = y === 0 && !strokes.includes('b') ? 8 : 5.1;
            face.push(rectangle(left, y, right - left, 2.2));
        }
        for (const [a, b, x] of [['f', 'e', 0], ['b', 'c', 5.8]] as const) {
            if (!strokes.includes(a) && !strokes.includes(b)) continue;
            const y = strokes.includes(a) ? 0 : 6.9;
            const end = strokes.includes(b) ? 16 : 9.1;
            face.push([[x, y], [x + 1.4, y], [x + 2.2, y + .9], [x + 2.2, end - .9], [x + 1.4, end], [x, end]]);
        }
        return { x: 9 * i, key, glyph: { width: 8, face, outline: [] } };
    });
    return { letters, width: 9 * letters.length - 1 };
}

export function vintageBoard(tablet: 'enamel' | 'serifEnamel' | 'painted', width: number, height: number, tile: PlaceTile) {
    if (tablet === 'painted') {
        // Numerals at 23 St each occupy a separate glazed block. Keep the
        // joint between them and continue the course for longer inscriptions.
        const count = Math.max(1, Math.round(width / 16));
        const pitch = width / count;
        for (let i = 0; i < count; i++) tile(rectangle(i * pitch, 0, pitch, height), 'field', 1.5);
        return;
    }

    // Folded steel edge, chipped vitreous enamel and four slotted fasteners.
    tile(rectangle(0, 0, width, height), 'outer', 1.1);
    tile(rectangle(.45, .45, width - .9, height - .9), 'rim', 1.5);
    tile(rectangle(.95, .95, width - 1.9, height - 1.9), 'field', 1.65);
    const rand = random(230);
    for (const y of [1, height - 1]) {
        for (let x = 1; x < width - 3; x += 1.5 + 7 * rand()) {
            const depth = (.4 + rand()) * (y === 1 ? 1 : -1);
            tile([[x, y], [x + .5, y + depth], [x + 1, y + .45 * depth], [x + 2, y]], 'trim', 1.4);
        }
    }
    for (const x of [2.7, width - 2.7]) {
        for (const y of [2.7, height - 2.7]) {
            tile(disc(x, y, 1.15), 'trim', 1.75);
            tile(disc(x, y - .1, .84), 'accent', 2);
            tile([[x - .54, y], [x + .4, y - .53], [x + .55, y - .2], [x - .4, y + .32]], 'outer', 2);
        }
    }
}

// The narrow plate at Forest Hills uses the first name above a rule
// and the neighborhood below. Preserve the CONTI- / NENTAL break while
// letting new names wrap within each of the editor’s two text fields.
export function pillarPlate(design: Design, tile: PlaceTile) {
    function rows(text: string) {
        const words: string[] = [];
        for (let word of text.split(/ +/)) {
            while (word.length > 6) {
                words.push(word.slice(0, 5) + '-');
                word = word.slice(5);
            }
            if (word) words.push(word);
        }
        return words.map(word => typeset(word, 'irt', true, design.ordinals));
    }
    const top = rows(design.text), bottom = rows(design.line2 ?? '');
    const scale = design.layout === 'subtitle' ? .625 : 1;
    const width = 70;
    const divider = 6 + 22 * top.length;
    const height = divider + 6 + (bottom.length ? 4 + 22 * scale * bottom.length : 0);
    vintageBoard('enamel', width, height, tile);
    function stamp(lines: typeof top, start: number, size: number) {
        for (const [i, line] of lines.entries()) {
            const squeeze = Math.min(.73, (width - 8) / (line.width * size));
            placeLine(line, width / 2, start + (11 + 22 * i) * size, size, (shape, material) => {
                if (material === 'letter') {
                    tile(shape.map(([x, y]) => [width / 2 + (x - width / 2) * squeeze, y]), material, 2);
                }
            });
        }
    }
    stamp(top, 6, 1);
    if (bottom.length) {
        tile(rectangle(10, divider + 1, width - 20, 1.4), 'letter', 2);
        for (const x of [19, width - 19]) tile(disc(x, divider, 1.75), 'outer', 2);
        stamp(bottom, divider + 4, scale);
    }
    return { width, height, inset: 0 };
}

export function vintageArea(id: VintageWall, { bounds }: WallSubject) {
    const above = id === 'woodside' ? 40 : 16;
    const below = id === 'lexington59' ? 33 : 18;
    return {
        x: bounds.x - 34, y: bounds.y - above,
        width: bounds.width + 68, height: bounds.height + above + below,
    };
}

// Keep the seams and light on a beam in the same place across different
// crops. The material sampler uses each polygon's center for its tint.
function start(anchor: number, pitch: number, edge: number) {
    return anchor + pitch * Math.floor((edge - anchor) / pitch);
}

function panel(tile: WallTile) {
    return (x: number, y: number, w: number, h: number, color: string, elevation = .6) =>
        tile(rectangle(x, y, w, h), color, elevation);
}

// At 50 St the enamel plate sat in a recess between the clerestory
// windows and the raised wood panels of the West End windscreen.
function westEnd({ sign, crop, tile, white }: WallContext) {
    const box = panel(tile);
    const { x, y, width: w, height: h } = sign;
    const bottom = crop.y + crop.height;
    const shade = '#181d19', wood = white, light = '#787657';
    for (let u = start(x - 6, 52, crop.x); u < crop.x + crop.width; u += 52) {
        for (let v = y - 36; v > crop.y; v -= 60) {
            box(u, v - 60, 52, 60, wood);
            box(u, v - 2, 52, 2, '#111712');
        }
        box(u, y - 36, 52, h + 42, shade);
        for (let i = 0; i < 4; i++) {
            const a = u + 2 + 12 * i;
            box(a, y - 36, 11, 31, '#becdd5', westEndGlass);
            tile([[a, y - 22], [a + 11, y - 31], [a + 11, y - 5], [a, y - 5]], '#e5e6db', westEndReflection);
            box(a - .7, y - 36, .7, 32, light, .9);
        }
        box(u, y - 4, 52, 2, wood);
        box(u, y - 2, 52, .7, light);
        box(u + 1, y + 1, 50, h - 2, wood);
        box(u, y + h + 1, 52, 3, '#50523d', 1);
        box(u, y + h + 4, 52, 1, light, 1.25);
        for (let v = y + h + 6; v < bottom; v += 41) {
            box(u, v, 52, 41, shade);
            box(u + 1, v, 50, 40, wood);
            box(u + 4, v + 3, 44, 34, light, 1);
            box(u + 4, v + 3, 43, 33, shade);
            box(u + 6, v + 5, 40, 30, '#5c5d48', 1.2);
        }
    }
    box(x - 1, y, w + 2, h + 2, '#121611', .4);

    // The 1949 view shows the top slat of a bench across the lower panels.
    const seat = y + h + 15, left = x + w / 2 - 62;
    for (const side of [left + 5, left + 114]) {
        box(side, seat + 1, 5, 33, shade, 1.4);
        box(side + 1, seat + 1, 1, 33, '#77735d', 1.6);
    }
    for (const [i, color] of ['#947759', '#82684f', '#715a42'].entries()) {
        const top = seat + 8 * i;
        box(left, top, 124, 8, '#3b3326', 1.5);
        box(left, top, 124, 6.5, color, 1.65);
        box(left, top, 124, .6, '#cbb189', 1.75);
        for (const offset of [6, 116]) tile(disc(left + offset, top + 3, .8), '#463b2a', 1.9);
    }
    box(left - 2, seat + 24, 128, 3, '#9a8064', 1.8);
    box(left - 2, seat + 27, 128, 4, '#4c402e', 1.6);
}

// The short 61 St plate hung from a twin platform lamp. Position both
// shades and the skyline from the post so a wider export only adds buildings.
function woodside({ sign, crop, tile, white }: WallContext) {
    const box = panel(tile);
    const { x, y, width: w, height: h } = sign;
    const post = x + w / 2;
    const blue = '#356887', edge = '#1f3c4f';
    for (let u = start(post - 120, 240, crop.x); u < crop.x + crop.width; u += 240) {
        for (let v = y + 24; v > crop.y; v -= 100) box(u, v - 100, 240, 100, white, woodsideSky);
    }
    for (let i = Math.floor((crop.x - post) / 52); post + 52 * i < crop.x + crop.width; i++) {
        const rand = random(3 + i * 1579);
        const u = post + i * 52, roof = y + 8 + rand() * 13;
        const brick = rand() < .5 ? '#a08b6b' : '#ae876a';
        const bottom = crop.y + crop.height;
        for (let v = roof; v < bottom; v += 66) {
            box(u, v, 52, 66, brick, .2);
            box(u + 48, v, 4, 66, '#665449', .25);
        }
        box(u + 2, roof + 2, 48, 1, '#66513d', .25);
        box(u + 3, roof - 5, 6, 5, '#756452', .3);
        box(u + 2, roof - 6, 8, 1.2, '#604f42', .4);
        box(u, roof, 52, 1.6, '#705b47', .3);
        for (let v = roof + 4; v < bottom; v += 11) {
            for (let col = 0; col < 6; col++) {
                const a = u + 3 + col * 8;
                box(a, v, 4, 6, rand() < .28 ? '#7e858a' : '#2d2c28', .25);
                box(a, v + 2.7, 4, .55, '#958975', .3);
                box(a - .5, v + 6, 5, 1, '#c9b79a', .4);
            }
        }
    }
    for (let v = y - 37; v < crop.y + crop.height; v += 120) {
        box(post - 5, v, 10, 120, edge);
        box(post - 4, v, 6, 120, blue, 1);
        box(post - 3, v, 1, 120, '#76a4b8', 1.2);
    }
    box(post - 34, y - 35, 68, 3, edge, 1);
    box(post - 34, y - 35, 68, 1.8, blue, 1.2);
    for (const side of [-1, 1]) {
        const a = post + 32 * side;
        tile([[post, y - 22], [a, y - 35], [a, y - 33], [post, y - 20]], blue, .9);
        box(a - 1.5, y - 35, 3, 7, edge, 1.2);
        box(a - 3, y - 29, 6, 4, '#47616c', 1);
        // Seen from below, the reflectors have a dark elliptical opening
        // and a white rolled edge. The left side of each shade faces the sun.
        const shade: Polygon = [
            [-13, -17], [-12, -19], [-6, -22], [-4, -26], [4, -26],
            [6, -22], [12, -19], [13, -17],
        ];
        tile(shade.map(([dx, dy]) => [a + dx, y + dy]), '#e9e7da', 1.45);
        tile([[a + 1, y - 26], [a + 4, y - 26], [a + 6, y - 22], [a + 12, y - 19],
            [a + 13, y - 17], [a + 8, y - 17]], '#777b7f', 1.5);
        for (const [r, v, tone] of [[13, -17, '#f5ebd6'], [12.6, -16.6, '#141b26']] as const) {
            tile(disc(0, 0, r).map(([dx, dy]) => [a + dx, y + v + dy * .24]), tone, 1.55);
        }
        tile(disc(a, y - 17, 1.8), '#c6c1a7', woodsideBulb);
        for (const k of [-1, 1]) tile(disc(a + k * 1.45, y - 33, .48), '#89abb9', 1.25);
    }
    box(x - 3, y - 3, w + 6, h + 6, '#587879', 1);
    box(x - 3, y - 3, w + 6, 1.2, '#91a9a4', 1.35);
    box(x - 3, y + h + 2, w + 6, 1.2, edge, 1.35);
}

// The trackside columns stand in front of very different rolling stock.
// A low view across the platform catches the steel car behind the pillar,
// its roof lighting and part of the overhead route board.
function forestHillsCar(tile: WallTile, x: number, roof: number, base: number, top: number, bottom: number) {
    const box = panel(tile);
    const h = base - roof;
    const label = (word: string, cx: number, y: number, size: number, color: string) =>
        placeLine(typeset(word, 'irt', true), cx, y, size, (shape, material) => {
            if (material === 'letter') tile(shape, color, .8);
        });
    for (let y = roof; y > top; y -= 56) {
        box(x, y - 56, 340, 56, '#696358');
        box(x, y - 22, 340, 18, '#38342e');
        box(x, y - 12, 340, 4, '#e9ebda');
    }
    for (let y = base; y < bottom; y += 64) box(x, y, 340, 64, '#2d2b28');
    box(x, roof, 340, h, '#938d80');
    box(x, roof + 5, 340, 5, '#dad8c6');
    box(x, roof + 11, 340, 2, '#534e48');
    const canopy = roof + Math.min(36, h * .4);
    box(x, roof + 16, 340, canopy - roof - 16, '#3c3936');
    box(x, canopy, 340, 1.8, '#f3eed2');
    const doorTop = canopy + 5, windows = Math.min(64, base - doorTop - 9);
    for (let d = 0; d < 5; d++) {
        const u = x + 68 * d;
        box(u, doorTop, 68, base - doorTop, '#6d685f');
        box(u + 1, doorTop, 65, base - doorTop, '#b5ad9d');
        box(u + 3, doorTop, 2, base - doorTop, '#cdc9bb');
        if (d === 1 || d === 3) {
            const cx = u + 34;
            if (d === 1) {
                box(cx - 21, doorTop + 4, 42, 14, '#222424');
                label('8994', cx, doorTop + 11, .56, '#efebd6');
            }
            if (windows > 45) {
                tile(disc(cx, doorTop + 40, 15), '#eeecde', .75);
                label('MTA', cx, doorTop + 40, .34, '#282827');
            }
        } else {
            box(u + 6, doorTop + 3, 56, windows, '#48443b');
            box(u + 9, doorTop + 6, 50, windows - 6, '#282c2b');
            box(u + 11, doorTop + 9, 45, 2, '#e6e1ba');
        }
    }
}

// Use paired door windows on the pale stainless car and small divided
// windows on the dark prewar car visible behind the BERG’N sign.
function platform({ sign, tile, crop, white }: WallContext, stainless: boolean) {
    const box = panel(tile);
    const body = '#362d26';
    const shadow = '#191d1d';
    const edge = '#584337';
    const { x, y, width: w, height: h } = sign;
    const roof = y - 8, bottom = y + h + 16;
    const center = x + w / 2;
    const step = stainless ? 340 : 80;
    for (let u = start(center - step / 2, step, crop.x); u < crop.x + crop.width; u += step) {
        if (stainless) {
            forestHillsCar(tile, u, roof, bottom, crop.y, crop.y + crop.height);
            continue;
        }
        for (let v = roof; v > crop.y; v -= 32) {
            box(u, v - 32, 80, 32, '#352d26');
            box(u, v - 18, 80, 12, '#8e6748');
            box(u + 1, v - 13, 78, 2, '#ffe9ac', .4);
            box(u, v - 5, 80, 2, '#282827', .7);
        }
        for (let v = bottom; v < crop.y + crop.height; v += 36) {
            box(u, v, 80, 36, '#212a2b');
            box(u, v + 3, 80, 2, '#706457');
        }
        box(u, roof, 80, bottom - roof, body, .3);
        for (let i = 0; i < 3; i++) box(u, roof + 1.5 * i, 80, 1, edge, .35);
        for (const d of [0, 1, 2, 3]) {
            const a = u + d * 20;
            const door = d === 1 || d === 2;
            if (door) box(a + .5, roof + 5, 19, bottom - roof - 6, shadow, .4);
            box(a + 1, roof + 6, 18, bottom - roof - 8, body, .5);
            box(a + 2, y, 16, h + 2, edge, .65);
            box(a + 3, y + 1, 14, h, '#252828', .7);
            box(a + 4, y + 2, 12, h - 2, '#454138', .5);
            box(a + 4.5, y + 3, 11, 1.5, '#9b6f48', .55);
            tile([[a + 16, y + 5], [a + 16, y + h - 1], [a + 4, y + h - 1]], '#303536', .55);
            box(a + 3, y + h / 2, 14, 1.4, shadow, .65);
            if (door) box(a + 7, y + h + 6, 6, 1.5, edge, .8);
        }
    }
    // The short pillar plates scarcely project past the edges of the steel.
    const color = white;
    for (let v = start(y - 60, 120, crop.y); v < crop.y + crop.height; v += 120) {
        box(x - 5, v, w + 10, 120, '#211e1d');
        box(x - 4, v, w + 7, 120, color, .9);
        box(x - 4, v, 1, 120, stainless ? '#615348' : '#96818a', 1.05);
        box(x + w + 2, v, 1, 120, '#332d2a', .95);
    }
    box(x - .5, y, w + 1, h + 1.5, '#14191a', 1.2);
}

function pier({ crop, sign, tile, white }: WallContext) {
    const box = panel(tile);
    const { x, y, width: w, height: h } = sign;
    const center = x + w / 2;
    const depth = h / Math.max(1, Math.round(h / 10));
    const side = w / 2 + 21;
    const end = crop.x + crop.width, floor = crop.y + crop.height;
    for (let row = Math.floor((crop.y - y) / 7); y + 7 * row < floor; row++) {
        const v = y + row * 7;
        for (let u = start(row & 1 ? 7 : 0, 14, crop.x); u < end; u += 14) {
            box(u, v, 14, 7, row === 0 ? '#795053' : '#66594d', .2);
            if (row === 0) {
                box(u, v, 14, .9, '#302920', .3);
                box(u, v + 6.1, 14, .9, '#302920', .3);
            }
        }
    }
    const pitch = (side * 2 - 4) / Math.ceil((side * 2 - 4) / 25);
    const left = center - side, right = center + side;
    for (let row = Math.floor((crop.y - y) / depth); y + row * depth < floor; row++) {
        const v = y + row * depth;
        box(left, v, side * 2, depth, '#9e978a', .6);
        box(left, v, 1, depth, '#746656', .45);
        if (v >= y - .01 && v < y + h - .01) {
            box(left + 2, v, side - 2, depth, white, 1);
            box(center, v, side - 2, depth, white, 1);
            continue;
        }
        let u = left + 2;
        for (let col = 0; u < right - 2.01; col++) {
            const width = Math.min(col === 0 && (row & 1) ? pitch / 2 : pitch, right - 2 - u);
            box(u, v, width, depth, white, 1);
            u += width;
        }
    }
    box(x - .25, y - .25, w + .5, h + .5, '#736853', 1.1);
}

// Two trackside views of riveted steel, one with a handrail climbing
// diagonally past the plate, one with the Lexington stairs seen head-on.
function stairs(context: WallContext, lexington: boolean) {
    const { crop, sign, tile } = context;
    const box = panel(tile);
    const { x, y, width: w, height: h } = sign;
    const end = crop.x + crop.width, floor = crop.y + crop.height;
    for (let u = start(x + w + 20, 56, crop.x); u < end; u += 56) {
        for (let v = start(y - 21, 76, crop.y); v < floor; v += 76) {
            box(u, v, 56, 76, '#1c2424', .2);
            box(u, v + 10, 40, 60, lexington ? '#433f36' : '#9c8c72', .3);
            box(u, v + 10, 40, 4, lexington ? '#715e48' : '#eddbba', .4);
            for (const a of [u + 2, u + 21]) {
                box(a, v + 16, 17, 39, '#726756', .4);
                box(a + 1, v + 17, 15, 37, '#252a29', .45);
                box(a + 2, v + 18, 13, 35, '#38423f', .5);
                box(a + 2, v + 20, 13, 2, lexington ? '#947f56' : '#d3c5a1', .5);
                box(a + 2, v + 32, 13, 1.4, '#171b1a', .55);
            }
            box(u + 42, v, 13, 76, '#345047', .5);
            box(u + 43, v, 1, 76, '#708776', .65);
            for (let j = 14; j < 76; j += 11) {
                tile(disc(u + 52, v + j, 1.1), '#152520', .8);
                tile(disc(u + 52, v + j - .4, .84), '#4c655b', .9);
            }
            box(u, v, 56, 8, '#514d40', .6);
            box(u, v + 5, 56, 1.5, '#908169', .7);
        }
    }
    if (lexington) {
        for (let v = y - 9; v < floor; v += 6) {
            box(x - 86, v, 85, 6, '#3c3830', .35);
            box(x - 86, v, 85, 1.5, '#807768', .5);
            box(x - 86, v + 1.5, 85, 1, '#211f1e', .4);
        }
        for (const a of [x - 69, x - 24]) {
            tile([[a, y - 9], [a + 2, y - 9], [a - 20, y + 84], [a - 22, y + 84]], '#141613', .8);
        }
        box(x - 86, y - 16, 95, 6, '#b7ae97');
        box(x - 86, y - 16, 95, 1, '#514438');
        for (let v = start(y - 60, 120, crop.y); v < floor; v += 120) {
            box(x - 97, v, 13, 120, '#222923', .8);
            box(x - 94, v, 2, 120, '#737561', .95);
        }
    } else {
        const base = x + w + 6, foot = y + h + 30;
        for (let i = 0; i < 16; i++) {
            const a = base + i * 6, v = foot - 6 * i;
            box(a, v, 6, 12, '#524738', .5);
            box(a, v, 6, 1.6, '#c4ad80', .65);
            box(a + 1, v - 25, 1.75, 25, '#17191b', .8);
        }
        for (const v of [foot - 25, foot + 5]) {
            tile([[base, v], [base + 96, v - 96], [base + 96, v - 92], [base, v + 4]], '#29251f', .9);
            tile([[base, v], [base + 96, v - 96], [base + 96, v - 95], [base, v + 1]], '#7b6b52', 1);
        }
    }
    const side = lexington ? Math.max(4, (38 - w) / 2) : 10;
    for (let v = start(y - 60, 120, crop.y); v < floor; v += 120) {
        box(x - side - 3, v, w + 2 * side + 6, 120, '#151919', .7);
        box(x - side, v, w + 2 * side, 120, context.white, .9);
        box(x - side - 1.5, v, 1.5, 120, '#626865', 1);
        box(x + w + side, v, 1.5, 120, '#4c4a42', 1);
        for (const a of [x - side / 2, x + w + side / 2]) {
            for (let r = v + 6; r < v + 120; r += 12) {
                tile(disc(a, r, 1.5), '#171819', 1.3);
                tile(disc(a, r - .4, 1.15), '#50524a', 1.5);
            }
        }
    }
    if (!lexington) return;
    // The 1968 photograph shows a separate plate below the painted number.
    // A direction or motif extends below the main sign. Start this
    // plaque after the last foreground piece so both lines stay visible.
    const cx = x + w / 2, top = context.bounds.y + context.bounds.height;
    const name = context.badge || vintageWalls.lexington59.badge;
    box(cx - 17, top + 1, 34, 29, '#e7e2d6', 1.15);
    for (const a of [-16, 16]) {
        for (const b of [7, 22]) tile(disc(cx + a, top + b, .7), '#212320', 1.5);
    }
    for (const [i, word] of [name + '.', 'AVE.'].entries()) {
        const line = typeset(word, 'irt', true);
        placeLine(line, cx, top + 9 + 13 * i, Math.min(.6, 28 / line.width), (shape, material) => {
            if (material === 'letter') tile(shape, '#24241f', 1.35);
        });
    }
}

export function vintageWall(id: VintageWall, context: WallContext) {
    switch (id) {
        case 'westEnd': return westEnd(context);
        case 'woodside': return woodside(context);
        case 'bergen': case 'continental': return platform(context, id === 'continental');
        case 'pier23': return pier(context);
        case 'westFourth': case 'lexington59': return stairs(context, id === 'lexington59');
    }
}
