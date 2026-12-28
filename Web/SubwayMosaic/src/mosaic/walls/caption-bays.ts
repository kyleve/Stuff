import { rectangle, type Polygon } from '../../rendering/geometry.ts';
import { captionInk } from '../caption.ts';
import { accessCovers } from './access.ts';
import { firedNumber } from './eighth-marker.ts';
import { disc, indSquare as pitch, type WallContext, type WallSubject } from './geometry.ts';

interface RepeatedCaption {
    columns: number;
    neighbor?: { text: string; pattern: 'all' | 'alternate' };
    panel?: 'posters' | 'inset';
}

type GroupedPosters = { columns: number } & (
    | { group: 'row' }
    | { group: 'sides' | 'left'; name: string; first: number; middle?: 'covers' }
);

export type CaptionBays = RepeatedCaption | 'greenpointPair' | GroupedPosters;

interface Layout {
    margin?: number;
    preview?: number;
    curb?: number;
    draw(context: WallContext): void;
}

type Foot = (x: number) => number;

export function captionBays(
    subject: WallSubject, bays: CaptionBays | undefined, foot: Foot,
): Layout | undefined {
    if (!bays) return;
    const { sign, bounds } = subject;
    if (bays === 'greenpointPair') {
        // In the bench bay only the left caption sits above the step.
        return {
            draw(context) {
                for (const x of [sign.x - 4.5 * pitch, sign.x + sign.width + 4.5 * pitch]) {
                    firedNumber(context, 'GREENPT', x, foot(x), 'indCrosstownCaption');
                }
            },
        };
    }
    // Leave a clear course between any added exit strip and the
    // posters. Keep the boards on the original joints after an edit.
    const bottom = sign.y + Math.round((bounds.y + bounds.height - sign.y) / pitch) * pitch;
    if ('group' in bays) return posterGroup(subject, bays, bottom, foot);
    const { panel, columns, neighbor } = bays;
    const boards = panel === 'posters' ? posterBoards(sign.x, bottom + 3 * pitch, columns)
        : panel === 'inset' ? framedPanels(sign.x, bottom + 1.5 * pitch, columns) : undefined;
    return {
        // A neighboring name can be longer than the edited one.
        margin: neighbor ? (columns + neighbor.text.length + 1) * pitch - sign.width : 0,
        preview: boards?.preview,
        curb: boards?.curb,
        draw(context) {
            repeatCaption(context, bays);
            boards?.draw(context);
        },
    };
}

function plate({ fired, caption }: WallContext, left: number, y: number, squares?: Polygon[][]) {
    if (!caption) return;
    (squares ?? caption.squares).forEach((marks, col) => {
        fired(rectangle(left + col * pitch, y, pitch, pitch), caption.field, marks, caption.ink);
    });
}

// Keep the neighbors on the same wall joints through a crop or text
// edit. A suffix may share one square and a space may occupy a whole one.
// The neighboring ink and ground follow the palette, but only the central
// inscription is paintable and belongs in the transparent export.
export function repeatCaption(context: WallContext, { columns, neighbor }: RepeatedCaption) {
    const { sign, crop, caption } = context;
    if (!caption || caption.squares.length >= columns) return;
    const step = columns * pitch;
    // Bedford and Nostrand alternate. At Broadway the transposition
    // is confined to one caption, even on a very wide wall.
    const other = neighbor && Array.from(neighbor.text, key => captionInk(key, { style: 'ind', tablet: 'indCrosstownCaption' }));
    const width = Math.max(sign.width, (other?.length ?? 0) * pitch);
    const first = Math.ceil((crop.x - sign.x - width) / step);
    for (let i = first; sign.x + i * step < crop.x + crop.width; i++) {
        if (!i) continue;
        const squares = other && (neighbor.pattern === 'all' || i % 2) ? other : caption.squares;
        plate(context, sign.x + i * step, sign.y, squares);
    }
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
    const period = 4 * span;
    const half = span + 7.5 * pitch;
    const rows = 10.5;
    function group(context: WallContext, center: number, label: (x: number) => number) {
        const { crop } = context;
        for (const offset of [-span, 0, span]) {
            const cols = offset ? 15 : 31;
            const x = center + offset;
            const left = x - cols * pitch / 2;
            const top = label(x);
            if (!offset && bays.group !== 'row' && bays.middle === 'covers') {
                accessCovers(context, x, top - .45 * pitch, 12);
            } else if (left < crop.x + crop.width && left + cols * pitch > crop.x) {
                board(context, left, top, cols, rows);
            }
        }
    }
    if (bays.group === 'row') {
        const top = bottom + 1.5 * pitch;
        return {
            margin: half + pitch - sign.width / 2,
            // Leave room for the uneven lower edge and its shadow at zero margin.
            preview: top + (rows + 1) * pitch,
            curb: top + (rows + 4) * pitch,
            draw(context) {
                const { crop, caption } = context;
                const center = sign.x + sign.width / 2;
                const first = Math.floor((crop.x - center + period / 2) / period);
                for (let i = first; center + (i - .5) * period < crop.x + crop.width; i++) {
                    group(context, center + i * period, x => {
                        if (Math.abs(x - center) >= pitch && caption && sign.width < span) {
                            plate(context, x - sign.width / 2, sign.y);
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
                    group(context, edge + side * d, x => {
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
