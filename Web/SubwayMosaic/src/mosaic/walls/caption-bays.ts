import { rectangle } from '../../rendering/geometry.ts';
import { captionInk, captionLetters, type CaptionLine } from '../caption.ts';
import { inscription, plate } from './markings.ts';
import { chambersBays, type ChambersBay } from './chambers.ts';
import { canalJoint, canalPosts } from './canal-wall.ts';
import { accessCovers } from './access.ts';
import { vaultJoint, type Vault } from './vault.ts';
import { newtownSheets } from './newtown.ts';
import { posterTrace, steinwayPosters } from './steinway-posters.ts';
import { benchPoster } from './bench-posters.ts';
import type { Projection } from './perspective.ts';
import { benchFloor, servicePipe } from './service-pipe.ts';
import { squarePlaques, type SquarePlaques } from './square-plaques.ts';
import { firedNumber } from './eighth-marker.ts';
import type { TrackFitting } from './trackside.ts';
import { column, disc, indSquare as pitch, type Column, type Wall, type WallContext, type WallSubject } from './geometry.ts';

interface RepeatedCaption {
    columns: number;
    // Across the tracks at West 4 St, the two inscriptions in a
    // 42-square bay can be 22 squares apart, then 20.
    alternateOffset?: number;
    neighbor?: { text: string; pattern: 'all' | 'alternate' };
    panel?: 'posters' | 'inset' | 'steinway';
}

type GroupedPosters = { columns: number } & (
    | { group: 'row'; partner?: { text: string; board: 'wide' | 'narrow' } }
    | { group: 'sides' | 'left'; name: string; first: number; middle?: 'covers' }
    | { group: 'four'; name: string; first: number; spacing: number; posters?: 'newtown' }
);

interface CaptionPair {
    gap: number;
    covers: { center: number; spacing: number };
}

interface FlankingCaptions {
    left: string;
    right: string;
    gap: number;
}

interface StreetBays {
    streetGap: number;
    posters: 'empty' | 'steinway2009';
}

interface BrickNumbers {
    badge: string;
    centers: readonly Column[];
}

interface ServiceBay {
    nameAfter: number;
    spacing: number;
    year: 2007 | 2022;
}

export type CaptionBays = { chambers: ChambersBay } | { canal: 1999 | 2011 | 2013 } | SquarePlaques | BrickNumbers | ServiceBay | StreetBays | RepeatedCaption | FlankingCaptions | GroupedPosters | CaptionPair;

interface Layout {
    replacement?: Wall['replacement'];
    margin?: { left: number; right: number };
    preview?: number;
    curb?: number;
    draw(context: WallContext, bottom: number, blocks?: TrackFitting['blocks']): void;
    mountToVault?(context: WallContext, view: Projection, roof: Vault): void;
}

type Foot = (x: number) => number;

export function captionBays(subject: WallSubject, bays: CaptionBays | undefined, foot: Foot): Layout | undefined {
    if (!bays) return;
    const { sign, bounds } = subject;
    if ('chambers' in bays) return {
        draw(context, bottom) {
            repeatCaption(context, chambersBays(context, bottom, bays.chambers));
        },
    };
    if ('canal' in bays) {
        if (bays.canal === 1999) return {
            draw(context, bottom) {
                canalPosts(context, bottom);
                repeatCaption(context, { columns: 14 }, foot);
            },
        };
        const joint = canalJoint(subject, bays.canal);
        return {
            margin: joint.margin,
            draw(context, bottom) {
                joint.draw(context, bottom);
                if (!context.caption) return;
                // Beyond the repair, names recur every 14 squares.
                // Skip occupied bays for a long replacement name.
                const period = Math.ceil((context.caption.squares.length + 1) / 14) * 14 * pitch;
                const { crop } = context;
                for (let x = sign.x - period; x + sign.width > crop.x; x -= period) plate(context, x, sign.y);
                for (let x = joint.next; x < crop.x + crop.width; x += period) plate(context, x, sign.y);
            },
        };
    }
    if ('plaques' in bays) return squarePlaques(subject, bays, foot);
    if ('year' in bays) return serviceBay(subject, bays, foot);
    if ('streetGap' in bays) return streetBays(subject, bays, foot);
    if ('badge' in bays) {
        // At 167 St the second number follows the step down. Two
        // short courses intervene, then the number sits in the next
        // pair. Reserve a white tile beyond the longest plaque edit.
        // https://www.nycsubway.org/perl/show?835
        const plaques = bays.centers.map(at => {
            const x = sign.x + column(at, sign.width / pitch) * pitch;
            return { x, top: foot(x) + 1.3 * pitch };
        });
        const centers = plaques.map(p => p.x);
        return {
            margin: {
                left: bounds.x - Math.min(...centers) + 3 * pitch,
                right: Math.max(...centers) + 3 * pitch - bounds.x - bounds.width,
            },
            preview: Math.max(...plaques.map(p => p.top)) + 2 * pitch,
            draw(context) {
                for (const { x, top } of plaques) firedNumber(context, context.badge || bays.badge, x, top);
            },
        };
    }
    if ('left' in bays) {
        // Only the left caption at the Greenpoint bench sits above
        // the step. Leave one white square past each inscription.
        const { left, right, gap } = bays;
        const a = sign.x - (gap + left.length / 2) * pitch;
        const b = sign.x + sign.width + (gap + right.length / 2) * pitch;
        return {
            margin: { left: (gap + left.length + 1) * pitch, right: (gap + right.length + 1) * pitch },
            draw(context) {
                firedNumber(context, left, a, foot(a), 'indCrosstownCaption');
                firedNumber(context, right, b, foot(b), 'indCrosstownCaption');
            },
        };
    }
    // Leave a clear course between any added exit strip and the
    // posters. Keep the boards on the original joints after an edit.
    const bottom = sign.y + Math.round((bounds.y + bounds.height - sign.y) / pitch) * pitch;
    if ('covers' in bays) {
        // At Fulton just two captions flank the step. A full-size
        // tablet occupies the next bay. Keep the doors level while
        // the second inscription drops with the lower edge.
        // https://www.nycsubway.org/perl/show?911
        const { gap, covers } = bays;
        const top = bottom + 1.08 * pitch;
        const x = sign.x + sign.width + gap * pitch;
        const end = x + sign.width + pitch;
        return {
            margin: subject.caption && { left: 0, right: end - bounds.x - bounds.width },
            preview: top + 7.5 * pitch,
            curb: top + 11 * pitch,
            draw(context) {
                plate(context, x, foot(x + .5 * pitch) + pitch);
                accessCovers(context, sign.x + covers.center * pitch, top, covers.spacing);
            },
        };
    }
    if ('group' in bays) return posterGroup(subject, bays, bottom, foot);
    const { panel, columns, neighbor } = bays;
    const boards = panel === 'posters' ? posterBoards(sign.x, bottom + 3 * pitch, columns)
        : panel === 'inset' ? framedPanels(sign.x, bottom + 1.5 * pitch, columns)
        : panel === 'steinway' ? steinwayBoards(sign.x, bottom + 1.58 * pitch) : undefined;
    // A neighboring name can be longer than the edited one.
    const margin = neighbor ? (columns + neighbor.text.length + 1) * pitch - sign.width : 0;
    return {
        margin: { left: margin, right: margin },
        preview: boards?.preview,
        curb: boards?.curb,
        draw(context, _bottom, blocks) {
            repeatCaption(context, bays, foot, blocks);
            boards?.draw(context);
        },
    };
}

function streetSquares(name: string) {
    return captionLetters(name).letters.filter(l => l.width)
        .map(l => captionInk(l.key, { style: 'ind', tablet: 'indQueens' }));
}

// The small names beside the Steinway tablets omit ST. Leave one
// course between the stripe and these captions. The posters end near
// the outermost letter unless an added exit needs that space.
// https://www.nycsubway.org/perl/show?1057
// https://www.nycsubway.org/perl/show?107681
function streetBays(
    { sign, bounds, text, line2 }: WallSubject, { streetGap, posters }: StreetBays, foot: Foot,
): Layout {
    const name = [text, line2].filter(Boolean).join(' ');
    const squares = streetSquares(name.replace(/ ST(?:REET)?\.?$/, ''));
    const span = streetGap + squares.length;
    const left = sign.x - span * pitch;
    const right = sign.x + (Math.round(sign.width / pitch) + streetGap) * pitch;
    const end = right + squares.length * pitch;
    const paired = posters === 'steinway2009';
    const start = Math.min(bounds.x - pitch, left + (paired ? .16 : .75) * pitch);
    const finish = Math.max(bounds.x + bounds.width + pitch, end - .16 * pitch);
    return {
        margin: { left: bounds.x - left + pitch, right: end + pitch - bounds.x - bounds.width },
        curb: sign.y + 15 * pitch,
        draw(context) {
            for (const x of [left, right]) inscription(context, x, foot(x) + pitch, squares, '#100e10', '#ede7cf');
            const y = sign.y + 2.62 * pitch;
            if (!paired) return board(context, start - 15 * pitch, y, 15, 11);
            posterTrace(context, start, finish);
            for (const side of ['left', 'right'] as const) {
                const x = side === 'left' ? start - 15 * pitch : finish;
                board(context, x, y, 15, 11);
                steinwayPosters(context, x, y, side);
            }
        },
    };
}

// The short label starts just below the step. Its ordinal
// shares a square and the period on the main tablet is omitted.
// Move the whole bay past an unusually long exit or motif.
function serviceBay(
    { sign, bounds, text, line2 }: WallSubject, { nameAfter, spacing, year }: ServiceBay, foot: Foot,
): Layout {
    const name = [text, line2].filter(Boolean).join(' ');
    const squares = streetSquares(name.replace(/\.$/, '') || name);
    const width = squares.length;
    const edge = bounds.x + bounds.width;
    const after = Math.round(sign.width / pitch) + nameAfter;
    const start = Math.max(after, Math.ceil((edge - sign.x) / pitch) + 1);
    const left = sign.x + start * pitch;
    const y = foot(left + .5 * pitch) + pitch;
    // A long replacement name can span two bays. Skip occupied
    // bays so the next copy stays on the original centers.
    const span = Math.ceil((width + 3) / spacing) * spacing * pitch;
    // Cool replacement squares stand out along two vertical joints
    // and in a short row above the right end of the bench.
    // https://commons.wikimedia.org/wiki/File:46th_St_IND_td_(2022-10-03)_07.jpg
    const columns = Math.round(sign.width / pitch);
    const rows = Math.round(sign.height / pitch);
    const stock = { color: '#dedee0', surface: 'satin' } as const;
    return {
        replacement: year === 2022 ? (column, row) => {
            if ((column === -8 || column === -2) && (row === 1 || row === 6 || row === 10)) return stock;
            const right = column - columns;
            const down = row - rows;
            return (down === 6 && right >= -2 && right <= 5) || (right === 0 && down >= 4 && down <= 7)
                || (right === -1 && down === 7) ? stock : undefined;
        } : undefined,
        margin: { left: 0, right: left + (Math.max(3, width) + 1) * pitch - edge },
        preview: y + 2 * pitch,
        draw(context) {
            for (const x of [left, left + span]) {
                inscription(context, x, y, squares, '#100e10', '#ede7cf');
            }
            const x = left + 6 * pitch, top = y + 2.68 * pitch;
            board(context, x, top, 15, 10.5);
            benchPoster(context, x, top, year);
        },
        mountToVault(context, view, roof) {
            const center = left + 2 * pitch;
            benchFloor(context, view, year);
            servicePipe(context, center, vaultJoint(roof, context, center), view.project(0, 0, 0)[1], year === 2022 ? 'iron' : 'ivory');
        },
    };
}

function lettering(text: string) {
    return Array.from(text, key => captionInk(key, { style: 'ind', tablet: 'indCrosstownCaption' }));
}

// Keep the neighbors on the same wall joints through a crop or text
// edit. A suffix may share one square and a space may occupy a whole one.
// The neighboring ink and ground follow the palette, but only the central
// inscription is paintable and belongs in the transparent export.
export function repeatCaption(
    context: WallContext, { columns, neighbor, preceding, alternateOffset = 0 }: RepeatedCaption & { preceding?: CaptionLine['squares'] },
    foot?: Foot, blocks?: TrackFitting['blocks'],
) {
    const { sign, crop, caption } = context;
    const shift = Math.abs(alternateOffset);
    if (!caption || caption.squares.length >= columns - shift) return;
    const step = columns * pitch;
    // Bedford and Nostrand alternate. At Broadway the transposition
    // is confined to one caption, even on a very wide wall.
    const other = neighbor && lettering(neighbor.text);
    const width = Math.max(sign.width, (other?.length ?? 0) * pitch);
    const first = Math.ceil((crop.x - sign.x - width - shift * pitch) / step);
    for (let i = first; sign.x + i * step - shift * pitch < crop.x + crop.width; i++) {
        if (!i) continue;
        const squares = preceding && i === -1 ? preceding
            : other && (neighbor.pattern === 'all' || i % 2) ? other : caption.squares;
        // Add the half-course offset before scaling. At West 4 the
        // next name starts exactly on the step. Rounding down even
        // slightly would place it under the previous course.
        const x = sign.x + (i * columns + (i % 2 ? alternateOffset : 0)) * pitch;
        if (blocks?.(x, squares.length * pitch)) continue;
        plate(context, x, sign.y + (foot ? foot(x) - foot(sign.x) : 0), squares);
    }
}

// In the view along the patched band the narrower poster frame
// ends below the S. The wider one starts eleven tiles before the
// previous S. Leave the whole group below an added exit.
// https://www.nycsubway.org/perl/show?1058
function steinwayBoards(left: number, top: number) {
    return {
        preview: top + 3.2 * pitch,
        curb: top + 14 * pitch,
        draw(context: WallContext) {
            board(context, left - 37.6 * pitch, top, 21.1, 11);
            board(context, left - 14.12 * pitch, top, 14.47, 11);
        },
    };
}

// The black poster boards come in groups. The wide middle board
// crosses two captions. Its right edge falls below the third letter.
// https://www.nycsubway.org/perl/show?914
// https://www.nycsubway.org/perl/show?916
// https://www.nycsubway.org/perl/show?925
function posterBoards(left: number, top: number, columns: number) {
    const period = 4 * columns * pitch;
    const start = left + (6 - 2 * columns) * pitch;
    return {
        preview: top + 3 * pitch,
        curb: top + 15 * pitch,
        draw(context: WallContext) {
            const { crop } = context;
            const first = Math.floor((crop.x - start) / period);
            for (let i = first; start + i * period < crop.x + crop.width; i++) {
                const x = start + i * period;
                board(context, x, top, 2 * columns - 3);
                board(context, x + 2 * columns * pitch, top, columns - 6);
                board(context, x + (3 * columns - 3) * pitch, top, columns - 6);
            }
        },
    };
}

// The wide board sits between two single ones. The fourth space
// holds a full-size name tablet. Flushing uses 28 columns between
// centers and Classon uses 27.
// https://www.nycsubway.org/perl/show?24269
// https://commons.wikimedia.org/wiki/File:Classon_Av_IND_SB_plat_jeh.jpg
function posterGroup(
    { sign, bounds }: WallSubject, bays: GroupedPosters, bottom: number, foot: Foot,
): Layout {
    const span = bays.columns * pitch;
    const period = bays.group === 'four' ? 6 * bays.spacing * pitch : 4 * span;
    const partner = bays.group === 'row' ? bays.partner : undefined;
    const narrow = partner || bays.group === 'four' ? 15.6 : 15;
    const half = span + narrow * pitch / 2;
    const rows = 10.5;
    function group(context: WallContext, center: number, label: (x: number, wide: boolean) => number) {
        const { crop } = context;
        for (const offset of [-span, 0, span]) {
            const cols = offset ? narrow : 31;
            const x = center + offset;
            const left = x - cols * pitch / 2;
            const top = label(x, !offset);
            if (!offset && 'middle' in bays && bays.middle === 'covers') {
                accessCovers(context, x, top - .45 * pitch, 12);
            } else if (left < crop.x + crop.width && left + cols * pitch > crop.x) {
                board(context, left, top, cols, rows);
                if (bays.group === 'four' && bays.posters === 'newtown') {
                    newtownSheets(context, left, top, cols, rows, offset);
                }
            }
        }
    }
    if (bays.group === 'row') {
        // Each name has one letter per tile. At Clinton–Washington
        // the first letters are 26 columns apart, placing the centers
        // of the seven- and ten-letter captions 27½ squares apart.
        // https://commons.wikimedia.org/wiki/File:From_the_F_Train_td_(2019-10-23)_05_-_Clinton–Washington_Avenues.jpg
        const top = bottom + (partner ? 1.62 : 1.5) * pitch;
        const sideView = partner?.board === 'wide';
        const anchor = sign.x + sign.width / 2;
        const center = sideView ? anchor + span : anchor;
        const other = partner && lettering(partner.text);
        const margin = sideView ? 0 : half + pitch - sign.width / 2;
        return {
            margin: { left: margin, right: margin },
            // A close view of the first name includes just the top
            // of its board. Wider crops still reveal the whole group.
            preview: top + (sideView ? 2 : rows + 1) * pitch,
            curb: top + (rows + 4) * pitch,
            draw(context) {
                const { crop, caption } = context;
                const first = Math.floor((crop.x - center + period / 2) / period);
                for (let i = first; center + (i - .5) * period < crop.x + crop.width; i++) {
                    group(context, center + i * period, (x, wide) => {
                        if (Math.abs(x - anchor) >= pitch && caption && sign.width < span) {
                            const letters = wide === sideView && other ? other : caption.squares;
                            const start = Math.round((x - sign.x) / pitch - letters.length / 2);
                            plate(context, sign.x + start * pitch, sign.y, letters);
                        }
                        return top;
                    });
                }
            },
        };
    }
    // A full-size tablet may have a long exit under it. Measure
    // from the outer edge of both, aligned to the original wall grid.
    const left = sign.x + Math.round((bounds.x - sign.x) / pitch) * pitch;
    const end = sign.x + Math.round((bounds.x + bounds.width - sign.x) / pitch) * pitch;
    return {
        curb: sign.y + 17 * pitch,
        draw(context) {
            const { crop } = context;
            for (const side of bays.group === 'left' ? [-1] : [-1, 1]) {
                const edge = side < 0 ? left : end;
                const distance = side < 0 ? edge - crop.x : crop.x + crop.width - edge;
                for (let d = span + bays.first * pitch; d - half < distance; d += period) {
                    const center = edge + side * d;
                    if (bays.group === 'four') {
                        // At Fulton four labels span three boards. The
                        // central pair straddles the wide one. The next
                        // group follows a full-size tablet two bays wide.
                        // https://commons.wikimedia.org/wiki/File:Fulton_Street_-_Crosstown_Queens_Bound_Platform.jpg
                        for (const i of [-1.5, -.5, .5, 1.5]) {
                            const x = center + i * bays.spacing * pitch;
                            firedNumber(context, bays.name, x, foot(x) + pitch, 'indCrosstownCaption');
                        }
                        group(context, center, x => foot(x) + 3.5 * pitch);
                        continue;
                    }
                    group(context, center, x => {
                        const y = foot(x) + pitch;
                        firedNumber(context, bays.name, x, y, 'indCrosstownCaption');
                        return y + 2.5 * pitch;
                    });
                }
            }
        },
    };
}

function board({ tile, overhang }: WallContext, x: number, y: number, cols: number, rows = 13) {
    const width = cols * pitch;
    const height = rows * pitch;
    overhang(rectangle(x, y, width, height), '#17131f', .45, { kind: 'ledge', reach: .38 * pitch });
    tile(rectangle(x, y, width, .065 * pitch), '#52484e', .48, 'plaster');
    tile(rectangle(x, y, .055 * pitch, height), '#352832', .49, 'plaster');
    tile(rectangle(x + width - .065 * pitch, y, .065 * pitch, height), '#0d0b0f', .48, 'plaster');
    for (const row of [.14, rows - .14]) {
        for (let col = .16; col < cols; col += 5) {
            tile(disc(x + col * pitch, y + row * pitch, .042 * pitch), '#72686c', .61, 'plaster');
        }
    }
}

// At Broadway a half-width black strip encloses a full course
// of green. The white center continues on the wall's tile grid.
// https://commons.wikimedia.org/wiki/File:Broadway_Brodaway_IND_Crosstown.jpg
function framedPanels(left: number, top: number, columns: number) {
    const start = left - 4.5 * pitch;
    const step = columns * pitch;
    const width = columns - 3;
    return {
        preview: top + 12 * pitch,
        curb: top + 14 * pitch,
        draw({ crop, tile }: WallContext) {
            const first = Math.floor((crop.x - start) / step);
            for (let i = first; start + i * step < crop.x + crop.width; i++) {
                const x = start + i * step;
                const put = (u: number, v: number, w: number, h: number, color: string) =>
                    tile(rectangle(x + u * pitch, top + v * pitch, w * pitch, h * pitch), color);
                for (const [offset, rim, color] of [[0, .5, '#0d0d10'], [.5, 1, '#688147']] as const) {
                    const end = width - offset - rim;
                    for (let col = offset; col < width - offset; col++) {
                        put(col, offset, 1, rim, color);
                        put(col, 11 - offset - rim, 1, rim, color);
                    }
                    for (let row = offset + rim; row < 11 - offset - rim; row++) {
                        put(offset, row, rim, 1, color);
                        put(end, row, rim, 1, color);
                    }
                }
            }
        },
    };
}
