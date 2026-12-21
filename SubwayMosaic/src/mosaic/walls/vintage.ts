import { random, rectangle, type Polygon } from '../../rendering/geometry.ts';
import { placeLine, typeset } from '../lines.ts';
import { disc, type WallContext, type WallSubject, type WallTile } from './geometry.ts';
import { lampHeight, lampOffset, vintageWalls, westEndGlass, westEndReflection, woodsideBulb, woodsideSky, type VintageWall } from './vintage-catalog.ts';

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
        const a = post + lampOffset * side;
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
        tile(disc(a, y - lampHeight, 1.8), '#c6c1a7', woodsideBulb);
        for (const k of [-1, 1]) tile(disc(a + k * 1.45, y - 33, .48), '#89abb9', 1.25);
    }
    box(x - 3, y - 3, w + 6, h + 6, '#587879', 1);
    box(x - 3, y - 3, w + 6, 1.2, '#91a9a4', 1.35);
    box(x - 3, y + h + 2, w + 6, 1.2, edge, 1.35);
}

// The trackside columns stand in front of very different rolling stock.
// A low view across the platform catches the steel car behind the pillar,
// its roof lighting and part of the overhead route board.
function platformLabel(tile: WallTile, word: string, x: number, y: number, height: number, color: string, elevation = .75) {
    placeLine(typeset(word, 'irt', true), x, y, height / 16, (shape, material) => {
        if (material === 'letter') tile(shape, color, elevation);
    });
}

// Rubber seals have a much tighter radius on the inside of the glass.
function glazing(tile: WallTile, x: number, y: number, w: number, h: number, rim: number, glass: string) {
    for (const inset of [0, rim * .32, rim]) {
        const left = x + inset, top = y + inset, right = x + w - inset, bottom = y + h - inset;
        const r = 2 * rim - inset;
        tile([
            [left, top + r], [left + .28 * r, top + .28 * r], [left + r, top],
            [right - r, top], [right - .28 * r, top + .28 * r], [right, top + r],
            [right, bottom - r], [right - .28 * r, bottom - .28 * r], [right - r, bottom],
            [left + r, bottom], [left + .28 * r, bottom - .28 * r], [left, bottom - r],
        ], inset === 0 ? '#c7bcab' : inset === rim ? glass : '#272729', .5);
    }
}

function forestHillsCar({ tile, crop, sign }: WallContext, x: number, numbered: boolean) {
    const box = panel(tile);
    const roof = sign.y - 8, base = sign.y + Math.max(126, sign.height) + 16;
    for (let y = roof; y > crop.y; y -= 56) {
        box(x, y - 56, 340, 56, '#b0a996');
        box(x, y - 22, 340, 18, '#38342e');
        box(x, y - 12, 340, 4, '#e9ebda');
    }
    for (let y = base; y < crop.y + crop.height; y += 64) box(x, y, 340, 64, '#2d2b28');
    box(x, roof, 340, base - roof, '#8d8b81', .2);
    box(x, roof + 12, 340, 4, '#fefdf1');
    box(x, roof + 16, 340, 9, '#343338');
    // The overhead route board crosses the gap between cars 8994 and 8995.
    const fascia = roof + 33, door = fascia + 31;
    box(x, fascia - 4, 340, 2, '#faf6ef');
    box(x, fascia, 340, door - fascia, '#323237');
    box(x, fascia, 340, 1.4, '#b9babe');
    box(x, door - 1.5, 340, 2.5, '#211f20');
    if (numbered) {
        tile(disc(x + 69, fascia + 10, 6.3), '#f8a638', .72);
        platformLabel(tile, 'M', x + 69, fascia + 10, 6.5, '#ffffeb');
        platformLabel(tile, '6 AV LOCAL', x + 102, fascia + 9, 5.8, '#fffcef');
        platformLabel(tile, 'VIA 53 STREET', x + 106, fascia + 18, 5, '#fffcef');
    }
    box(x, door, 340, base - door, '#54514b', .25);
    for (let i = 0; i < 5; i++) {
        const u = x + 68 * i, center = u + 34;
        if (numbered && (i === 1 || i === 3)) {
            box(u + 1, door, 66, base - door, '#c9c7b9', .3);
            box(u + 1, door, 66, 4, '#8a8679');
            box(u + 5, door + 4, 3, base - door - 4, '#e0dfd4');
            box(u + 62, door, 5, base - door, '#858277');
            box(center - 21, door + 15, 42, 17, '#8a877d');
            box(center - 20, door + 15, 40, 15, '#232326');
            platformLabel(tile, i === 1 ? '8994' : '8995', center, door + 22.5, 12.5, '#fffeea');
            tile(disc(center, door + 54, 18), '#eeeede', .65);
            tile(disc(center - 5, door + 49, 6.5), '#253857', .7);
            platformLabel(tile, 'MTA', center - 5, door + 49, 3.6, '#eeeede');
            platformLabel(tile, 'NEW YORK CITY', center, door + 59, 2.4, '#353849');
            platformLabel(tile, 'SUBWAY', center - 5, door + 63, 2.4, '#353849');
            continue;
        }
        box(u + 1, door + 1, 65, base - door - 1, '#bcbcb2', .3);
        box(u + 2, door + 1, 2, base - door - 1, '#e5e1cd');
        box(u + 64, door + 1, 2, base - door - 1, '#686763');
        glazing(tile, u + 7, door + 4, 53, 69, 3, '#303538');
        const v = door + 69;
        const shine = i % 2 ? 28 : 40;
        tile([[u + 12, door + 9], [u + shine, door + 9], [u + 18, v], [u + 12, v]], '#656967');
        box(u + 12, door + 10, 42, 2.3, '#fff9d0');
        box(u + 39, door + 13, 2, 55, '#827d6b');
        box(u + 11, v - 10, 45, 3.5, '#484b4d');
        box(u + 5, v + 6, 57, 1.5, '#e1e0d6');
    }
}

// The Bergen photograph catches the curved end of a 5 train. Let the side
// of the car recede behind the post instead of repeating the cab on both sides.
function bergenCar({ tile, sign, crop }: WallContext) {
    const box = panel(tile);
    const { x, y, width: w } = sign;
    const cx = x + w + 33, roof = y - 11, base = roof + 49;
    const end = crop.x + crop.width, floor = crop.y + crop.height;
    for (let u = start(cx - 35, 94, crop.x); u < end; u += 94) {
        for (let v = roof; v > crop.y; v -= 40) {
            box(u, v - 40, 94, 40, '#886049', .15);
            box(u, v - 15, 94, 13, '#b69174', .2);
            box(u, v - 5, 94, 2, '#513829', .3);
            box(u + 6, v - 10, 2, 9, '#795947', .3);
            tile(disc(u + 7, v - 6, 1.5), '#fff1c8', .4);
        }
        box(u, roof, 94, 49, '#332327', .1);
        box(u, roof + 11, 94, 24, '#654331', .2);
        box(u, roof + 15, 94, 3, '#412d2b', .2);
        for (let v = base; v < floor; v += 64) box(u, v, 94, 64, '#302024', .1);
        for (const a of [u, u + 48]) {
            box(a, roof, 6, 60, '#bf987a', .3);
            box(a, roof, 1, 60, '#e1c7ac', .35);
            box(a, base - 8, 6, 19, '#473431', .4);
        }
    }
    const left = cx - 26, right = cx + 26;
    // Compress the side panels toward the far end. Anchor the vanishing
    // point to the cab, so a wider frame doesn't change the perspective.
    const sideWall: WallTile = (shape, color, elevation) => tile(shape.map(([a, b]) => {
        const distance = Math.min(1, (left - a) / 175);
        return [a, b + distance * .52 * (roof + 21 - b)];
    }), color, elevation);
    const sidePanel = panel(sideWall);
    for (let u = start(left, 42, crop.x); u < left - .01; u += 42) {
        sidePanel(u, roof + 6, 42, 43, '#473334', .35);
        sidePanel(u, base, 42, 8, '#2d2121', .35);
        sidePanel(u, base + 3, 42, 6, '#956f52', .4);
        sidePanel(u, roof + 6, 42, 2, '#8c705d');
        for (let i = 0; i < 5; i++) sidePanel(u, base - 15 + 2 * i, 42, .55, '#785546', .4);
        for (const v of [u + 1, u + 10, u + 24]) {
            const door = v < u + 24;
            if (door) sidePanel(v, roof + 9, 8.5, 37, '#694d40', .4);
            const width = door ? 7 : 16;
            glazing(sideWall, v + .7, roof + 11, width, 14, .8, '#342b2d');
            sidePanel(v + 2, roof + 13, width - 3, .8, '#be8c60');
            sidePanel(v + 2, roof + 19, width - 3, 1, '#86614d');
        }
    }
    tile([[left, base], [left, roof + 10], [left + 3, roof + 6], [cx - 11, roof + 1], [cx, roof],
        [cx + 11, roof + 1], [right - 3, roof + 6], [right, roof + 10], [right, base]], '#ac8066', .5);
    box(cx - 8, roof + 2, 18, 45, '#37292d');
    box(cx - 8, roof + 2, 18, 9, '#221e20');
    platformLabel(tile, '5', cx - 4, roof + 6, 6, '#f6cb86');
    platformLabel(tile, 'JAMAICA', cx + 4, roof + 5, 2, '#e9c59c');
    platformLabel(tile, '169 ST', cx + 4, roof + 8, 2, '#e9c59c');
    tile(disc(cx, roof + 20, 5), '#a37e64', .65);
    tile(disc(cx, roof + 20, 4.4), '#372f30', .7);
    box(cx - 4.5, roof + 19.5, 9, .85, '#c09c79', .75);
    for (const side of [-1, 1]) {
        const a = side < 0 ? left + 1 : cx + 10;
        box(a, roof + 10, 15, 36, side < 0 ? '#dab69f' : '#835947');
        box(a + 1, roof + 11, 1, 35, '#efcead');
        glazing(tile, a + 1, roof + 11, 13, 14, 1, '#402e2e');
        box(a + 3, roof + 12.5, 5, 11, '#694e43');
        box(a + 2, roof + 27, 11, .7, '#f1ccb0');
        box(a + 12, roof + 27, .7, 15, '#523735');
        for (const v of [roof + 8, roof + 42]) {
            tile(disc(cx + 11 * side, v, 2), '#492f2d', .65);
            tile(disc(cx + 11 * side, v, 1.15), v < base - 10 ? '#fff2d7' : '#f58058', .7);
        }
    }
    box(left, base - 3, 52, 3, '#765541', .65);
    box(left, base - 3, 52, .7, '#d4af8d', .7);
    box(left + 4, base, 44, 8, '#322525');
    for (const a of [left + 5, right - 12]) {
        box(a, base + 1, 7, 9, '#4d3830');
        box(a, base + 1, 7, 1.2, '#8d6953');
    }
    box(cx - 5, base, 10, 5, '#7c6653');
    box(cx - 2, base + 1, 5, 3, '#392924');
}

function platform(context: WallContext, stainless: boolean) {
    const { sign, tile, crop, white } = context;
    const box = panel(tile);
    const { x, y, width: w, height: h } = sign;
    if (stainless) {
        const origin = x + w / 2 - 170;
        for (let i = Math.floor((crop.x - origin) / 340); origin + 340 * i < crop.x + crop.width; i++) {
            forestHillsCar(context, origin + 340 * i, i === 0);
        }
    } else {
        bergenCar(context);
    }
    for (let v = start(y - 60, 120, crop.y); v < crop.y + crop.height; v += 120) {
        box(x - 5, v, w + 10, 120, '#211e1d', 1);
        box(x - 4, v, w + 7, 120, white, 1.1);
        box(x - 4, v, 1, 120, stainless ? '#615348' : '#dbbfab', 1.25);
        box(x + w + 2, v, 1, 120, '#332d2a', 1.15);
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

// The bright opening behind the railing is a train doorway. Draw the
// far side of the car first so the grab poles cross the seat and window.
function fourthStreet({ crop, sign, tile }: WallContext) {
    const { x, y, width: w } = sign;
    const box = panel(tile);
    const end = crop.x + crop.width, floor = crop.y + crop.height;
    const top = y - 13, sill = y + 38;
    for (let u = start(x + w + 1, 86, crop.x); u < end; u += 86) {
        for (let v = top; v > crop.y; v -= 46) {
            box(u, v - 46, 86, 46, '#484338', .15);
            box(u, v - 13, 86, 13, '#f3dabe', .3);
            for (let j = 1; j < 9; j += 1.6) box(u, v - j, 86, .65, '#b18b62', .35);
        }
        for (let v = sill; v < floor; v += 64) box(u, v, 86, 64, '#b3a492', .2);
        box(u, top, 86, sill - top, '#cbb598', .25);
        box(u, top, 86, 8, '#fff9e5', .3);
        box(u, top, 86, 1, '#d3cec1');
        box(u, top + 7, 32, 41, '#dddcd6', .3);
        glazing(tile, u + 1, top + 9, 29, 23, 1.4, '#697074');
        box(u + 4, top + 11, 23, 4, '#bac2c2');
        box(u + 3, top + 32, 27, 4, '#c68c64');
        box(u + 3, top + 36, 27, 2, '#8b5a41');
        box(u + 4, top + 38, 25, 6, '#504a47');
        for (const a of [u + 5, u + 23]) {
            box(a, top + 5, 1.7, 40, '#76726a');
            box(a, top + 5, .75, 40, '#fffdea');
            for (const v of [top + 20, top + 26, top + 32]) {
                tile([[a - 5, v + 3], [a + 1, v], [a + 1, v + 1], [a - 5, v + 4]], '#fffbde', .6);
            }
        }
        box(u + 32, top + 4, 1.5, 44, '#76675a');
        box(u + 34, top + 3, 50, 44, '#e6caa2', .4);
        box(u + 35, top + 3, 1.5, 44, '#fff9df');
        box(u + 82, top + 3, 1, 44, '#988168');
        glazing(tile, u + 41, top + 5, 35, 26, 1.6, '#797870');
        box(u + 44, top + 8, 29, 4, '#f8f6dc');
        box(u + 43, top + 14, 31, 1.5, '#e1ccb0');
        box(u + 60, top + 16, 2, 13, '#cfc9b9');
        box(u, sill - 4, 86, 3, '#5a534e');
        box(u, sill - 1, 86, 1.7, '#f3bf5a');
    }
    // A second green column stands behind the track beam at the left.
    for (let v = start(y - 50, 100, crop.y); v < floor; v += 100) {
        box(x - 49, v, 40, 100, '#242526', .75);
        box(x - 48, v, 22, 100, '#436158', .8);
        box(x - 45, v, 1, 100, '#879181', .88);
        box(x - 41, v, 3, 100, '#27473e', .88);
        box(x - 26, v, 1, 100, '#656860', .88);
        for (let j = 4; j < 100; j += 10) {
            tile(disc(x - 31, v + j, 1), '#253c34', .9);
            tile(disc(x - 31, v + j - .45, .7), '#738878', .95);
            tile(disc(x - 20, v + j, .8), '#464741', .9);
        }
    }
    const base = x + w + 21, foot = sill + 5;
    tile([[base, foot], [base + 96, foot - 96], [base + 96, foot - 73], [base, foot + 23]], '#403d3b', .8);
    for (let i = 0; i < 16; i++) {
        const a = base + i * 6, v = foot - 6 * i;
        box(a, v - 1, 6, 8, '#514e48', .82);
        box(a - .4, v - 1, 6.4, 1, '#aa9372', .85);
        for (const j of [0, 3]) {
            box(a + j, v - 25 - j, i % 5 === 0 && !j ? 2 : .9, 29, '#231f1c', .9);
        }
    }
    for (const v of [foot - 26, foot + 3]) {
        tile([[base, v], [base + 96, v - 96], [base + 96, v - 93], [base, v + 3]], '#2e2924', .94);
        tile([[base, v], [base + 96, v - 96], [base + 96, v - 95.3], [base, v + .7]], '#907e69', .98);
    }
}

function lexingtonStairs({ crop, sign, tile }: WallContext) {
    const { x, y, width: w } = sign;
    const box = panel(tile);
    const end = crop.x + crop.width, floor = crop.y + crop.height;
    for (let u = start(x + w + 23, 77, crop.x); u < end; u += 77) {
        for (let v = start(y - 19, 112, crop.y); v < floor; v += 112) {
            box(u, v, 77, 112, '#1c2020', .15);
            box(u, v, 77, 18, '#454642', .25);
            box(u, v + 4, 77, 2, '#8e8d7e', .35);
            box(u + 12, v + 17, 9, 95, '#343835', .35);
            box(u + 13, v + 18, 1, 94, '#61625a', .4);
            box(u + 38, v + 23, 29, 21, '#444441', .35);
            box(u + 40, v + 25, 25, 17, '#282a2a', .4);
            box(u + 42, v + 27, 21, 2, '#8c8b7d', .45);
        }
    }
    // Each step fills more of the picture as it approaches the platform.
    const landing = y - 9;
    let v = landing;
    for (let i = 0; v < floor; i++) {
        const rise = Math.min(10, 3 + i * .34);
        box(x - 99, v, 99, rise, '#4a4946', .8);
        box(x - 99, v, 99, rise * .18, '#827f74', .84);
        box(x - 99, v + rise * .18, 99, rise * .21, '#292826', .82);
        v += rise;
    }
    tile([[x - 99, landing], [x - 52, landing], [x - 99, landing + 75]], '#202322', .84);
    for (let i = 0; i < 8; i++) {
        const a = x - 57 - 5 * i;
        box(a, landing + 8 * i, 1.35, 12, '#77776c', .86);
    }
    tile([[x - 57, landing], [x - 54, landing], [x - 98, landing + 70],
        [x - 101, landing + 70]], '#353633', .87);
    for (const a of [x - 22, x - 5]) {
        for (const offset of [16, 43, 70]) {
            box(a - .56 * offset, landing + offset, 1.9, 20, '#222421', .88);
            box(a - .56 * offset, landing + offset, .5, 20, '#b09977', .89);
        }
        tile([[a, landing], [a + 3, landing], [a - 53, landing + 100], [a - 56, landing + 100]], '#1b1d1c', .92);
        tile([[a, landing], [a + .7, landing], [a - 55.3, landing + 100], [a - 56, landing + 100]], '#78766d', .93);
    }
    for (let v = start(y - 60, 120, crop.y); v < floor; v += 120) {
        box(x - 110, v, 13, 120, '#222923', .86);
        box(x - 100, v, 1, 120, '#737561', .88);
    }
    box(x - 115, y - 25, 230, 18, '#54544d');
    box(x - 115, y - 20, 230, 9, '#bcb9ab');
    for (let a = x - 110; a < x + 115; a += 7) tile(disc(a, y - 13, .8), '#55544f', .65);
}

function lexingtonBoards({ tile, sign }: WallContext) {
    const box = panel(tile);
    const { x, y, width: w } = sign;
    for (const a of [x - Math.max(81, 100 - w / 2), x + w / 2]) {
        box(a - 48, y - 19, 96, 18, '#151816', 1);
        box(a - 47, y - 19, 94, 16, '#dbd9ce', 1.1);
        platformLabel(tile, a < x ? 'STREET & UPTOWN' : 'ESCALATOR - STREET', a, y - 15, 5.6, '#222420', 1.2);
        platformLabel(tile, a < x ? 'LEXINGTON AVE LINE' : 'IRT DOWNTOWN', a, y - 8, 5.6, '#222420', 1.2);
        if (a >= x) {
            tile([[a - 39, y - 8], [a - 36, y - 11], [a - 33, y - 8],
                [a - 35, y - 8], [a - 35, y - 5], [a - 37, y - 5], [a - 37, y - 8]], '#858578', 1.2);
        }
    }
}

function stairs(context: WallContext, lexington: boolean) {
    const { crop, sign, tile } = context;
    const box = panel(tile);
    const { x, y, width: w } = sign;
    const floor = crop.y + crop.height;
    if (lexington) lexingtonStairs(context);
    else fourthStreet(context);
    const side = lexington ? Math.max(4, (38 - w) / 2) : 10;
    for (let v = start(y - 60, 120, crop.y); v < floor; v += 120) {
        box(x - side - 3, v, w + 2 * side + 6, 120, '#151919', 1);
        box(x - side, v, w + 2 * side, 120, context.white, 1.1);
        box(x - side - 1.5, v, 1.5, 120, '#626865', 1.2);
        box(x + w + side, v, 1.5, 120, '#4c4a42', 1.2);
        for (const a of [x - side / 2, x + w + side / 2]) {
            for (let r = v + 6; r < v + 120; r += 12) {
                tile(disc(a, r, 1.5), '#171819', 1.3);
                tile(disc(a, r - .4, 1.15), '#50524a', 1.5);
            }
        }
    }
    if (!lexington) return;
    lexingtonBoards(context);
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
