import { random, rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { numberInk } from '../ind-numbers.ts';
import { conduit } from './fulton-pipes.ts';
import { disc, indSquare as pitch, type WallContext } from './geometry.ts';
import { plate, warningStripes } from './markings.ts';

type View = 'nassau' | 'corner' | 'front';

// On the straight face the five names start at 1, 22, 43, 64
// and 85. The ten-square recess finishes just before the third F.
// https://commons.wikimedia.org/wiki/File:Fulton_Street_(49038688513).jpg
const interval = 21;
const recess = 10;

export function fultonPartition(view: View) {
    return (wall: WallContext, bottom: number, front: WallContext) => {
        const { sign, crop } = front;
        const middle = view === 'front';
        const right = middle ? sign.x + sign.width + 46 * pitch : sign.x - (view === 'corner' ? 19 : 3) * pitch;
        const left = middle ? sign.x - 43 * pitch : right - 95 * pitch;
        const start = left + 32 * pitch, end = start + recess * pitch;
        // The last two clamps are the ends of the pipe. Drawing
        // a continuous one behind the face would cast a shadow
        // through it and across the back of the recess.
        const first = left - .92 * pitch;
        const last = right + (middle ? 2.16 : 5.73) * pitch;
        const bronze = view === 'nassau';
        const finish = bronze ? 'bronze' : 'yellow';
        const rise = bronze ? 2.68 : 3.18;
        conduit(front, bottom, [finish, rise, (first - sign.x) / pitch, 14.2], -Infinity, first + .14 * pitch);
        conduit(front, bottom, [finish, rise, (last - sign.x) / pitch, 14.2], right + (middle ? .08 : bronze ? 2.72 : 2.16) * pitch);
        outsideNames(wall, view, left, right);
        if (right + 4 * pitch < crop.x || left - 2 * pitch > crop.x + crop.width) return;
        if (!middle) corner(front, right, bottom);
        frontTiles(front, left, right, bottom);
        inset(front, start, bottom);
        if (!bronze) fittings(front, left, bottom);
        // The photographed corner in 1999 has no black caption on
        // the visible part of the projection. In 2010 the last F
        // begins ten squares before its right edge.
        if (view !== 'nassau' && front.caption && front.caption.squares.length < interval) {
            for (let i = 0; i < 5; i++) {
                const x = left + (1 + interval * i) * pitch;
                if ((middle && i === 2) || x + sign.width > right + .01 * pitch) continue;
                if (x < crop.x + crop.width && x + sign.width > crop.x) plate(front, x, sign.y);
            }
        }
        boards(front, left, start, end, right, bottom, bronze);
        if (!bronze) cable(front, bottom, first, left, right, last);
    };
}

function outsideNames(wall: WallContext, view: View, left: number, right: number) {
    const { sign, caption, crop } = wall;
    const period = view === 'nassau' ? 40 : interval;
    if (!caption || caption.squares.length >= period) return;
    const far = crop.x + crop.width;
    const first = view === 'front' ? right + 19 * pitch : sign.x + period * pitch;
    for (let x = first; x < far; x += period * pitch) plate(wall, x, sign.y);
    for (let x = left - 19 * pitch - sign.width; x + sign.width > crop.x; x -= period * pitch) {
        plate(wall, x, sign.y);
    }
}

// The face stops at the last row of black tile. Its lower edge
// covers half the white course that separates the names and trim
// on the surrounding wall.
function frontTiles({ sign, crop, tile, white }: WallContext, left: number, right: number, bottom: number) {
    const start = Math.max(0, Math.floor((crop.x - left) / pitch));
    const top = sign.y - pitch;
    const rows = Math.min(bottom, crop.y + crop.height);
    const stop = Math.min(right, crop.x + crop.width);
    for (let i = start; left + (i + .01) * pitch < stop; i++) {
        const x = left + i * pitch;
        const width = Math.min(pitch, right - x);
        tile(rectangle(x, top, width, .5 * pitch), '#272436', 0, 'streaked');
        tile(rectangle(x, top + .5 * pitch, width, .5 * pitch), white, 0, 'streaked');
        for (let row = 0; sign.y + (row + .01) * pitch < rows; row++) {
            const y = sign.y + row * pitch;
            if (y + pitch < crop.y || (i >= 32 && i < 32 + recess && y > bottom - 13.2 * pitch)) continue;
            tile(rectangle(x, y, width, pitch), white, 0, 'streaked');
        }
    }
}

// Above the pipe, the side of the partition curves away from the
// tiled face. Each course meets the next on the same arc.
// https://www.nycsubway.org/perl/show?733
// https://www.nycsubway.org/perl/show?116078
function corner({ crop, sign, tile, overhang, white, stencil }: WallContext, x: number, bottom: number) {
    if (x < crop.x - 3 * pitch || x > crop.x + crop.width) return;
    const top = sign.y - pitch;
    const edge = (y: number): Point => {
        const t = (y - top) / (bottom - top);
        const depth = (2.47 - 2.36 * (t / .64 - 1) ** 2) * pitch;
        return [x + depth, y - .13 * depth];
    };
    const seam: Point[] = [edge(top)];
    for (let row = -1; sign.y + (row + .01) * pitch < bottom; row++) {
        const y = sign.y + row * pitch;
        const front: Polygon = [[x, y], edge(y), edge(y + pitch), [x, y + pitch]];
        tile(front, row === -1 ? '#2f2733' : white, 0, 'streaked');
        seam.push(edge(y + pitch));
    }
    stencil([[x, top], ...seam, [x, bottom]], '#ccc6be');
    const [end, y] = edge(bottom);
    const base = bottom + 5.6 * pitch;
    overhang([[x, bottom], [end, y], [end, base - .6 * pitch], [x, base]], '#211d21', .39,
        { kind: 'upright', side: 'right', reach: .46 * pitch });
}

function inset({ crop, tile, overhang, stencil, white }: WallContext, x: number, bottom: number) {
    const end = x + recess * pitch;
    const top = bottom - 13.24 * pitch;
    if (end < crop.x || x > crop.x + crop.width || top > crop.y + crop.height) return;
    const side = .974 * pitch, lip = (pitch - side) * recess / 2;
    const rear = bottom - .24 * pitch;
    const soffit = rear - 13 * side;
    for (let row = 0; row < 13; row++) {
        const y = soffit + row * side;
        for (let i = 0; i < recess; i++) {
            tile(rectangle(x + lip + i * side, y, side, side), white, 0, 'streaked');
        }
        for (const direction of [-1, 1]) {
            const a = direction === 1 ? x : end;
            const b = a + direction * lip;
            const v = top + (bottom - top) * row / 13;
            const jamb: Polygon = [[a, v], [b, y], [b, y + side], [a, v + (bottom - top) / 13]];
            tile(jamb, white, 0, 'satin');
            stencil(jamb, direction === 1 ? '#82746d' : '#b2a398');
        }
    }
    overhang([[x, top], [end, top], [end - lip, soffit], [x + lip, soffit]], '#4c4036', .38,
        { kind: 'ledge', reach: .44 * pitch });
    tile(rectangle(x, top, end - x, .087 * pitch), '#302723', .46, 'plaster');
    tile(disc(x + .86 * pitch, rear - 1.56 * pitch, .102 * pitch), '#564a42', .34, 'plaster');
}

// Two brown fasteners are visible near the foot. The streak
// from the joint above the lettering is a stain on the face.
function fittings({ sign, tile, stencil, overhang }: WallContext, left: number, bottom: number) {
    for (const offset of [12.82, 76.33]) {
        const x = left + offset * pitch;
        const y = bottom - 1.53 * pitch;
        tile(disc(x - .09 * pitch, y + .31 * pitch, .109 * pitch), '#462520', .5, 'plaster');
        tile(rectangle(x - .131 * pitch, y - .34 * pitch, .29 * pitch, .59 * pitch), '#703115', .63, 'plaster');
        tile(rectangle(x - .086 * pitch, y - .295 * pitch, .183 * pitch, .44 * pitch), '#a64a19', .71, 'plaster');
    }
    const seam = left + 58 * pitch;
    stencil([[seam - .22 * pitch, sign.y - 1.5 * pitch], [seam + .17 * pitch, sign.y - 1.5 * pitch],
        [seam, sign.y + 3.6 * pitch]], '#dec9bb');
    const x = left + 79 * pitch;
    const y = sign.y - .71 * pitch;
    overhang([[x, y], [x + 1.84 * pitch, y - 3.29 * pitch], [x + 2.16 * pitch, y - 3.29 * pitch],
        [x + .41 * pitch, y]], '#312d30', .36, { kind: 'upright', reach: .29 * pitch });
    tile(disc(x + .26 * pitch, y - .17 * pitch, .094 * pitch), '#90837b', .46, 'plaster');
}

// Each red and white sheet has a separate first stripe. The one
// at the back is slightly shorter and sits higher than its neighbors.
function boards(
    context: WallContext, left: number, start: number, end: number, right: number, bottom: number, flash: boolean,
) {
    const { tile, crop, fired, overhang } = context;
    if (crop.y + crop.height < bottom - .25 * pitch) return;
    function board(x: number, edge: number, back = false) {
        if (x > crop.x + crop.width || edge < crop.x) return;
        const y = bottom - (back ? .24 : 0) * pitch;
        const width = edge - x;
        const inset = (back ? .22 : .124) * pitch;
        const h = (back ? 2.61 : 2.73) * pitch;
        const top = y + .69 * pitch;
        tile(rectangle(x, y, width, 5.6 * pitch), '#211b1c', .07, 'plaster');
        const w = width - 2 * inset;
        const panel = rectangle(x + inset, top, w, h);
        overhang(panel, '#302822', .46, { kind: 'ledge', reach: .41 * pitch });
        const marks = warningStripes(w, back ? 2.66 : 2.78, back ? .13 : 0);
        fired(panel, flash ? '#fffaff' : '#f8f3e8', [{ color: flash ? '#ec385d' : '#e51413', marks }], .52);
        const roll = random(779);
        for (let u = x + .42 * pitch; u < edge - .3 * pitch; u += 8 * pitch) {
            for (const v of [top + .24 * pitch, top + h - .24 * pitch]) {
                tile(disc(u, v, pitch * (.036 + .032 * roll())), '#493b35', .67, 'plaster');
            }
        }
    }
    board(left, start);
    board(start, end, true);
    board(end, right);
    for (const x of [start, end]) {
        tile(rectangle(x - .14 * pitch, bottom - .09 * pitch, .28 * pitch, 5.9 * pitch), '#100e10', .73, 'plaster');
    }
    if (!flash) tag(context, end + 29.17 * pitch, bottom + .69 * pitch);
}

// The two short stays run up to the clamps. The middle of the
// cable hangs much lower, against the painted foot of the wall.
function cable(
    { tile, crop }: WallContext, bottom: number, first: number, left: number, right: number, last: number,
) {
    if (bottom - 3.1 * pitch > crop.y + crop.height) return;
    const wire = (offset: number): Point[] => [
        [first, bottom + (offset - 2.81) * pitch],
        ...Array.from({ length: 53 }, (_, i): Point => {
            const t = i / 52;
            return [left + (right - left) * t, bottom + (.47 + 40.1 * t * (1 - t) + offset) * pitch];
        }),
        [last, bottom + (offset - 2.81) * pitch],
    ];
    tile([...wire(0), ...wire(.076).reverse()], '#191718', .93, 'plaster');
}

function tag({ overhang, fired }: WallContext, x: number, y: number) {
    const plate = rectangle(x - .285 * pitch, y, .57 * pitch, 5.34 * pitch);
    overhang(plate, '#57421e', .77, { kind: 'upright', reach: .38 * pitch });
    const marks: Polygon[] = [];
    Array.from('882+50', (digit, index) => {
        const ink = digit === '+' ? [rectangle(.23, .45, .54, .1), rectangle(.44, .32, .12, .36)]
            : numberInk(digit, 'eighth')!;
        for (const mark of ink) {
            marks.push(mark.map(([u, v]) => [.1 + .8 * u, (index + .05 + .9 * v) / 6]));
        }
    });
    fired(plate, '#ffc00f', [{ marks, color: '#311d0c' }], .86);
}
