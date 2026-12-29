import { rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import type { TunnelEdge } from './bore.ts';
import { disc, indSquare as pitch, type WallContext } from './geometry.ts';
import { trackMarkers, type TrackMarker } from './high-plates.ts';
import { closeMarks, highStreetWear, type Wear } from './high-street-wear.ts';
import { conduit } from './track-pipe.ts';
import type { TrackBays } from './trackside.ts';
import { tubeBays } from './tubes.ts';

type Section = {
    across: number;
    clamp: number;
    lining: string;
    radius?: number;
    upper?: 'lit' | 'dark' | 'triple';
    fitting?: 'lamps' | 'bracket' | 'marks' | { marker: TrackMarker; wear: Wear; lower: 'pipe' | 'cables' };
};

// At the lamp above the 2007 tablet each end cap sits in its
// own dark holder beneath the rolled edge of the channel.
// https://www.nycsubway.org/perl/show?74756
function sockets(context: WallContext) {
    const { tile } = context;
    for (const { x, top, period, gap, radius } of tubeBays(context)) {
        tile(rectangle(x, top - 1.68 * pitch, period, .82 * pitch), '#a49188', .61, 'plaster');
        tile(rectangle(x, top - 1.02 * pitch, period, .107 * pitch), '#faebe2', .77, 'plaster');
        for (const side of [-1, 1]) {
            const cap: Polygon = [[.11, -.96], [.9, -.86], [1, -.6], [1, .37], [.84, .94], [.11, .81]];
            const holder = cap.map(([u, v]): Point => [x + side * u * gap / 2, top + v * radius]);
            tile(holder, '#463138', 1.56, 'plaster');
            tile(disc(x + side * .32 * gap, top - .09 * pitch, .074 * pitch), '#837675', 1.69, 'plaster');
        }
        tile(rectangle(x - .53 * pitch, top - 1.03 * pitch, 1.06 * pitch, .51 * pitch), '#2c2026', 1.79, 'plaster');
        tile(disc(x, top + radius, .21 * pitch), '#766966', 1.86, 'plaster');
    }
}

// A red notice and the four fixing holes to its right survive in the
// 2007 view. Only the larger marks on the notice are legible at this scale.
// https://www.nycsubway.org/perl/show?74756
function notice({ sign, tile, overhang }: WallContext, bottom: number) {
    const x = sign.x + 14.84 * pitch, y = bottom - 9.4 * pitch;
    const label = (u: number, v: number, w: number, h: number) =>
        rectangle(x + u * pitch, y + v * pitch, w * pitch, h * pitch);
    overhang(label(-.73, -1.05, 1.46, 2.1), '#887765', .25, { kind: 'ledge', reach: .14 * pitch });
    tile(label(-.68, -.99, 1.36, 2), '#c8b597', .34, 'plaster');
    for (const [u, v] of [[0, -.82], [4, -2.17], [4.91, -2.17], [5.84, -2.23], [4.91, -1.24]]) {
        tile(disc(x + u * pitch, y + v * pitch, .127 * pitch), '#8d715b', -.13, 'plaster');
        tile(disc(x + u * pitch, y + v * pitch, .068 * pitch), '#39302b', -.33, 'plaster');
    }
    for (const [top, width] of [[-.56, 1.06], [-.39, .95], [-.085, .7], [.35, .75], [.62, .62]]) {
        tile(label(-width / 2, top, width, .085), top < 0 ? '#90464b' : '#927967', .48, 'plaster');
    }
}

// A mount projects from the wall below the final H. Its face
// is almost edge-on in the view along the platform.
// https://www.nycsubway.org/perl/show?97202
function bracket({ sign, tile, stencil, overhang }: WallContext, bottom: number) {
    // The upper course is visible again between two dark stretches.
    for (const [start, count] of [[12, 12], [30, 31]]) {
        stencil(rectangle(sign.x + start * pitch, sign.y - 5 * pitch, count * pitch, pitch), '#41392e');
    }
    const x = sign.x + sign.width, y = bottom - 12.95 * pitch;
    const arm = (shape: Polygon): Polygon => shape.map(([u, v]) => [x + u * pitch, y + v * pitch]);
    tile(disc(x - .78 * pitch, y, .28 * pitch), '#61472b', .41, 'plaster');
    overhang(rectangle(x - 1.62 * pitch, y - .17 * pitch, 1.92 * pitch, .34 * pitch),
        '#211918', .72, { kind: 'ledge', reach: .85 * pitch });
    tile(rectangle(x - 1.62 * pitch, y - .166 * pitch, 1.92 * pitch, .084 * pitch), '#544130', .81, 'plaster');
    overhang(arm([[.03, -.97], [.52, -.59], [.52, 1.32], [.03, .94]]),
        '#141016', .93, { kind: 'upright', reach: .96 * pitch });
    tile(arm([[.034, -.931], [.09, -.88], [.09, .97], [.034, .931]]), '#695039', 1.08, 'plaster');
}

// The heavy pipe in the 2012 photograph sits against the bottom
// of the wall before the additional rack of slimmer cables appeared.
// https://commons.wikimedia.org/wiki/File:High_St_wall_vc.jpg
function lowerPipe({ sign, crop, tile }: WallContext, foot: number) {
    if (foot > crop.y + crop.height + pitch || foot < crop.y - 2.7 * pitch) return;
    const step = 26 * pitch;
    const start = sign.x + 6.8 * pitch;
    for (let i = Math.floor((crop.x - start - .36 * pitch) / step); start + i * step < crop.x + crop.width + .36 * pitch; i++) {
        const x = start + i * step;
        const span = (v: number, h: number) => rectangle(x, foot + v * pitch, step, h * pitch);
        tile(span(.7, 1.24), '#1a1412', .4, 'plaster');
        tile(span(.8, .88), '#33261c', .65, 'plaster');
        tile(span(.87, .19), '#3a2e21', .73, 'plaster');
        tile(rectangle(x - .23 * pitch, foot + .52 * pitch, .46 * pitch, 1.54 * pitch), '#291e18', .81, 'plaster');
        tile(disc(x, foot + .68 * pitch, .18 * pitch), '#151010', .95, 'plaster');
    }
}

// Four thin cables and a heavier run below the last white course.
// The steel anchors are twice as far apart as the yellow pipe clamps.
// https://commons.wikimedia.org/wiki/File:High_Street_Brooklyn_Bridge_Station_014.jpg
function cables({ sign, crop, tile }: WallContext, bottom: number, clamp: number) {
    if (bottom > crop.y + crop.height + pitch || bottom < crop.y - 2.7 * pitch) return;
    const step = 28 * pitch;
    const start = sign.x + (clamp - 14) * pitch;
    const first = Math.floor((crop.x - start - 2 * pitch) / step);
    for (let i = first; start + i * step < crop.x + crop.width + 2 * pitch; i++) {
        const x = start + i * step;
        const plate = (u: number, v: number, w: number, h: number, color: string, level: number) =>
            tile(rectangle(x + u * pitch, bottom + v * pitch, w * pitch, h * pitch), color, level, 'plaster');
        plate(-1.45, -.38, 3, .55, '#504644', .32);
        plate(-1.24, -.33, 2.71, .36, '#645b54', .38);
        for (const dx of [-1, .12, 1.21]) tile(disc(x + dx * pitch, bottom - .16 * pitch, .104 * pitch), '#292123', .49, 'plaster');
        for (const v of [.18, .43, .78, 1.05]) {
            plate(0, v, 28, .147, '#171214', .58);
            plate(0, v + .03, 28, .035, '#524944', .7);
        }
        for (let j = 0; j < 28; j += 4) plate(j, .11, .141, 1.18, '#37302c', .78);
        plate(0, 1.22, 28, .67, '#100f10', .48);
        plate(0, 1.3, 28, .42, '#231e1d', .72);
        plate(0, 1.34, 28, .069, '#39322e', .79);
        plate(3.06, 1.15, .22, .79, '#191517', .92);
    }
}

// In 2009 three lines cross the tunnel above the purple band.
// One heavy pipe catches a sharp highlight in 2024 and 2026.
// https://www.nycsubway.org/perl/show?97202
// https://commons.wikimedia.org/wiki/File:High_Street_Brooklyn_Bridge_Station_014.jpg
function tunnelEdge({ lining: paint, upper }: Section): TunnelEdge {
    return {
        paint,
        draw({ tile, overhang }, left, join, span) {
            const rail = (y: number, h: number) => rectangle(left, join + y * pitch, span, h * pitch);
            overhang(rail(-.18, .36), paint, .47, { kind: 'soffit', reach: .38 * pitch });
            tile(rail(.12, .096), '#1a1619', .61, 'plaster');
            const x = left + span / 2;
            if (upper === 'lit' || upper === 'dark') {
                const dark = upper === 'dark';
                tile(rail(-2.36, .89), dark ? '#09090d' : '#433b33', .38, 'plaster');
                tile(rail(-2.28, .51), dark ? '#363035' : '#604f41', .44, 'plaster');
                tile(rail(-2.07, .086), dark ? '#957e73' : '#908279', .52, 'plaster');
                tile(rectangle(x - .138 * pitch, join - 2.53 * pitch, .276 * pitch, 1.12 * pitch),
                    dark ? '#171218' : '#423a35', .64, 'plaster');
            } else if (upper === 'triple') {
                for (const y of [-2.6, -1.91, -1.4]) {
                    tile(rail(y, .35), '#15120e', .37, 'plaster');
                    tile(rail(y + .03, .1), '#4d4335', .47, 'plaster');
                }
                tile(rectangle(x - .14 * pitch, join - 2.81 * pitch, .28 * pitch, 1.91 * pitch), '#332912', .59, 'plaster');
                for (const y of [-2.41, -1.69]) tile(disc(x, join + y * pitch, .143 * pitch), '#e2bd5b', .68, 'plaster');
            } else tile(rail(-.54, .11), '#261f24', .21, 'plaster');
        },
    };
}

// In the 2021 detail the joints look nearly parallel. In the wider
// photographs the courses narrow about 9% by the yellow pipe. Count
// clamps from the editable caption, even in a very wide crop.
export function highTrack(section: Section): TrackBays {
    const { across, clamp, fitting, radius = 13.6 } = section;
    return {
        kind: 'track', frame: 'caption', skirt: '#493f39', below: 14, span: 28,
        fixedColumns: fitting && fitting !== 'marks' ? 4 : undefined,
        bore: { radius, center: 10.8, above: 5, edge: tunnelEdge(section) },
        bed: { distance: 45.3, channel: 'dry', paving: '#85745c', across },
        draw(face, bottom, front) {
            if (fitting === 'lamps') {
                notice(face, bottom);
                sockets(front);
            } else if (fitting === 'bracket') bracket(face, bottom);
            else if (fitting === 'marks') closeMarks(face);
            else if (fitting) {
                highStreetWear(face, bottom, fitting.wear, clamp);
                trackMarkers(face, bottom, fitting.marker);
                if (fitting.lower === 'pipe') lowerPipe(face, bottom);
                else cables(face, bottom, clamp);
            }
            conduit(face, bottom, ['yellow', 3.1, clamp, 14]);
        },
    };
}
