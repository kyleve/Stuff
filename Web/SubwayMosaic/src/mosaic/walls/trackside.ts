import { random, rectangle, type Point } from '../../rendering/geometry.ts';
import { disc, paintedWall, indSquare as pitch, type Wall, type WallContext, type WallSubject } from './geometry.ts';
import { hudsonPrune, hudsonRetile } from './hudson-terminal.ts';
import { repeatCaption } from './caption-bays.ts';
import { platformWeathering } from './west-platform.ts';
import { lowerLoss, upperLoss } from './west-fourth.ts';
import { boreWall, type Bore } from './bore.ts';
import { trackBed, type TrackBed } from './track-bed.ts';
import { stoneTop } from './stone.ts';

export const trackDetails = { westUpper: upperLoss, westLower: lowerLoss, westPlatform: platformWeathering, hudsonPrune, hudsonRetile };

// Count the squares on the back wall between the two returns.
// At Bedford–Nostrand their spacing is independent of the shorter
// interval between the alternating street names.
// https://commons.wikimedia.org/wiki/File:Bedford_Nostrand_Avenue_Station.jpg
// https://www.nycsubway.org/perl/show?881
type Track = {
    kind: 'track';
    frame?: 'caption' | 'wall';
    bed?: TrackBed;
    skirt: string;
    // Keep the photographed span for short edits. A motif or an
    // added direction moves the lower fittings and their crop together.
    fixedColumns?: number;
};

// A shutter or a service bay interrupts the whole wall. Reserve the
// same span for both the small names and the openings below them.
export interface TrackFitting {
    replacement?: Wall['replacement'];
    blocks?: (left: number, width: number) => boolean;
    draw(context: WallContext, floor: number): void;
}

type Recesses = Track & {
    offset: number;
    columns: number;
    interval: number;
    headroom?: number;
    fitting?: (subject: WallSubject, bottom: number) => TrackFitting;
} & (
    // A dark opening has no tiled back to patch. Count the white
    // courses above the opening separately from its clear height.
    | { opening: { gap: number; rows: number }; recess?: never; detail?: never; plates?: never }
    | { opening?: never; recess?: { rows: number; gap?: number; paint?: string; trim?: 'diagonal' | 'ochre' };
        detail?: keyof typeof trackDetails; plates?: 'patched' | 'alternate' }
);

// A continuous wall has no regular openings. Its fittings follow
// the foot of the tile, so a deeper edit can move them as a group.
export type TrackBays = Recesses | (Track & {
    below: number;
    span: number;
    bed: TrackBed;
    bore: Bore;
    // Pipes follow the tunnel. A projecting partition has its own
    // flat face in front of that curve.
    draw: (face: WallContext, bottom: number, front: WallContext) => void;
    detail?: never;
});

function coursesBelow(bays: TrackBays) {
    if ('bore' in bays) return bays.below;
    const opening = bays.opening ?? bays.recess;
    return opening?.gap === undefined ? 13 : opening.gap + opening.rows;
}

export function trackFoot({ sign, bounds }: WallSubject, bays: TrackBays) {
    // Count entire courses. The irregular outer edge of the black
    // caption can extend a fraction of a joint into the next square.
    const rows = Math.round((bounds.y + bounds.height - sign.y) / pitch);
    return sign.y + (rows + coursesBelow(bays)) * pitch;
}

export interface Recess {
    top: number;
    right: number;
    back: (u: number, v: number) => Point;
}

export function trackBays(subject: WallSubject, bays: TrackBays, bottom: number) {
    const bed = bays.bed && trackBed(subject, bottom + 11.6 * pitch, pitch, bays.bed);
    // Six black squares can be the entire inscription. Show the
    // bay on either side of it when looking across both rails.
    const { sign } = subject;
    const continuous = 'bore' in bays;
    const fitting = continuous ? undefined : bays.fitting?.(subject, bottom);
    const side = continuous ? bays.span : bays.interval;
    const headroom = continuous ? bays.bore.above + 4.5 : bays.headroom;
    const top = headroom === undefined ? undefined : sign.y - headroom * pitch;
    // Recesses start on the grout grid. The F notice instead sits
    // just below the artwork, which can end partway through a row.
    const joint = bottom - coursesBelow(bays) * pitch;
    const span = Math.max(side * pitch, (bed?.mask?.outer ?? 0) - sign.width / 2);
    return {
        blocks: fitting?.blocks, replacement: fitting?.replacement,
        mounts: bays.fixedColumns !== undefined ? {
            right: sign.x + bays.fixedColumns * pitch,
            bottom: continuous ? joint : Math.max(joint, subject.bounds.y + subject.bounds.height),
        } : undefined,
        tiledFace: continuous && bed ? boreWall(bays.bore, bed.view) : undefined,
        mask: bed?.mask, horizon: bed?.view.horizon,
        extent: bed && { x: sign.x - span, width: sign.width + 2 * span, top, bottom: bed.bottom },
        draw(context: WallContext, face: WallContext) {
            const { sign, crop } = context;
            const floor = bed?.floor ?? bottom + side * pitch;
            if (continuous) {
                const period = bays.span * pitch;
                const first = Math.floor((crop.x - sign.x) / period);
                for (let i = first; sign.x + i * period < crop.x + crop.width; i++) {
                    skirt(context, sign.x + (i + .5) * period, period, i, bottom, floor, bays);
                }
                bays.draw(face, bottom, context);
            } else {
                recesses(context, bays, bottom, floor, fitting);
                fitting?.draw(context, floor);
            }
            bed?.draw(context);
        },
    };
}

function skirt(
    { tile, crop }: WallContext, center: number, period: number, i: number, bottom: number, bed: number, bays: Track,
) {
    if (bottom >= crop.y + crop.height) return;
    // The black paint runs a little way up and down the
    // bottom course. Adjacent runs share their endpoints.
    const roll = random(823 + i);
    const edge = Array.from({ length: 124 }, (_, j): Point => [
        center + period * (j / 123 - .5), bottom + (j && j < 123 ? .11 * (roll() - .5) * pitch : 0),
    ]);
    const left = center - period / 2;
    tile([...edge, [center + period / 2, bed], [left, bed]], bays.skirt, .04, bays.bed ? 'plaster' : paintedWall);
    // Where there is no track bed the black paint continues
    // below the wall in whole bays, even on a tall wallpaper.
    if (!bays.bed) {
        for (let y = bed; y < crop.y + crop.height; y += period) {
            tile(rectangle(left, y, period, period), bays.skirt, .04, paintedWall);
        }
    }
}

function recesses(context: WallContext, bays: Recesses, bottom: number, bed: number, fitting?: TrackFitting) {
    const { sign, crop, tile, overhang } = context;
    const origin = sign.x + bays.offset * pitch;
    const period = bays.interval * pitch;
    const width = (bays.columns + (bays.opening ? 0 : .6)) * pitch;
    const floor = crop.y + crop.height;
    const first = Math.floor((crop.x - origin) / period - .5);
    const rows = bays.recess?.rows ?? 8;
    // The older recesses include a quarter course at the head.
    // At Jay the two lips fall on horizontal joints.
    const reveal = (bays.opening?.rows ?? (bays.recess?.gap === undefined ? rows + .25 : rows)) * pitch;
    const top = bottom - reveal;
    const trim = bays.recess?.trim;
    // Start the irregular painted edge below the last tile so
    // black dashes cannot show above the warning stripes.
    const paint = bottom + (trim === 'diagonal' ? 3 : trim === 'ochre' ? 1 : 0) * pitch;
    if (trim && bottom < floor && paint > crop.y) skirtTrim(context, bottom, trim);
    let featured: Recess | undefined;
    for (let i = first; origin + (i - .5) * period < crop.x + crop.width; i++) {
        const center = origin + i * period;
        skirt(context, center, period, i, paint, bed, bays);
        if (center + width / 2 < crop.x || center - width / 2 > crop.x + crop.width) continue;
        if (fitting?.blocks?.(center - width / 2, width)) continue;
        if (bays.plates === 'patched' || (bays.plates === 'alternate' && i % 2)) {
            const u = center - .84 * pitch;
            const v = top - 4 * pitch;
            const plate = (inset: number) => {
                const left = u + inset, y = v + inset;
                const right = u + 1.68 * pitch - inset, base = v + 1.68 * pitch - inset;
                const r = .073 * pitch;
                return [[left + r, y], [right - r, y], [right, y + r], [right, base - r],
                    [right - r, base], [left + r, base], [left, base - r], [left, y + r]] satisfies Point[];
            };
            overhang(plate(0), '#362f2d', .19, { kind: 'ledge', reach: .17 * pitch });
            tile(plate(.041 * pitch), '#555054', .32, 'plaster');
            for (const x of [center - .74 * pitch, center + .74 * pitch]) {
                tile(disc(x, v + .096 * pitch, .038 * pitch), '#332721', .39, 'plaster');
            }
        }
        if (top >= floor) continue;
        if (bays.opening) {
            darkOpening(context, center, top, width, bottom);
            continue;
        }
        const bay = opening(context, center, top, width, bays, reveal, bed);
        if (!i) featured = bay;
        if (bays.plates === 'patched') patch(context, bay, bays.columns, i);
    }
    // Run the repairs across bay boundaries after painting all
    // sections of the black base. Later bays can cover the streaks.
    if (featured && bays.detail) trackDetails[bays.detail].inside(context, featured);
}

// Three courses of red and white ceramic turn into solid black
// at a recess. Each diagonal passes through a pair of corners.
// https://commons.wikimedia.org/wiki/File:Jay_Street_MetroTech_td_12_-_IND.jpg
function skirtTrim({ sign, crop, tile, fired, white }: WallContext, y: number, trim: 'diagonal' | 'ochre') {
    const first = Math.floor((crop.x - sign.x) / pitch);
    for (let i = first; sign.x + i * pitch < crop.x + crop.width; i++) {
        const left = sign.x + i * pitch;
        if (trim === 'ochre') {
            tile(rectangle(left, y, pitch, pitch), '#dfb96f', .12, 'satin');
            continue;
        }
        for (let j = 0; j < 3; j++) {
            const phase = ((i + j) % 4 + 4) % 4;
            const square = rectangle(left, y + j * pitch, pitch, pitch);
            const red = '#d42821';
            if (phase % 2 === 0) tile(square, phase === 0 ? red : white, .12, 'satin');
            else fired(square, white, [{
                color: red, marks: [phase === 1 ? [[0, 0], [1, 0], [0, 1]] : [[1, 0], [1, 1], [0, 1]]],
            }], .12);
        }
    }
}

// At Canal Street the opposite jamb and the underside of the
// lintel are visible against the dark opening beyond the tracks.
// https://www.nycsubway.org/perl/show?119031
function darkOpening({ sign, tile, overhang }: WallContext, center: number, top: number, width: number, bottom: number) {
    const left = center - width / 2, right = center + width / 2;
    const offset = (sign.x + sign.width / 2 - center) / (44 * pitch);
    const side = offset > 0 ? left : right;
    const shift = Math.max(-.69, Math.min(.69, offset)) * pitch;
    const inset = side + shift;
    const foot = bottom + .11 * pitch;
    tile(rectangle(left, top, width, foot - top), '#1c171d', -1, 'plaster');
    if (shift) tile([[side, top], [inset, top + .48 * pitch], [inset, foot], [side, foot]], '#4c4240', -.6, 'cement');
    overhang([[left, top], [right, top], [right + Math.min(0, shift), top + .48 * pitch],
        [left + Math.max(0, shift), top + .48 * pitch]], '#0f0d11', -.23, { kind: 'ledge', reach: .64 * pitch });
}

function opening(
    context: WallContext, center: number, top: number, width: number, bays: Recesses, reveal: number, bed: number,
): Recess {
    const rows = bays.recess?.rows ?? 8;
    const { sign, tile, overhang, white } = context;
    const { columns } = bays;
    const x = center - width / 2;
    const eye = sign.x + sign.width / 2;
    // Foreshorten the side returns toward a fixed point on the
    // platform. An export can reveal either side without moving it.
    const shift = Math.max(-.39, Math.min(.39, (eye - center) / (40 * pitch) + .31));
    const left = (.5 + shift) * pitch;
    const col = (width - pitch) / columns;
    const back = (u: number, v: number): Point => [x + left + u * col, top + (.26 + v * .941) * pitch];
    for (let j = 0; j < rows; j++) {
        for (const side of [0, 1]) {
            const outer = x + side * width;
            const y = top + j * reveal / rows;
            tile([[outer, y], [outer, y + reveal / rows], back(columns * side, j + 1), back(columns * side, j)], '#a1938e', -.5);
        }
        for (let k = 0; k < columns; k++) {
            tile([back(k, j), back(k + 1, j), back(k + 1, j + 1), back(k, j + 1)], white, -1, 'track');
        }
    }
    // Run the paint a little past the uneven edge of the skirt.
    const foot = top + reveal + .125 * pitch;
    const paint = bays.recess?.paint;
    // The yellow paint turns into the bay and continues down to
    // the track bed. Black paint elsewhere stops at the facing.
    // https://www.nycsubway.org/perl/show?5673
    const base = paint || bays.recess?.trim ? bed : foot;
    tile([back(0, rows), back(columns, rows), [x + width, base], [x, base]], paint ?? bays.skirt, -.8, 'plaster');
    if (paint) {
        tile([[x, foot], back(0, rows), [x + left, bed], [x, bed]], paint, -.5, 'plaster');
        tile([back(columns, rows), [x + width, foot], [x + width, bed], [x + left + columns * col, bed]], paint, -.5, 'plaster');
    }
    overhang([[x, top], [x + width, top], back(columns, 0), back(0, 0)], '#271d18', .04, { kind: 'ledge', reach: .58 * pitch });

    return { back, top, right: x + width };
}

function patch({ stencil }: WallContext, { back }: Recess, columns: number, index: number) {
    // The outline left on one square is broken. A darker patch
    // remains in the next bay with narrow streaks below both.
    const roll = random(916 + 73 * index);
    for (let n = 0; n < 48; n++) {
        const a = roll() * 2 * Math.PI;
        const radius = index % 2 ? roll() : .98;
        if (radius > .7 && Math.sin(a) > .09 && roll() < .7) continue;
        const u = columns / 2 + .05 + .43 * radius * Math.cos(a);
        const v = 3.74 + .84 * radius * Math.sin(a);
        stencil(disc(...back(u, v), (.021 + .091 * roll()) * pitch), '#aaa19f');
    }
    for (const u of [.04, .13, .19, columns - .06]) {
        stencil([back(u - .075, 0), back(u + .08, 0), back(u, .43 + 1.92 * roll())], '#866a58');
    }
    for (let n = 0; n < 7; n++) {
        const u = columns / 2 - .41 + roll() * .86, v = 3.26 + roll();
        stencil([back(u, v), back(u + .075, v), back(u, v + .37 + roll() * 1.61)], '#bca79d');
    }
}

// Beyond the rails at 175 Street, the wall turns into the openings and
// white tile continues down the back. At Inwood the openings are dark.
// https://commons.wikimedia.org/wiki/File:IND_175th_Street_Platform.jpg
export function trackOpening(context: WallContext, tiled: boolean) {
    const { crop, sign, white, tile } = context;
    const start = sign.x + Math.floor((sign.width / pitch - 8) / 2 + (tiled ? 5 : 0)) * pitch;
    const top = sign.y + sign.height + (tiled ? 4 : 1) * pitch;
    const bottom = stoneTop(context, pitch);
    // Two captions fit between the openings on these walls.
    const columns = tiled ? 12 : 14;
    const period = 2 * columns * pitch;
    repeatCaption(context, { columns });
    const first = Math.floor((crop.x - start) / period);
    for (let i = first; start + i * period < crop.x + crop.width; i++) {
        const x = start + i * period;
        if (!tiled) tile(rectangle(x, top, 8 * pitch, bottom - top), '#111116', -1);
        for (let y = top; y < bottom - .01; y += pitch) {
            if (tiled) {
                for (let c = 0; c < 8; c++) tile(rectangle(x + c * pitch, y, pitch, pitch), white, -1);
            }
            for (const offset of [0, 7.55]) {
                tile(rectangle(x + offset * pitch, y, .45 * pitch, pitch), tiled ? '#aaa193' : '#575149', -.45);
            }
        }
        tile(rectangle(x, top, 8 * pitch, .21 * pitch), '#39352e', -.6);
    }
}

export function trackside(id: 'inwood' | 'bridge175', { bounds, sign }: WallSubject): Wall {
    const tiled = id === 'bridge175';
    const y = bounds.y - (tiled ? 3 : 1.5) * pitch;
    return {
        grid: 'square', pitch,
        area: {
            x: bounds.x - 3 * pitch, y, width: bounds.width + 6 * pitch,
            height: bounds.y + bounds.height - y + (tiled ? 6 : 1.5) * pitch,
        },
        draw(context) {
            if (tiled) trackOpening(context, true);
            const top = stoneTop(context, pitch);
            const { crop, tile } = context;
            const first = Math.floor((crop.x - sign.x) / pitch);
            for (let i = first; sign.x + i * pitch < crop.x + crop.width; i++) {
                for (let y = top; y < crop.y + crop.height; y += pitch) {
                    tile(rectangle(sign.x + i * pitch, y, pitch, pitch), '#252324');
                }
            }
        },
    };
}
