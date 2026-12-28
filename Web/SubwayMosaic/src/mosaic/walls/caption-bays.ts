import { rectangle, type Polygon } from '../../rendering/geometry.ts';
import { captionInk } from '../caption.ts';
import { firedNumber } from './eighth-marker.ts';
import { disc, indSquare as pitch, type WallContext, type WallSubject } from './geometry.ts';

interface RepeatedCaption {
    columns: number;
    neighbor?: { text: string; pattern: 'all' | 'alternate' };
    panel?: 'posters' | 'inset';
}

export type CaptionBays = RepeatedCaption | 'greenpointPair' | 'flushingRow' | 'flushingSides';

interface Layout {
    margin?: number;
    preview?: number;
    curb?: number;
    draw(context: WallContext): void;
}

type Foot = (x: number) => number;

export function captionBays(
    { sign, bounds }: WallSubject, bays: CaptionBays | undefined, foot: Foot,
): Layout | undefined {
    if (!bays) return;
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
    if (bays === 'flushingRow') return flushingRow(sign, bottom);
    if (bays === 'flushingSides') return flushingSides(sign, bounds, foot);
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

// The middle board spans two poster widths. The short captions sit
// above the three centers. The fourth space is for a full-size tablet.
// https://www.nycsubway.org/perl/show?24269
// https://commons.wikimedia.org/wiki/File:Flushing_Avenue_-_Queens_Bound_Platform.jpg
const span = 28 * pitch;
const period = 4 * span;
const rows = 10.5;
const half = span + 7.5 * pitch;

function flushingGroup(context: WallContext, center: number, top: number, label: (x: number) => void) {
    const { crop } = context;
    for (const offset of [-span, 0, span]) {
        const cols = offset ? 15 : 31;
        const x = center + offset;
        const left = x - cols * pitch / 2;
        if (left < crop.x + crop.width && left + cols * pitch > crop.x) {
            board(context, left, top, cols, rows);
        }
        label(x);
    }
}

function flushingRow(sign: WallSubject['sign'], bottom: number): Layout {
    const top = bottom + 1.5 * pitch;
    return {
        margin: half + pitch - sign.width / 2,
        preview: top + rows * pitch,
        curb: top + (rows + 4) * pitch,
        draw(context) {
            const { crop, caption } = context;
            const center = sign.x + sign.width / 2;
            const first = Math.floor((crop.x - center + period / 2) / period);
            for (let i = first; center + (i - .5) * period < crop.x + crop.width; i++) {
                flushingGroup(context, center + i * period, top, cx => {
                    if (Math.abs(cx - center) < pitch || !caption || sign.width >= span) return;
                    plate(context, cx - sign.width / 2, sign.y);
                });
            }
        },
    };
}

function flushingSides(sign: WallSubject['sign'], bounds: WallSubject['bounds'], foot: Foot): Layout {
    const left = sign.x + Math.round((bounds.x - sign.x) / pitch) * pitch;
    const end = sign.x + Math.round((bounds.x + bounds.width - sign.x) / pitch) * pitch;
    return {
        curb: sign.y + 17 * pitch,
        draw(context) {
            const { crop } = context;
            for (const side of [-1, 1]) {
                const edge = side < 0 ? left : end;
                const distance = side < 0 ? edge - crop.x : crop.x + crop.width - edge;
                for (let d = span + 19 * pitch; d - half < distance; d += period) {
                    const center = edge + side * d;
                    const y = foot(center) + pitch;
                    flushingGroup(context, center, y + 2.5 * pitch, cx => {
                        firedNumber(context, 'FLUSHING', cx, y, 'indCrosstownCaption');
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
