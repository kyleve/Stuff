import { rectangle } from '../../rendering/geometry.ts';
import { captionInk } from '../caption.ts';
import { disc, indSquare as pitch, type WallContext, type WallSubject } from './geometry.ts';

export interface CaptionBays {
    columns: number;
    neighbor?: { text: string; pattern: 'all' | 'alternate' };
    panel?: 'posters' | 'inset';
}

// Keep the neighbors on the same wall joints through a crop or text
// edit. A suffix may share one square and a space may occupy a whole one.
// The neighboring ink and ground follow the palette, but only the central
// inscription is paintable and belongs in the transparent export.
export function repeatCaption({ sign, crop, caption, fired }: WallContext, { columns, neighbor }: CaptionBays) {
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
        squares.forEach((marks, col) => {
            const x = sign.x + i * step + col * pitch;
            fired(rectangle(x, sign.y, pitch, pitch), caption.field, marks, caption.ink);
        });
    }
}

// Match the depth of the cutout to the actual artwork. Even a
// multi-line name or a new direction strip should leave white tile
// between the lowermost piece and the first poster.
export function panels({ sign, bounds }: WallSubject, bays?: CaptionBays) {
    if (!bays?.panel) return;
    const row = Math.round((bounds.y + bounds.height - sign.y) / pitch);
    const bottom = sign.y + row * pitch;
    switch (bays.panel) {
        case 'posters': return posterBoards(sign.x, bottom + 3 * pitch, bays.columns);
        case 'inset': return framedPanels(sign.x, bottom + 1.5 * pitch, bays.columns);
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

function board({ tile, overhang }: WallContext, x: number, y: number, cols: number) {
    const width = cols * pitch;
    const height = 13 * pitch;
    overhang(rectangle(x, y, width, height), '#17131f', .45, { kind: 'ledge', reach: .38 * pitch });
    tile(rectangle(x, y, width, .065 * pitch), '#52484e', .48, 'plaster');
    tile(rectangle(x, y, .055 * pitch, height), '#352832', .49, 'plaster');
    tile(rectangle(x + width - .065 * pitch, y, .065 * pitch, height), '#0d0b0f', .48, 'plaster');
    for (const row of [.14, 12.86]) {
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
