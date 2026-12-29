import { rectangle } from '../../rendering/geometry.ts';
import { indFrame } from '../ind/frames.ts';
import { colorsFor, type Design } from '../design.ts';
import { bandLine, bandStep, stripeCourses } from '../ind-band.ts';
import { captionInk } from '../caption.ts';
import { indSquare as pitch, type Wall, type WallContext, type WallSubject } from './geometry.ts';
import { stoneTop } from './stone.ts';
import type { ExpressWall } from './catalog.ts';

// The small black 59 uses the same round 5 and 9 as the large
// inlay. The 42 is in the lettering of the older white-on-black tiles.
function number(context: WallContext, x: number, y: number, columbus: boolean) {
    const { text, white, fired } = context;
    const { letters } = bandLine(text);
    const left = x - Math.floor(text.length / 2) * pitch;
    letters.forEach(({ key, glyph }, i) => {
        const center = .5 + (text.length === 2 ? (i ? -.13 : .13) : 0);
        const marks = columbus ? glyph.face.map(shape => shape.map(([u, v]): [number, number] =>
            [center + (u - glyph.width / 2) * .14, .08 + v * .14]))
            : captionInk(key, { style: 'ind', tablet: 'indNumber' });
        fired(rectangle(left + i * pitch, y, pitch, pitch), white, [{ marks, color: '#100e0d' }]);
    });
}

// The opening is centered under a numeral at 59 St. At 42 the numerals
// alternate between openings and the uninterrupted wall between them.
// https://www.nycsubway.org/perl/show?84168
// https://www.nycsubway.org/perl/show?67546
function openings(id: ExpressWall, context: WallContext, y: number) {
    const { sign, tile, crop, text } = context;
    const columbus = id === 'columbusCircle';
    const center = sign.x + Math.floor(sign.width / (2 * pitch) + .001) * pitch;
    const top = y + (columbus ? 2.5 : 6) * pitch;
    const bottom = Math.max(stoneTop(context, pitch), top + 6 * pitch);
    const period = columbus ? 22 : 42;
    const first = Math.floor((crop.x - center) / (period * pitch));
    for (let n = first; center + n * period * pitch < crop.x + crop.width + period * pitch; n++) {
        const x = center + n * period * pitch;
        // A pair of much smaller, reversed numbers flanks the opening.
        if (/^\d{1,4}$/.test(text) && !context.line2 && context.bounds.height <= sign.height + 1) {
            if (columbus) number(context, x + 11 * pitch, y + 2 * pitch, true);
            else for (const side of [-1, 1]) number(context, x + side * 14 * pitch, y + pitch, false);
        }
        if (top >= crop.y + crop.height) continue;
        const span = columbus ? 10 : 8;
        const left = x - span * pitch / 2;
        tile(rectangle(left, top, span * pitch, 8 * pitch), '#60503b', -1);
        tile(rectangle(left, top, span * pitch, .13 * pitch), '#393022', -.5);
        tile(rectangle(left + .36 * pitch, top + .23 * pitch, (span - .72) * pitch, 8 * pitch), '#85766a', -1);
        for (let row = 0; row < 8 && top + row * pitch < crop.y + crop.height; row++) {
            for (let col = 0; col < span; col++) {
                tile(rectangle(left + (.6 + col * (span - 1.2) / span) * pitch, top + (.45 + row) * pitch,
                    (span - 1.2) / span * pitch, pitch), '#c5beb1', -1);
            }
        }
    }
    if (bottom < crop.y + crop.height) {
        const slab = 4 * pitch;
        const start = Math.floor((crop.x - center) / slab);
        for (let i = start; center + i * slab < crop.x + crop.width; i++) {
            for (let row = bottom; row < crop.y + crop.height; row += slab) {
                tile(rectangle(center + i * slab, row, slab, slab), '#161516');
            }
        }
    }
}

export function expressWall(id: ExpressWall, design: Design, { sign, bounds }: WallSubject): Wall {
    const frame = indFrame(design.tablet);
    const inlaid = frame?.form === 'band';
    const columbus = id === 'columbusCircle';
    const colors = inlaid ? colorsFor(design) : { field: columbus ? '#243451' : '#373447', outer: '#0b090a' };
    const stripe = sign.y + (inlaid ? frame.row : -5) * pitch;
    const top = Math.min(stripe - pitch, bounds.y, sign.y) - pitch;
    const bottom = Math.max(bounds.y + bounds.height, sign.y + sign.height + 2 * pitch);
    const margin = (columbus ? 8 : 11) * pitch;
    return {
        grid: 'square', pitch,
        area: { x: bounds.x - margin, y: top, width: bounds.width + 2 * margin, height: bottom - top },
        draw(context) {
            const { tile, crop } = context;
            const start = Math.floor((crop.x - sign.x) / pitch);
            const lines = inlaid && design.line2 ? 2 : 1;
            for (let line = 0; line < lines; line++) {
                const y = stripe + bandStep * pitch * line;
                for (let i = start; sign.x + i * pitch < crop.x + crop.width; i++) {
                    const x = sign.x + i * pitch;
                    if (inlaid && i >= 0 && i < Math.round(sign.width / pitch)) continue;
                    for (const [row, h, material] of stripeCourses) {
                        tile(rectangle(x, y + row * pitch, pitch, h * pitch), colors[material], 0, 'glazed');
                    }
                }
            }
            const baseline = stripe + ((lines - 1) * bandStep + 4) * pitch;
            const below = bounds.y + bounds.height;
            openings(id, context, inlaid ? Math.max(baseline, below - 2 * pitch) : below);
        },
    };
}
