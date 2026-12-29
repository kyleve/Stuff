import { rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { numberInk } from '../ind-numbers.ts';
import { bowl } from '../ind/print-curves.ts';
import { disc, indSquare as pitch, type WallContext } from './geometry.ts';

// Each A3 sign tops a six-piece strip. The crosspiece at 818+50
// tilts clockwise. In 2012 the yellow strip hangs without a blue plate.
// https://commons.wikimedia.org/wiki/File:High_St_wall_vc.jpg
// https://commons.wikimedia.org/wiki/File:High_Street_Brooklyn_Bridge_Station_004.jpg
// https://commons.wikimedia.org/wiki/File:High_Street_Brooklyn_Bridge_Station_014.jpg
export interface TrackMarker {
    address: `${number}+${number}`;
    yellow: number;
    paint: string;
    tilt: number;
    wire?: boolean;
    blue?: { offset: number; enamel: string; repaint?: boolean };
}

function digits(digit: string): Polygon[] {
    switch (digit) {
        case '1': return [rectangle(.362, .081, .25, .84)];
        case '0': {
            const cap = (side: number, r: number) => Array.from({ length: 15 }, (_, i): Point => {
                const a = Math.PI * i / 14;
                return [.5 + r * Math.cos(a), .5 + side * (.259 + .397 * r * Math.sin(a))];
            });
            return [-1, 1].map(side => [
                [.89, .5], ...cap(side, .39), [.11, .5], [.333, .5], ...cap(side, .167).reverse(), [.667, .5],
            ]);
        }
        case '8': return [...bowl(.3, .373, .232, .41, .546), ...bowl(.696, .397, .233, .4, .536)];
        case '+': return [rectangle(.248, .443, .504, .114), rectangle(.391, .375, .218, .25)];
        default: return numberInk(digit, 'penn') ?? [];
    }
}

function bolt({ tile }: WallContext, x: number, y: number) {
    tile(disc(x, y, .073 * pitch), '#272028', 1.18, 'plaster');
    tile(disc(x - .015 * pitch, y - .024 * pitch, .037 * pitch), '#9f9278', 1.25, 'plaster');
}

// On the brighter blue plate only some strokes show through the
// paint. Leave the obscured parts of the inscription unfilled.
function olderInk({ stencil }: WallContext, x: number, foot: number) {
    const smudge = (u: number, v: number, w: number, h: number, marks: Polygon[]) => {
        for (const shape of marks) {
            stencil(shape.map(([a, b]) => [x + (u + w * a) * pitch, foot + (v + h * b) * pitch]), '#b2aebc');
        }
    };
    smudge(.02, -7.12, .57, .769, digits('3'));
    smudge(-.62, -7.1, .53, .73, [[[.03, .94], [.263, .14], [.29, .46], [.18, .94]]]);
    for (const [row, key] of [[0, '8'], [1, '2'], [2, '0'], [3, '+'], [5, '0']] as const) {
        smudge(-.33, -5.29 + .86 * row, .42, .82, digits(key));
    }
}

// The bore bends each course by a different amount. Project both
// edges of a tall metal strip at the joints so it stays behind
// the individual tiles and casts its shadow from the same curve.
function strip(x: number, y: number, width: number, levels: number[]): Polygon {
    const edge = (side: number) => levels.map((v): Point => [x + side * width * pitch / 2, y + v * pitch]);
    return [...edge(1), ...edge(-1).reverse()];
}

export function trackMarkers(context: WallContext, bottom: number, marker: TrackMarker) {
    const { sign, crop, tile, fired, overhang } = context;
    const { blue, yellow, address, tilt, paint } = marker;
    const post = sign.x + yellow * pitch;
    const y = bottom - 4.04 * pitch;
    if (crop.y > y + pitch || crop.y + crop.height < y - 8.7 * pitch) return;
    const visible = (x: number) => x >= crop.x - 1.5 * pitch && x < crop.x + crop.width + 1.5 * pitch;
    if (blue && visible(sign.x + blue.offset * pitch)) {
        const left = sign.x + blue.offset * pitch;
        const plate = (dx: number, dy: number, w: number, h: number) =>
            strip(left + (dx + w / 2) * pitch, y, w, [dy, -7, -6, -5, -4, -3, -2, -1, dy + h]);
        overhang(plate(-.827, -7.53, 1.654, 7.53), '#29242a', .37, { kind: 'upright', reach: .43 * pitch });
        tile(plate(-.797, -7.493, 1.594, 7.46), blue.enamel, .72, 'plaster');
        if (blue.repaint) {
            olderInk(context, left, y);
            // The blue repaint leaves a darker ridge down the middle.
            for (const [w, color] of [[.28, '#173b70'], [.164, '#142d55'], [.062, '#182949']] as const) {
                tile(plate(.04 - w / 2, -7.38, w, 7.25), color, .73, 'plaster');
            }
            tile(plate(-.77, -7.38, .043, 7.14), '#426ba0', .78, 'plaster');
        }
        for (const dy of [-7.38, -.145]) bolt(context, left, y + dy * pitch);
    }
    if (!visible(post)) return;
    const signFace = (half: number, top: number, foot: number, slope = 0): Polygon =>
        [[-half, top], [half, top], [half, foot], [-half, foot]].map(([x, h]) =>
            [post + x * pitch, y + (h + x * slope) * pitch]);
    if (marker.wire) {
        const wire: Polygon = [[-.44, -5.76], [-.524, -4], [-.467, -2.4], [-.508, -.6], [-.48, -.12]];
        tile([...wire, ...wire.map(([x, v]): Point => [x + .069, v]).reverse()]
            .map(([x, h]) => [post + x * pitch, y + h * pitch]), '#1e191c', .46, 'plaster');
    }
    const height = 5.772 / address.length;
    const joints = Array.from({ length: address.length }, (_, row) => -5.81 + row * height);
    overhang(strip(post, y, .67, [-5.9, ...joints, .06]), '#49433f', .59, { kind: 'upright', reach: .31 * pitch });
    for (const [row, digit] of [...address].entries()) {
        const top = joints[row];
        const marks = digits(digit).map(shape => shape.map(([u, v]): Point => [.053 + .894 * u, v]));
        fired(signFace(.285, top, top + height - .006), paint, [{ color: '#1d150f', marks }], .83);
    }
    bolt(context, post, y + .01 * pitch);

    overhang(signFace(.754, -6.68, -5.76, tilt), '#49433f', .79, { kind: 'upright', reach: .28 * pitch });
    const letter: Polygon[] = [
        [[.02, .928], [.164, .07], [.305, .07], [.448, .928], [.335, .928],
            [.238, .304], [.134, .928]], rectangle(.125, .592, .244, .132),
    ];
    const three = digits('3').map(shape => shape.map(([u, v]): Point => [.511 + .48 * u, v]));
    fired(signFace(.613, -6.61, -5.83, tilt), paint, [{ color: '#191114', marks: [...letter, ...three] }], 1);
    for (const offset of [-.655, .655]) bolt(context, post + offset * pitch, y - (6.22 - offset * tilt) * pitch);
}
