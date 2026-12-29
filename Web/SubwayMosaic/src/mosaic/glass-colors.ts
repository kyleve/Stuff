import { random, type Material } from '../rendering/geometry.ts';
import { trackPanelFrame, type CanarsieTablet, type Palette } from './design.ts';

type Glazes = Pick<Palette, 'field' | 'trim' | 'outer' | 'rim' | 'accent' | 'letter'>;

function blend(first: string, second: string, amount: number) {
    const a = parseInt(first.slice(1), 16), b = parseInt(second.slice(1), 16);
    return '#' + [16, 8, 0].map(shift =>
        Math.round(((a >> shift) & 255) * (1 - amount) + ((b >> shift) & 255) * amount)
            .toString(16).padStart(2, '0')).join('');
}

// On the Canarsie Line neighboring pieces can be entirely different
// glazes. Use the chosen swatches for both the blends and the solid cuts.
// A separate seed keeps glazing independent of joint and brush positions.
function canarsieColors(
    { field, trim, outer, rim, accent, letter }: Glazes,
    frame: CanarsieTablet,
) {
    const black = blend(field, '#0a0a11', .75);
    const shade = blend(field, black, .32);
    const mid = blend(field, accent, .35);
    const highlight = blend(field, letter, .12);
    const glass = [field, shade, black, mid, highlight, accent];
    if (frame === 'interlocked') {
        // At Montrose an olive block often sits next to a red one, with
        // much brighter cobalt glass in the fine course just inside it.
        const cobalt = blend(field, '#23268a', .61);
        return {
            field: [...glass, cobalt, highlight, mid, blend(black, accent, .57), black, accent],
            outer: [outer, rim, accent, rim, blend(rim, letter, .21), blend(outer, trim, .36), blend(accent, outer, .48)],
            rim: [cobalt, field, black, cobalt, mid, shade],
            trim: [trim, trim, rim, outer, blend(trim, letter, .28), blend(outer, rim, .43), blend(outer, trim, .68)],
            accent: [field, black, accent, black, shade],
        };
    }
    const panel = trackPanelFrame(frame);
    return panel ? {
        field: [field, shade, highlight, shade, field, blend(field, outer, .2)],
        outer: [outer, outer, blend(outer, '#1c130b', .24), blend(outer, rim, .32)],
        rim: [rim, rim, blend(rim, outer, .35), blend(rim, letter, .22)],
        trim: [trim, trim, blend(trim, letter, .17), blend(trim, outer, .58), blend(trim, field, .56)],
        accent: [accent, blend(accent, '#72332b', .72), blend(accent, field, .61), blend(trim, accent, .6), blend(accent, '#89a8b4', .67)],
    } : {
        field: frame === 'mosaicPier' ? [black, accent, shade, rim, outer, field, black, highlight, field] :
            [...glass, field, shade, mid, blend(black, accent, .57), field, shade, mid, field, field],
        outer: [outer, outer, blend(outer, '#1e1711', .15), blend(outer, rim, .23), blend(outer, trim, .22), blend(outer, accent, .4)],
        rim: [rim, rim, rim, blend(rim, trim, .45), blend(rim, letter, .35)],
        trim: [trim, trim, trim, blend(trim, letter, .24), blend(rim, trim, .4), blend(outer, trim, .58)],
        accent: [black, shade, shade, mid, field],
    };
}

// Both green courses contain celadon, olive and pale yellow pieces.
// https://commons.wikimedia.org/wiki/File:Prince_Street_Station_Mosaic_Tile.jpg
function dualColors({ trim, accent, letter, outer }: Glazes) {
    return {
        trim: [
            trim, trim, blend(trim, accent, .42), blend(trim, outer, .64),
            blend(trim, letter, .34), blend(trim, '#88b6ae', .59), blend(trim, outer, .38),
        ],
    };
}

// The same navy appears near-black or violet on adjacent pieces.
// https://commons.wikimedia.org/wiki/File:NYC,_Canal_St.jpg
function canalColors({ field, trim, outer, rim, letter, accent }: Glazes) {
    return {
        field: [field, field, blend(field, accent, .57), blend(field, '#fff3b9', .36), blend(field, '#bb7d23', .32)],
        trim: [trim, trim, blend(trim, '#53715e', .54), blend(trim, '#b7d8c3', .5)],
        outer: [outer, outer, blend(outer, rim, .53), blend(outer, '#2c1520', .28)],
        rim: [rim, rim, blend(rim, outer, .42), blend(rim, accent, .49)],
        accent: [accent, blend(accent, rim, .45), blend(accent, field, .51)],
        letter: [letter, letter, letter, blend(letter, '#0a0912', .76), blend(letter, '#666396', .56)],
    };
}

// A few dark blue pieces break up the green courses, while
// the narrow border alternates between sage and lavender glass.
// https://commons.wikimedia.org/wiki/File:Christopher_Street_Sheridan_Square_Mosaic_Tile.jpg
function sheridanColors({ field, trim, outer, rim, letter, accent }: Glazes) {
    return {
        field: [field, field, field, field, field, blend(field, outer, .64), blend(field, '#140e11', .32), blend(field, trim, .17)],
        outer: [outer, blend(outer, '#191c45', .38), blend(outer, rim, .38), blend(outer, field, .74)],
        rim: [rim, blend(rim, outer, .64), blend(rim, trim, .55), blend(rim, '#686592', .63)],
        trim: [trim, blend(trim, rim, .65), blend(trim, '#87839c', .66), blend(trim, letter, .25)],
        letter: [letter, letter, blend(letter, accent, .49), blend(letter, '#fff2bc', .22)],
    };
}

// The slate surround breaks into olive and turquoise patches
// between the muted copper diamonds.
// https://commons.wikimedia.org/wiki/File:Spring_Street_IRT_005.jpg
function springColors({ outer, rim, trim, accent, letter }: Glazes) {
    return {
        outer: [outer, outer, blend(outer, '#787556', .52), blend(outer, '#456c71', .6), blend(outer, trim, .29)],
        trim: [trim, trim, blend(trim, '#34372b', .45)],
        rim: [rim, blend(rim, '#988075', .39), blend(rim, letter, .42)],
        accent: [accent, accent, blend(accent, '#8a492f', .48), blend(accent, letter, .47)],
    };
}

export function mixedGlass(colors: Glazes, frame: CanarsieTablet | 'dual' | 'canal' | 'sheridan' | 'springVine', seed = 3830) {
    const draw = random(seed);
    const pools: Partial<Record<Material, string[]>> = frame === 'dual' ? dualColors(colors)
        : frame === 'springVine' ? springColors(colors)
        : frame === 'canal' ? canalColors(colors) : frame === 'sheridan' ? sheridanColors(colors) : canarsieColors(colors, frame);
    return (material: Material) => {
        const pool = pools[material];
        if (pool) return pool[Math.floor(draw() * pool.length)];
    };
}
