import { random, rectangle, type PlaceTile, type Point } from '../../rendering/geometry.ts';
import type { WallContext, WallSubject } from './geometry.ts';

export function viaductArea({ bounds }: WallSubject) {
    return { x: bounds.x - 42, y: bounds.y - 19, width: bounds.width + 84, height: bounds.height + 46 };
}

// The 125 St platform was elevated from the outset. The National Archives
// photograph shows a light sign bolted to a dark open railing in the 1970s.
// https://commons.wikimedia.org/wiki/File:125TH_STREET_ELEVATED_TRAIN_PLATFORM_-_NARA_-_548254.jpg
export function enamelBoard(width: number, height: number, tile: PlaceTile) {
    for (const [d, color, z] of [[0, 'outer', 1], [1.8, 'trim', 2], [2.5, 'rim', 1.4], [3, 'field', 1.6]] as const) {
        tile(rectangle(d, d, width - d * 2, height - d * 2), color, z);
    }
    for (const x of [4.6, width - 4.6]) {
        for (const y of [4.6, height - 4.6]) {
            tile(Array.from({ length: 8 }, (_, i): Point =>
                [x + 0.7 * Math.cos(Math.PI * i / 4), y + 0.7 * Math.sin(Math.PI * i / 4)]), 'trim', 2);
        }
    }
}

export function viaductWall({ crop, bounds, sign, tile, white }: WallContext) {
    const left = crop.x, end = left + crop.width;
    const top = crop.y, floor = crop.y + crop.height;
    const rail = sign.y + sign.height * .6;
    const bottom = bounds.y + bounds.height + 16;
    const iron = '#233333';
    const shadow = '#131d20';
    const glint = '#687674';
    const band = (y: number, h: number, fill: string) => {
        for (let x = Math.floor(left / 120) * 120; x < end; x += 120) tile(rectangle(x, y, 120, h), fill, 1);
    };

    // Keep the skyline and railing anchored to the sign as more of the
    // platform comes into view on either side of a wide export.
    for (let i = Math.floor(left / 42); i * 42 < end; i++) {
        const x = 42 * i;
        const rand = random(39 + 237 * i);
        const roof = rail - 7 - rand() * 33;
        for (let y = roof; y > top; y -= 100) tile(rectangle(x, y - 100, 42, 100), white, .1);
        tile(rectangle(x, roof, 42, bottom - roof), rand() < .5 ? '#aa8573' : '#9a7970', .2);
        tile(rectangle(x, roof, 42, 2), '#63514a', .4);
        for (let y = roof + 4; y < bottom; y += 8) {
            for (let col = 0; col < 6; col++) {
                const u = x + 1.6 + col * 7;
                tile(rectangle(u, y, 3.8, 5), rand() < .24 ? '#b5b3a7' : '#564e4c', .3);
                tile(rectangle(u - .5, y + 5, 4.8, .7), '#c3a798');
            }
        }
    }
    band(rail, bottom - rail, shadow);
    for (let i = Math.floor(left / 12); i * 12 < end; i++) {
        const x = i * 12;
        for (let j = 0; j < 4; j++) tile(rectangle(x + j * 3, rail, 2, bottom - rail), iron, 1);
        for (const side of [-1, 1]) {
            const point = (angle: number, radius: number): Point =>
                [x + 6 + side * (2.5 + radius * Math.cos(angle)), rail - 3.4 + radius * Math.sin(angle)];
            for (let k = 0; k < 10; k++) {
                const a = k * Math.PI / 5, b = a + Math.PI / 5;
                tile([point(a, 1.6), point(a, 2.9), point(b, 2.9), point(b, 1.6)], iron, 1);
            }
        }
    }
    for (const y of [rail - 8, rail, bottom - 5]) {
        band(y, 4, shadow);
        band(y, 1, glint);
        band(y + 1, 1.5, iron);
    }
    const span = sign.width + 24;
    const origin = sign.x - 12;
    for (let i = Math.floor((left - origin) / span); origin + i * span < end + 5; i++) {
        const x = origin + i * span;
        tile(rectangle(x - 3, rail - 13, 6, bottom - rail + 13), shadow, 1);
        tile(rectangle(x - 2, rail - 13, 3, bottom - rail + 13), iron, 1.5);
        for (const y of [rail - 14, rail - 9, bottom - 8]) {
            tile(rectangle(x - 4, y, 8, 2), iron, 2);
            tile(rectangle(x - 4, y, 8, .6), glint, 2);
        }
    }
    for (let y = bottom; y < floor; y += 12) band(y, 12, '#938375');
}
