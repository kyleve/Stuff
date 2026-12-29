import { glassTile, random, rectangle, type PlaceTile, type Point } from '../../rendering/geometry.ts';
import { bay, bayFace, broadwaySize, frieze, ornament, pendant, upright, whiteCourses } from '../broadway.ts';
import { broadway, colorsFor, type Design } from '../design.ts';
import { disc, indSquare, type Wall, type WallContext, type WallSubject } from './geometry.ts';
import { vault } from './vault.ts';
import { trackBed } from './track-bed.ts';

// The historic panel contains the entire center bay and its two
// neighbors. With lettering, two copies of that center bay move
// outwards to leave room for the sign and any artwork below it.
export function broadwayWall(subject: WallSubject, design: Design): Wall {
    const { bounds, sign } = subject;
    const historic = design.tablet === 'panel';
    const height = historic ? broadwaySize.height : Math.max(116, bounds.height + 40);
    const scale = height / broadwaySize.height;
    const span = bay * scale;
    // Reserve whole bays for the name and keep at least one
    // white tile between the frame and the nearest post.
    const count = historic ? 3 : 2 + Math.ceil((bounds.width + 18 * scale) / span);
    const width = count * span;
    const left = historic ? 0 : bounds.x + (bounds.width - width) / 2;
    const top = historic ? 0 : bounds.y + (bounds.height - height) / 2 - 3.5 * scale;
    const area = historic ? bounds : { x: left, y: top, width, height };
    const colors = colorsFor(historic || design.tablet === 'broadway' ? design : broadway);
    const finish = { surface: 'smalti', glass: glassTile(scale, .059) } as const;
    const pitch = upright * scale;
    const skirt = Math.max(top + 190.5 * scale, bounds.y + bounds.height + pitch);
    // The platform is across the tracks. Use the height of an
    // upright brick for the six-inch courses in the track model.
    const course = 2 * pitch;
    const bays = { left, top, scale, width, historic, skirt };
    const tracks = design.fullPlatform && trackBed(subject, skirt + 4.8 * course, course, {
        distance: 42, channel: 'dry', paving: '#494036',
    });
    const ceiling = top - 26 * scale;
    return {
        area, grid: 'uprightBrick', pitch,
        platform: { ...area, y: ceiling, height: skirt + 13 * scale - ceiling },
        mount: tracks ? context => {
            const roof = vault(context, {
                span: span / indSquare, offset: (left + span / 2 - sign.x - sign.width / 2) / indSquare,
                height: (sign.y - top + 6 * scale) / indSquare,
                finish: 'black', rib: 'flush',
            }, tracks.view.horizon);
            steelwork(context, bays, tracks.floor, roof.atBeam);
            tracks.draw(context);
        } : undefined,
        draw({ tile, white, crop }) {
            const place: PlaceTile = (points, material, elevation) => {
                const shape = points.map((point): Point => {
                    const [x, y] = bayFace(point);
                    return [left + x * scale, top + y * scale];
                });
                if (material === 'porcelain') tile(shape, white);
                else tile(shape, colors[material], elevation, finish);
            };
            const x = Math.floor((crop.x - left) / pitch);
            const end = Math.ceil((crop.x + crop.width - left) / pitch);
            // Carry the outermost vertical bricks past the crop so
            // adding a margin cannot change the length of a visible one.
            const start = tracks ? -5 : Math.min(-1, Math.floor((crop.y - top) / pitch) - 2);
            const bottom = tracks ? Math.ceil((skirt - top) / pitch) + 1
                : Math.max(38, Math.ceil((crop.y + crop.height - top) / pitch) + 2);
            whiteCourses(x, end, start, 1, place);
            whiteCourses(x, end, 37, bottom, place);
            const sides = historic ? [[x, 0], [60, end]] : [[x, end]];
            for (const [first, last] of sides) {
                whiteCourses(first, last, 4, 35, place);
                frieze(Math.floor(first * upright), Math.ceil(last * upright), place);
            }
            if (!historic) {
                ornament(bay / 2, place);
                ornament((count - .5) * bay, place);
            }
            for (let i = Math.floor(x / 20); i * 20 < end; i++) {
                if (i < 0 || i >= count) pendant((i + .5) * bay, place);
            }
        },
    };
}

interface Bays {
    left: number;
    top: number;
    scale: number;
    width: number;
    historic: boolean;
    skirt: number;
}

// At 72 St the riveted columns cross the frieze. Each diagonal
// brace runs from a plate on the wall to the underside of a beam.
// https://commons.wikimedia.org/wiki/File:72nd_Street_IRT_9259.JPG
// https://commons.wikimedia.org/wiki/File:72nd_Street_IRT_9262.JPG
function steelwork(
    { tile, crop, overhang }: WallContext, { left, top, width, scale, historic, skirt }: Bays,
    floor: number, atBeam: (x: number) => Point,
) {
    const middle = left + width / 2;
    const span = bay * scale;
    const cut = (x: number, y: number, w: number, h: number) =>
        rectangle(middle + x * scale, top + y * scale, w * scale, h * scale);
    const end = crop.x + crop.width;
    const start = Math.floor((crop.x - left) / span);
    for (let i = start; left + i * span < end; i++) {
        const x = left + i * span;
        const dice = random(85 + i);
        const edge = Array.from({ length: 61 }, (_, j): Point => {
            const across = j / 60;
            const rise = 11 * across * (1 - across) + (dice() - .5) * .48;
            return [x + across * span, skirt - rise * scale];
        });
        tile([...edge, [x + span, floor], [x, floor]], '#39332b', .36, 'plaster');
        if (!historic) continue;
        overhang(cut((i - 1.5) * bay, 25.11, bay, 1.21), '#1c1916', 1.13, { kind: 'rail', drop: 1.24 * scale });
        tile(cut((i - 1.5) * bay, 25.19, bay, .21), '#52463b', 1.2, 'steel');
    }
    if (historic) {
        tile(cut(-5.18, 5.25, 10.36, 8.5), '#635741', .12, 'steel');
        for (const [r, ink] of [[3.83, '#41382c'], [3.05, '#1f150d'], [2.5, '#070605']] as const) {
            tile(disc(middle, top + 9.35 * scale, r * scale), ink, .15, 'plaster');
        }
    }
    // On an adapted panel leave the middle bay open as the
    // lettering grows. The outer posts flank the two ornaments.
    const inner = historic ? span / 2 : width / 2 - span;
    for (const side of [-1, 1]) {
        const extent = side < 0 ? middle - crop.x : end - middle;
        for (let d = inner; d < extent + 10 * scale; d += span) {
            const x = middle + side * d;
            const at = (u: number, v: number): Point => [x + side * u * scale, top + v * scale];
            const post = (u: number, y: number, w: number, h: number) =>
                rectangle(...at(side < 0 ? u + w : u, y), w * scale, h * scale);
            const height = (floor - top) / scale;
            overhang(post(-4.21, -6, 8.42, height + 6), '#201c18', .98,
                { kind: 'upright', reach: 4.8 * scale, side: side < 0 ? 'right' : 'left' });
            tile(post(-3.98, -6, 7.83, height + 6), '#302c29', 1.12, 'steel');
            tile(post(-4.01, -6, .42, height + 6), '#4c4641', 1.17, 'steel');
            tile(post(3.02, -6, .78, height + 6), '#191410', 1.19, 'steel');

            // Four round rivets catch the light around the end of the web.
            tile(post(-4.47, 26.84, 8.94, 11.28), '#121110', 1.29, 'plaster');
            tile(post(-4.31, 26.98, 8.62, 10.6), '#3e3d3b', 1.38, 'steel');
            for (const u of [-2.37, 2.37]) {
                for (const v of [30.3, 35.01]) {
                    tile(disc(...at(u, v + .3), 1.42 * scale), '#121212', 1.58, 'plaster');
                    tile(disc(...at(u, v), 1.17 * scale), '#272627', 1.93, 'steel');
                    tile(disc(...at(u - .32, v - .46), .55 * scale), '#6e6c66', 2.06, 'steel');
                }
            }
            const beam = (u: number) => atBeam(x + u * side * scale);
            const [cx, cy] = beam(0);
            const foot = Math.abs(beam(5.54)[0] - cx);
            tile(rectangle(cx - foot, cy - .55 * scale, 2 * foot, 2.04 * scale), '#181713', 1.71, 'steel');
            const brace = (a: number, b: number, y: number) => [at(a, y), at(b, y), beam(b), beam(a)];
            tile(brace(-4.54, 4.54, 27.15), '#0d0b09', 1.78, 'plaster');
            tile(brace(-4.22, -3.57, 27.12), '#282727', 1.97, 'steel');
            tile(brace(-.58, .58, 37.74), '#181615', 2.13, 'steel');

            // Handles stand proud of the column. From the far
            // platform their loops project into the adjacent bay.
            if (!historic && d === inner) continue;
            const reach = 4.14 + d / scale * .024;
            for (const v of [107, 125]) {
                tile(post(3.5, v, reach - 3.23, .99), '#181614', 1.64, 'steel');
            }
            tile([at(reach, 107), at(reach + .92, 108.51), at(reach + .92, 124.6),
                at(reach, 125.99), at(reach - .58, 125.1), at(reach - .19, 124.32),
                at(reach - .19, 108.81), at(reach - .58, 107.78)], '#191514', 1.91, 'steel');
            tile(post(reach - .07, 109, .24, 15.1), '#665c52', 2.03, 'steel');
        }
    }
}
