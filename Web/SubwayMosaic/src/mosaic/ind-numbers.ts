import type { Point, Polygon } from '../rendering/geometry.ts';
import { indFrame } from './ind/frames.ts';
import type { Tablet } from './design.ts';

// Each side of a counter is one selectable stroke. Keep the old museum
// figures on their own proportions, including the broader foot of the 1.
// https://commons.wikimedia.org/wiki/File:For_Want_of_a_Nail_155.jpg
function bowl(cy: number, rx: number, ry: number, hole: number, height = hole, cx = .5) {
    const arc = (side: number, inside: boolean) => Array.from({ length: 19 }, (_, i): Point => {
        const angle = Math.PI * i / 18;
        return [cx + rx * (inside ? hole : 1) * Math.cos(angle), cy + side * ry * (inside ? height : 1) * Math.sin(angle)];
    });
    return [-1, 1].map(side => [...arc(side, false), ...arc(side, true).reverse()]);
}

function curve(a: Point, b: Point, c: Point, d: Point): Polygon {
    return Array.from({ length: 21 }, (_, i): Point => {
        const t = i / 20, u = 1 - t;
        const at = (k: number) => u ** 3 * a[k] + 3 * u * u * t * b[k] + 3 * u * t * t * c[k] + t ** 3 * d[k];
        return [at(0), at(1)];
    });
}

// The older 168 tiles have a flared 1, a round shoulder on the 6 and
// flattened counters. The 2 and 5 at 125 have clipped terminals.
// https://commons.wikimedia.org/wiki/File:IND_Eighth_168th_Street_Tile_Caption.jpg
// https://commons.wikimedia.org/wiki/File:125th_Street_Station_001.jpg
export function numberInk(key: string, tablet?: Tablet): Polygon[] | undefined {
    const numerals = indFrame(tablet)?.numerals;
    if (numerals === 'museum') {
        if (key === '1') return [[
            [.33, .205], [.395, .156], [.446, .065], [.593, .065], [.593, .86],
            [.62, .92], [.322, .92], [.35, .867], [.36, .28],
        ]];
        if (key === '8') return [...bowl(.3, .36, .25, .39), ...bowl(.665, .4, .28, .42)];
    }
    // The later black squares at Penn have a blunt, almost horizontal
    // terminal on the 3. The foot of the 4 no longer flares out.
    // https://www.nycsubway.org/perl/show?65826
    if (numerals === 'penn') {
        if (key === '3') return [[
            ...curve([.103, .28], [.163, -.055], [.858, -.006], [.858, .285]),
            ...curve([.858, .285], [.858, .372], [.797, .429], [.703, .46]),
            ...curve([.703, .46], [.842, .492], [.909, .566], [.909, .673]),
            ...curve([.909, .673], [.909, 1.036], [.148, 1.058], [.078, .693]),
            [.298, .657], ...curve([.298, .657], [.345, .84], [.654, .842], [.654, .67]),
            ...curve([.654, .67], [.654, .559], [.559, .522], [.405, .545]),
            [.432, .407], ...curve([.432, .407], [.685, .42], [.679, .205], [.501, .205]),
            ...curve([.501, .205], [.411, .205], [.364, .251], [.34, .318]),
        ]];
        if (key === '4') return [
            [[.063, .585], [.632, .073], [.8, .073], [.602, .352], [.332, .586]],
            [[.602, .35], [.8, .073], [.81, .073], [.81, .924], [.602, .924]],
            [[.063, .585], [.932, .585], [.932, .742], [.063, .742]],
        ];
    }
    if (numerals !== 'eighth' && numerals !== 'penn') return;
    switch (key) {
        case '0': return bowl(.5, .42, .438, .56, .58);
        case '1': return [[
            ...curve([.36, .215], [.417, .19], [.452, .147], [.476, .072]), [.588, .072],
            [.588, .88], [.608, .923], [.377, .923], [.399, .881], [.399, .27],
        ]];
        case '2': return [[
            ...curve([.11, .255], [.33, -.09], [.91, .026], [.875, .327]),
            ...curve([.875, .327], [.852, .55], [.426, .615], [.354, .753]),
            [.916, .744], [.883, .922], [.10, .922],
            ...curve([.10, .922], [.105, .53], [.687, .472], [.674, .307]),
            ...curve([.674, .307], [.664, .185], [.383, .206], [.247, .38]),
        ]];
        case '3': return [[
            ...curve([.161, .17], [.424, -.06], [.86, .053], [.86, .298]),
            ...curve([.86, .298], [.86, .37], [.82, .418], [.78, .445]),
            ...curve([.78, .445], [.89, .492], [.922, .58], [.922, .664]),
            ...curve([.922, .664], [.925, .928], [.422, 1.095], [.096, .719]),
            ...curve([.232, .569], [.302, .83], [.75, .783], [.734, .596]),
            ...curve([.734, .596], [.724, .526], [.647, .494], [.564, .513]), [.506, .397],
            ...curve([.506, .397], [.751, .378], [.731, .218], [.495, .212]),
            ...curve([.495, .212], [.39, .212], [.316, .246], [.291, .301]),
        ]];
        case '4': return [
            [[.09, .596], [.655, .055], [.757, .055], [.594, .317], [.385, .54], [.09, .692]],
            [[.593, .315], [.682, .056], [.76, .056], [.76, .878], [.78, .92], [.578, .92], [.593, .88]],
            [[.087, .596], [.346, .54], [.92, .54], [.92, .711], [.087, .701]],
        ];
        case '5': return [[
            [.142, .081], [.826, .081], [.801, .232],
            ...curve([.801, .232], [.72, .192], [.393, .19], [.291, .211]), [.291, .333],
            ...curve([.291, .333], [.537, .208], [.888, .289], [.89, .584]),
            ...curve([.89, .584], [.89, .935], [.456, 1.064], [.093, .757]),
            ...curve([.175, .617], [.389, .828], [.735, .801], [.733, .577]),
            ...curve([.733, .577], [.717, .409], [.427, .38], [.237, .524]), [.142, .501],
        ]];
        case '6': case '9': {
            const six: Polygon[] = [[
                ...curve([.85, .175], [.555, -.126], [.043, .121], [.08, .55]),
                ...curve([.08, .55], [.082, .719], [.246, .881], [.437, .905]),
                [.333, .661], [.243, .515],
                ...curve([.243, .515], [.24, .267], [.53, .09], [.73, .298]),
            ], ...bowl(.62, .378, .29, .535, .425, .545)];
            return key === '6' ? six : six.map(shape => shape.map(([x, y]) => [1 - x, 1 - y]));
        }
        case '7': return [[
            [.106, .09], [.891, .09], [.891, .204],
            ...curve([.891, .204], [.671, .448], [.497, .755], [.492, .922]),
            ...curve([.282, .922], [.34, .668], [.485, .414], [.622, .252]), [.106, .252],
        ]];
        case '8': return [...bowl(.314, .354, .245, .54, .344), ...bowl(.659, .415, .265, .565, .4)];
    }
}
