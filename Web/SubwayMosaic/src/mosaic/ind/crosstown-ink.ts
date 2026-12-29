import { rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { bowl, curve } from './print-curves.ts';

// The white captions were fired into individual black squares. O is
// circular, D has long flat sides and the uprights flare at the ends.
// https://commons.wikimedia.org/wiki/File:Court_Square_NYC_Subway_IND_Crosstown_Line_Tiles.jpg
// https://commons.wikimedia.org/wiki/File:IND_Crosstown_Fulton_Street_Mosaic_Name_Tablet.jpg
function stem(x: number, top = .085, end = .91): Polygon {
    return [
        [x - .099, top], [x + .099, top], [x + .083, top + .05],
        [x + .083, end - .05], [x + .099, end], [x - .099, end],
        [x - .083, end - .05], [x - .083, top + .05],
    ];
}

function bar(x: number, y: number, width: number) {
    return rectangle(x, y - .08, width, .16);
}

// The bowl on R has almost square corners inside. A shallow
// straight stretch joins the turns on the outside of the stroke.
function loop(x: number, right: number, top: number, bottom: number): Polygon {
    const r = Math.min(.22, .48 * (bottom - top));
    const left = right - r;
    const inner = right - .165;
    const high = top + .16, low = bottom - .16;
    return [
        [x, top], ...curve([left, top], [right - .09, top], [right, top + .09], [right, top + r]),
        ...curve([right, bottom - r], [right, bottom - .09], [right - .09, bottom], [left, bottom]),
        [x, bottom], [x, low],
        ...curve([left, low], [inner - .018, low], [inner, low - .02], [inner, bottom - r]),
        ...curve([inner, top + r], [inner, high + .02], [inner - .018, high], [left, high]), [x, high],
    ];
}

function openRound(end: number): Polygon {
    function arc(r: number) {
        return Array.from({ length: 40 }, (_, i): Point => {
            const a = (43 + (end - 43) * i / 39) * Math.PI / 180;
            return [.51 + r * Math.cos(a), .5 - r * Math.sin(a)];
        });
    }
    return [...arc(.43), ...arc(.267).reverse()];
}

export function crosstownInk(key: string): Polygon[] | undefined {
    switch (key) {
        // 21 St has a small nick at the shoulder of the 1 and a clipped foot on the 2.
        case '1': return [[[.398, .21], [.485, .093], [.595, .093], [.595, .915], [.426, .915], [.426, .267]]];
        case '2': return [[
            ...curve([.14, .26], [.348, -.043], [.82, .052], [.82, .31]),
            ...curve([.82, .31], [.82, .533], [.445, .533], [.373, .746]),
            [.865, .746], [.823, .912], [.126, .912],
            ...curve([.126, .912], [.124, .528], [.653, .434], [.653, .308]),
            ...curve([.653, .308], [.653, .192], [.392, .195], [.261, .379]),
        ]];
        case 'A': return [
            [[.072, .91], [.451, .073], [.55, .073], [.93, .91], [.728, .91],
                [.5, .363], [.273, .91]], bar(.249, .728, .502),
        ];
        case 'B': return [stem(.219), loop(.287, .827, .085, .545), loop(.287, .888, .39, .91)];
        case 'C': return [openRound(317)];
        case 'D': return [stem(.224), loop(.29, .856, .085, .91)];
        case 'E': case 'F': {
            const lines = [stem(.213), bar(.29, .165, .555), bar(.29, .48, .395)];
            if (key === 'E') lines.push(bar(.29, .83, .6));
            return lines;
        }
        case 'G': return [openRound(360), bar(.504, .552, .436)];
        case 'H': return [stem(.215), stem(.785), bar(.29, .49, .42)];
        case 'I': return [stem(.5)];
        case 'J': return [[
            [.693, .085], [.868, .085],
            ...curve([.868, .57], [.868, 1.03], [.204, 1.07], [.124, .624]),
            ...curve([.29, .577], [.336, .84], [.693, .811], [.693, .569]),
        ]];
        case 'K': return [stem(.2),
            [[.241, .477], [.638, .085], [.88, .085], [.5, .476], [.915, .91], [.677, .91], [.241, .492]]];
        case 'L': return [stem(.22), bar(.296, .83, .558)];
        case 'M': return [stem(.172), stem(.828),
            [[.16, .085], [.257, .085], [.5, .543], [.743, .085], [.84, .085], [.84, .271],
                [.543, .792], [.457, .792], [.16, .271]]];
        case 'N': return [stem(.213), stem(.787), [[.128, .085], [.261, .085], [.86, .73], [.872, .91],
            [.748, .91], [.136, .269]]];
        case 'O': return bowl(.5, .431, .43, .62);
        case 'P': return [stem(.214), loop(.286, .876, .085, .616)];
        case 'Q': return [
            ...bowl(.49, .426, .425, .62),
            [[.62, .791], [.751, .69], [.862, .815], [.704, .954]],
        ];
        case 'R': return [stem(.194), loop(.265, .848, .085, .625),
            [[.35, .589], [.59, .589], [.915, .91], [.665, .91]]];
        case 'S': return [[
            ...curve([.754, .32], [.578, .2], [.322, .204], [.322, .307]),
            ...curve([.322, .307], [.322, .449], [.914, .332], [.914, .669]),
            ...curve([.914, .669], [.914, .957], [.472, 1.015], [.096, .814]),
            ...curve([.205, .671], [.395, .827], [.742, .787], [.742, .678]),
            ...curve([.742, .678], [.742, .524], [.152, .663], [.152, .317]),
            ...curve([.152, .317], [.152, .083], [.444, -.026], [.84, .154]),
        ]];
        case 'T': return [[
            [.097, .085], [.903, .085], [.903, .263], [.871, .245], [.129, .245], [.097, .263],
        ], stem(.5, .223)];
        case 'U': return [[
            [.107, .085], [.303, .085], [.291, .133],
            ...curve([.291, .566], [.291, .831], [.709, .831], [.709, .566]),
            [.709, .133], [.697, .085], [.893, .085], [.881, .133],
            ...curve([.881, .566], [.881, 1.054], [.119, 1.054], [.119, .566]), [.119, .133],
        ]];
        case 'V': return [[[.089, .085], [.292, .085], [.505, .643], [.715, .085], [.909, .085], [.554, .919], [.446, .919]]];
        case 'W': return [[
            [.083, .085], [.274, .085], [.357, .462], [.446, .085], [.554, .085], [.644, .462],
            [.726, .085], [.916, .085], [.695, .917], [.59, .917], [.5, .556], [.413, .917], [.306, .917],
        ]];
        case 'X': return [
            [[.075, .085], [.296, .085], [.925, .91], [.704, .91]],
            [[.704, .085], [.925, .085], [.296, .91], [.075, .91]],
        ];
        case 'Y': return [
            [[.076, .085], [.299, .085], [.507, .408], [.717, .085], [.927, .085], [.582, .608], [.417, .608]],
            stem(.5, .55),
        ];
        case 'Z': return [bar(.124, .165, .75), bar(.124, .83, .75), [[.677, .133], [.874, .224], [.322, .839], [.124, .773]]];
    }
}
