import { rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { noise } from '../../rendering/noise.ts';
import type { Mosaic } from '../layout.ts';
import { eye } from './perspective.ts';
import { disc, indSquare as pitch, limewashed, paintedWall, type PaintCoat, type WallContext } from './geometry.ts';

// Distances are in wall squares. Height is the clearance above
// the name and offset places the center of the nearest arch.
export interface Vault {
    height: number;
    span: number;
    offset: number;
    finish: keyof typeof finishes;
    // Some of the shallow vaults have a narrow, nearly flush rib.
    // https://www.nycsubway.org/perl/show?911
    rib?: 'flush';
    tray?: { height: number; drop: number };
}

const finishes = {
    black: { wall: '#100f0d', reveal: '#1f1d1b', ceiling: '#464642', rib: '#262725', edge: '#555550' },
    iron: { wall: '#130e12', reveal: '#24131c', ceiling: '#38323a', rib: '#342d36', edge: '#494350' },
    amber: { wall: '#43331c', reveal: '#80622a', ceiling: '#9c7c37', rib: '#a88941', edge: '#c49d55' },
    cream: { wall: '#41302a', reveal: '#6a5646', ceiling: '#98825f', rib: '#b39d78', edge: '#cbb391' },
    ivory: { wall: '#846045', reveal: '#a78970', ceiling: '#ddb998', rib: '#e2bd9c', edge: '#f2d2ad' },
    whitewash: { wall: '#92887a', reveal: '#bfb3a6', ceiling: '#f2eaea', rib: '#cec5c2', edge: '#f2e8d7' },
    smoke: { wall: '#22161b', reveal: '#372323', ceiling: '#615856', rib: '#564d4c', edge: '#8f8480' },
    concrete: { wall: '#413437', reveal: '#817977', ceiling: '#b8b1af', rib: '#eee9e5', edge: '#fffaf3' },
};

function section({ height, span, offset, rib }: Vault, middle: number, top: number, horizon = top + eye * pitch) {
    const foot = top - height * pitch;
    const width = span * pitch;
    const center = middle + offset * pitch;
    const flush = rib === 'flush';
    const rise = (flush ? .073 : .14) * width;
    const depth = flush ? .19 : .94;
    const side = (flush ? .38 : .78) * pitch;
    const joint = (t: number) => foot - (flush ? .076 : .32) * pitch - rise * (1 - t * t);
    function jointAt(x: number) {
        const u = (x - center) / width;
        return joint(2 * (u - Math.round(u)));
    }
    return { foot, width, center, rise, joint, jointAt, depth, side, horizon };
}

// An upright fixed beside the end of the inscription can meet
// a different point on the arch when the edited tablet gets wider.
export function vaultJoint(roof: Vault, { sign }: WallContext, x: number) {
    return section(roof, sign.x + sign.width / 2, sign.y).jointAt(x);
}

// The crown can rise more than two courses above the ribs.
// Keep that joint on the wall plane. Looking up from the platform we
// see the underside of each rib widen as it comes towards us.
// https://www.nycsubway.org/perl/show?97213
// https://www.nycsubway.org/perl/show?923
export function vault(context: WallContext, roof: Vault, sightLine?: number) {
    const { sign, crop, overhang, tile } = context;
    const middle = sign.x + sign.width / 2;
    const { foot, width, center, rise, joint, depth, side: radius, horizon } = section(roof, middle, sign.y, sightLine);
    const { tray } = roof;
    const paint = finishes[roof.finish];
    // The dark arches over the tracks at 72 St have a continuous
    // coat of paint. Flaking whitewash would punch black holes in it.
    // https://commons.wikimedia.org/wiki/File:72nd_Street_IRT_9259.JPG
    const coat = roof.finish === 'black' ? paintedWall : limewashed;
    const half = width / 2;
    const first = Math.floor((crop.x - center) / width) - 1;
    const last = Math.ceil((crop.x + crop.width - center) / width) + 1;
    const plaster = (shape: Polygon, color: string, depth: number) => tile(shape, color, depth, 'plaster');
    const beam = foot - 4.6 * pitch;
    for (let i = first; i <= last; i++) {
        const x = center + i * width;
        function underside(inset: number) {
            const curve = Array.from({ length: 23 }, (_, j): Point => {
                const t = j / 11 - 1;
                return [x + t * half, joint(t) - inset * pitch];
            });
            return [...curve, [x + half, beam], [x - half, beam]] satisfies Polygon;
        }
        overhang(underside(0), paint.wall, .2, { kind: 'soffit', reach: 2.63 * pitch });
        plaster(underside(.105), paint.reveal, .28);
        tile(underside(.21), paint.ceiling, .34, { surface: coat.surface, edge: 'curve' });
    }
    // Intersect both edges of the rib with each transverse girder.
    // Their vanishing point stays at eye level when a portrait
    // wallpaper reveals a second or third stretch of ceiling.
    function at(x: number, y: number, depth = 0) {
        return middle + (x - middle) * (horizon - y) / (horizon - foot + depth * pitch);
    }
    // Place the transverse members a bay at a time. Extending
    // one continuous cut would move its highlights across the frame.
    function across(y: number, height: number, color: string, depth: number, surface: PaintCoat | 'plaster' = 'plaster') {
        for (let i = first; i <= last; i++) {
            tile(rectangle(center + (i - .5) * width, y, width, height), color, depth, surface);
        }
    }
    let start = foot, end = beam;
    do {
        const lower = start === foot;
        if (!lower) across(end, start - end, paint.ceiling, .34, coat);
        for (let i = first; i <= last; i++) {
            const x = center + (i - .5) * width;
            const a = x - radius, b = x + radius;
            const face = (left: number, right: number): Polygon => [
                [at(left, start), start], [at(right, start), start], [at(right, end), end], [at(left, end), end],
            ];
            const side = x < middle ? b : a;
            const inner = lower ? foot - depth * pitch : start;
            plaster([[at(side, start), start], [at(side, inner, depth), inner],
                [at(side, end, depth), end], [at(side, end), end]], paint.reveal, .63);
            if (lower) overhang(face(a, b), paint.rib, .94, { kind: 'soffit', reach: 1.67 * pitch });
            else plaster(face(a, b), paint.rib, .94);
            plaster(face(a + .042 * pitch, a + .117 * pitch), paint.edge, .98);
        }
        start = end;
        end -= .8 * (horizon - end);
    } while (start > crop.y);
    for (let y = beam; y + .09 * (horizon - y) > crop.y; y -= .8 * (horizon - y)) {
        const step = horizon - y;
        across(y - .025 * step, .115 * step, paint.wall, 1);
        across(y - .013 * step, .091 * step, paint.rib, 1.08);
        across(y + .071 * step, .008 * step, paint.edge, 1.11);
    }
    if (tray) wireway(context, tray, width, center, foot - rise - .54 * pitch);
    // A brace starts on the wall and meets the first transverse
    // beam. Use the same projection as the ribs for this connection.
    return { atBeam: (x: number): Point => [at(x, beam), beam] };
}

// The same curve drives both the crown's joint and its shadow.
export function vaultShade(roof: Vault, mosaic: Pick<Mosaic, 'width' | 'inset' | 'horizon'>) {
    const middle = mosaic.width / 2;
    const { width, center, jointAt, depth: ribDepth, foot, horizon } = section(roof, middle, -mosaic.inset, mosaic.horizon);
    const side = horizon - foot + ribDepth * pitch;
    return (x: number, y: number) => {
        const depth = Math.max(0, (jointAt(x) - y) / pitch);
        // Project back onto the wall to find the ribs on either side.
        // The arc catches less light near the spring of the arch.
        const v = (middle - center + (x - middle) * Math.min(1, side / (horizon - y))) / width;
        const t = 2 * (v - Math.round(v));
        return 12 - 56 * t ** 4 - 70 / (1 + 3 * depth);
    };
}

// The flat ceiling above the Prince Street frieze carries the same
// pitted paint as the curved soffits, without their arch shadows.
export function limewash(x: number, y: number, cloud: number, rough: number, wear: number) {
    const stain = noise(.194 * x, .42 * y) + .48 * noise(.11 * x, .064 * y);
    const flake = Math.max(0, 1.25 * stain + cloud + .39 * rough - .56);
    return wear * (52 * stain - 540 * flake);
}

// A narrow channel hangs on rods below the ribs. Its shadow crosses
// the top line of glass several courses below the channel itself.
// https://commons.wikimedia.org/wiki/File:Myrtle_Willoughby_Avenue_Mosaic_Tile.jpg
function wireway(
    { crop, sign, tile, overhang }: WallContext, { height, drop }: NonNullable<Vault['tray']>,
    period: number, center: number, ceiling: number,
) {
    const y = sign.y - height * pitch;
    const first = Math.floor((crop.x - center) / period) - 1;
    for (let i = first; center + i * period < crop.x + crop.width + period; i++) {
        const x = center + i * period;
        const metal = (u: number, v: number, w: number, h: number, color: string, depth: number) =>
            tile(rectangle(x + u, y + v, w, h), color, depth, 'plaster');
        for (const u of [.061, .16]) {
            metal(u * pitch, ceiling - y, .055 * pitch, y - ceiling - .8 * pitch, '#766452', .97);
        }
        overhang(rectangle(x, y - 1.06 * pitch, period, 1.06 * pitch), '#2f2319', 1.04, { kind: 'rail', drop: drop * pitch });
        for (let j = 0; j < 3; j++) {
            const top = (.32 * j - 1.01) * pitch;
            metal(0, top, period, .28 * pitch, '#83786a', 1.22);
            metal(0, top, period, .033 * pitch, '#bbab99', 1.35);
            tile(disc(x + .12 * pitch, y + top + .18 * pitch, .047 * pitch), '#362e2a', 1.43, 'plaster');
        }
    }
}
