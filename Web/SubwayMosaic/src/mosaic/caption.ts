import { glassTile, rectangle, type PlaceTile, type Polygon } from '../rendering/geometry.ts';
import type { Size } from '../rendering/size.ts';
import { classicGlyph } from './classic.ts';
import { exitTilesFor, type ExitTiles } from './ind/exit-tiles.ts';
import { indFrame, type CaptionArrangement, type ExitPlacement, type Frame } from './ind/frames.ts';
import { irtExit, ordinalKeys, type Design } from './design.ts';
import { lowerExits } from './lower-level.ts';
import { stairLine } from './ind-stairs.ts';
import { indGlyph } from './ind.ts';
import { canalInk } from './ind/canal-ink.ts';
import { fultonInk, nassauInk } from './ind/fulton-ink.ts';
import { jayInk, jayRebuiltInk } from './ind/jay-ink.ts';
import { highStreetInk } from './ind/high-street-ink.ts';
import { hudsonInk } from './ind/hudson-ink.ts';
import { chambersInk } from './ind/chambers-ink.ts';
import { crosstownInk } from './ind/crosstown-ink.ts';
import { numberInk } from './ind-numbers.ts';

// The black-and-white strip under the Lorimer tablet uses the same
// individual glazed squares as the IND street captions. A space is a
// blank tile. A suffix and its underline fit on a single tile together.
export function captionLetters(text: string, format?: 'spaced' | 'hudson') {
    // H AND M takes three squares. Preserve both spaces as possible
    // line breaks and the length of each key in the original name.
    const keys = format === 'hudson' ? text.split(/( )/).flatMap(word => word === 'AND' ? [word] : ordinalKeys(word))
        : ordinalKeys(text);
    let width = 0;
    const letters = keys.map((key, index) => {
        const x = width;
        // Retain the position of a suppressed space for line balancing.
        const blank = format !== 'spaced' && key === ' ' &&
            (keys[index - 1]?.length === 2 || keys[index - 1] === 'AND' || keys[index + 1] === 'AND');
        if (!blank) width++;
        return { key, x, width: blank ? 0 : 1 };
    });
    return { letters, width };
}

export function squareName(text: string, tablet: Design['tablet']) {
    return captionLetters(text, indFrame(tablet)?.captionFace === 'hudson' ? 'hudson' : undefined);
}

type Alphabet = (key: string) => Polygon[] | undefined;

// The short captions have their own 1 and 2. Fill in missing
// numbers from Eighth Avenue. The 167 and 170 St exits use all
// the Eighth Avenue figures, even where Crosstown has a cut.
function withEighthNumbers(letters: Alphabet): Alphabet {
    return key => letters(key) ?? numberInk(key, 'eighth');
}

const alphabets: Record<NonNullable<Frame['captionFace']>, Alphabet> = {
    eighth: key => numberInk(key, 'eighth'),
    chelsea: key => numberInk(key, 'chelsea'),
    penn: key => numberInk(key, 'penn'),
    museum: key => numberInk(key, 'museum'),
    street: key => numberInk(key, 'eighth') ?? crosstownInk(key),
    crosstown: withEighthNumbers(crosstownInk),
    highStreet: withEighthNumbers(highStreetInk),
    jay: withEighthNumbers(jayInk),
    jayRebuilt: withEighthNumbers(jayRebuiltInk),
    canal: canalInk, chambers: chambersInk, hudson: hudsonInk, nassau: nassauInk, fulton: fultonInk,
};

export function captionInk(key: string, design: Pick<Design, 'tablet' | 'style'>) {
    // A wall can reletter this tile in an older alphabet. Carry over
    // the entire three-letter mark when that alphabet has no AND.
    const face = key === 'AND' ? 'hudson' : irtExit(design.tablet) ? 'eighth' : indFrame(design.tablet)?.captionFace;
    const fired = face && alphabets[face](key);
    if (fired) return fired;
    const ind = design.style === 'ind';
    const ink: Polygon[] = [];
    function letter(ch: string, x: number, top: number, w: number, h: number) {
        const { face, width } = ind ? indGlyph(ch, 0, 'print') : classicGlyph(ch, true, 1, true);
        const cap = ch === ',' ? 18 : 16;
        for (const shape of face) ink.push(shape.map(([u, v]) => [x + u * w / width, top + v * h / cap]));
    }
    if (key.length === 2) {
        letter(key[0], .14, .09, .32, .32);
        letter(key[1], .54, .09, .32, .32);
        ink.push(rectangle(.16, .51, .68, .06));
    } else if (key === 'c') {
        letter('C', .16, .35, .6, .55);
    } else if (key !== ' ') {
        const width = key === 'I' ? .17 : '1.,!'.includes(key) ? .37 : .84;
        letter(key, .5 - width / 2, .09, width, .82);
    }
    // The modern caption leaves nearly a fifth of the square
    // empty above and below a capital. Carry that inset through
    // the punctuation and raised suffixes of an edited name.
    if (face === 'canal') {
        for (const path of ink) for (const p of path) {
            p[0] = .5 + .67 * (p[0] - .5);
            p[1] = .5 + .82 * (p[1] - .5);
        }
    }
    return ink;
}

// Each half of the arrow belongs to one square, with the joint cutting
// through the head or the feathers. Reflect both the order and the ink.
function end(halves: Polygon[], side: 'left' | 'right') {
    if (side === 'right') {
        halves.reverse();
        for (const piece of halves) for (const p of piece) p[0] = 1 - p[0];
    }
    return halves.map(piece => [piece]);
}

function arrowEnd(head: boolean): Polygon[] {
    return head ? [
        [[.08, .47], [.99, .33], [.99, .67], [.08, .53]],
        [[.01, .33], [.24, .29], [.24, .42], [.99, .42], [.99, .58], [.24, .58], [.24, .71], [.01, .67]],
    ] : [
        [[.12, .31], [.99, .31], [.99, .69], [.12, .69], [.22, .5]],
        [[.01, .31], [.25, .31], [.32, .42], [.99, .42], [.99, .58], [.32, .58], [.25, .69], [.01, .69]],
    ];
}

// At 23 St both shoulders of the head are clipped. The notch in
// the tail is twice as deep as the one on the 50 Street arrows.
// https://commons.wikimedia.org/wiki/File:23rd_Street_Mosaic_Tile_003.jpg
function chelseaEnd(head: boolean): Polygon[] {
    return head ? [
        [[.14, .497], [.99, .331], [.99, .669], [.14, .503]],
        [[.01, .331], [.32, .274], [.408, .426], [.99, .426], [.99, .574], [.408, .574], [.32, .726], [.01, .669]],
    ] : [
        [[.186, .287], [.99, .287], [.99, .713], [.186, .713], [.381, .5]],
        [[.01, .287], [.294, .287], [.434, .426], [.99, .426], [.99, .574], [.434, .574], [.294, .713], [.01, .713]],
    ];
}

// The Spring Street extension has a two-square head and only
// the short end of a straight shaft beyond the lettering.
// https://commons.wikimedia.org/wiki/File:SpringmosaicDWN.JPG
function irtEnd(head: boolean): Polygon[] {
    return head ? arrowEnd(true) : [rectangle(.36, .422, .63, .156)];
}

// At India St and South Portland Av the tip ends just inside the
// joint and a shallow scallop cuts into the broad end of the shaft.
function crosstownEnd(head: boolean): Polygon[] {
    return head ? [
        [[.075, .452], [.99, .329], [.99, .671], [.075, .548]],
        [[.01, .329], [.26, .295], [.296, .312], [.296, .394], [.328, .42],
            [.99, .42], [.99, .58], [.328, .58], [.296, .606], [.296, .688], [.26, .705], [.01, .671]],
    ] : [
        [[.168, .33], [.99, .33], [.99, .67], [.168, .67], [.137, .612], [.172, .556],
            [.18, .5], [.172, .444], [.137, .388]],
        [[.01, .33], [.272, .33], [.335, .42], [.99, .42], [.99, .58], [.335, .58], [.272, .67], [.01, .67]],
    ];
}

// At Metropolitan Avenue a third tile carries the end of each
// shaft. The tail has a square shoulder and the tip is rounded.
// https://commons.wikimedia.org/wiki/File:Metropolitan_Avenue_Grand_Street_Mosaic_Tile.jpg
function longEnd(head: boolean): Polygon[] {
    const shaft = rectangle(.01, .37, .54, .26);
    return head ? [
        [[.055, .46], [.1, .411], [.99, .228], [.99, .772], [.1, .589], [.055, .54]],
        [[.01, .228], [.16, .2], [.16, .37], [.99, .37], [.99, .63], [.16, .63], [.16, .8], [.01, .772]],
        shaft,
    ] : [
        [[.145, .257], [.21, .22], [.99, .22], [.99, .78], [.21, .78], [.145, .743], [.191, .5]],
        [[.01, .22], [.31, .22], [.31, .37], [.99, .37], [.99, .63], [.31, .63], [.31, .78], [.01, .78]],
        shaft,
    ];
}

type Square = Polygon[] | { glass: string };

export interface CaptionGrid extends Size {
    gap?: number;
    brickCourse?: number;
    placement?: 'center' | 'leftOnTie' | 'rightOfCenter' | ExitPlacement;
}

export function captionStrip(design: Design, grid: CaptionGrid) {
    const frame = indFrame(design.tablet);
    const squares = frame?.form === 'lower' ? lowerExits(design, frame.stacked) : captionSquares(design);
    if (!squares?.length) return;
    if (irtExit(design.tablet)) return irtRow(squares, grid);
    return row(squares, grid, exitTilesFor(design, design.exitTiles));
}

export function captionSquares(design: Pick<Design, 'style' | 'tablet' | 'directions'>) {
    const frame = indFrame(design.tablet);
    const exit = frame?.exit;
    const curved = frame?.captionFace === 'street' || frame?.captionFace === 'crosstown';
    const cut = irtExit(design.tablet) ? irtEnd : frame?.captionFace === 'chelsea' ? chelseaEnd
        : exit === 'long' ? longEnd : curved ? crosstownEnd : arrowEnd;
    const squares: Square[] = [];
    for (const { text, arrow } of design.directions ?? []) {
        if (squares.length) squares.push([]);
        // The two arrows at 50 Street point away from the number.
        // Each one keeps both its point and its notched tail.
        // https://www.nycsubway.org/perl/show?79615
        const double = exit === 'double' && arrow === 'both';
        if (arrow !== 'none') squares.push(...end(cut(arrow !== 'right'), 'left'));
        if (double) squares.push(...end(cut(false), 'right'));
        // Grand and Elmhurst Avenues leave a black square
        // between TH and AVE. The shorter numbered streets close that gap.
        const letters = captionLetters(text, exit === 'spaced' ? 'spaced' : undefined).letters;
        for (const { key, width, x } of letters) {
            // The McClellan St exit gives the lowercase c its own square.
            const smallC = exit === 'smallC' && x === 1 && /^MC[A-Z]/.test(text);
            if (width) squares.push(exit === 'glass' ? { glass: key } : captionInk(smallC ? 'c' : key, design));
        }
        if (double) squares.push(...end(cut(false), 'left'));
        if (arrow !== 'none') squares.push(...end(cut(arrow !== 'left'), 'right'));
    }
    return squares;
}

export interface CaptionLine {
    // The keys omit the extra spacers on the wide setting. Older
    // layers use the same groups of letters with their own spacing.
    keys: string[];
    // Empty ink prints a blank black square. A gap leaves the wall exposed.
    squares: (Polygon[] | null)[];
}

export function captionName(design: Design, arrangement: CaptionArrangement | undefined, pitch: number, place: PlaceTile) {
    const spaced = arrangement === 'spaced';
    const text = design.line2 ? [design.text, design.line2] : [design.text];
    const lines = text.map(value => {
        const squares: Polygon[][] = [];
        const keys = squareName(value, design.tablet).letters.filter(l => l.width).map(l => l.key);
        for (const key of keys) {
            if (spaced) squares.push([]);
            squares.push(captionInk(key, design));
        }
        if (spaced) squares.push([]);
        return { keys, squares };
    });
    if (typeof arrangement === 'object' && lines.length === 2) {
        const [left, right] = lines;
        const gap = Array.from({ length: arrangement.gap }, () => null);
        const caption = {
            keys: [...left.keys, ...right.keys],
            squares: [...left.squares, ...gap, ...right.squares],
        };
        const beds = lines.map(({ squares }, i) => {
            const x = i ? (left.squares.length + gap.length) * pitch : 0;
            drawSquares(squares, x, 0, pitch, pitch, place);
            return { x, y: 0, width: squares.length * pitch, height: pitch };
        });
        return { width: caption.squares.length * pitch, height: pitch, beds, caption };
    }
    // Both lines cover the same rectangular bed. Use blank end tiles
    // to keep their joints aligned, even when just one square is spare.
    const columns = Math.max(...lines.map(line => line.squares.length));
    const width = columns * pitch;
    lines.forEach(({ squares: line }, index) => {
        const first = Math.floor((columns - line.length) / 2);
        const padded = Array.from({ length: columns }, (_, i) => line[i - first] ?? []);
        drawSquares(padded, 0, pitch * index, pitch, pitch, place);
    });
    return { width, height: pitch * lines.length, caption: lines.length === 1 ? lines[0] : undefined };
}

// At the museum the arrow ends are fired in black and white. Between
// them, MUSEUM is cut from the same glass as the large name above.
// https://commons.wikimedia.org/wiki/File:81st_Street_Museum_of_Natural_History_Mosaic_Tile_005.jpg
function glassSquare(key: string, x: number, y: number, pitch: number, tile: PlaceTile) {
    const unit = pitch / 5;
    const field = { glass: glassTile(unit) };
    for (let i = 0; i < 5; i++) {
        for (let j = 0; j < 5; j++) tile(rectangle(x + i * unit, y + j * unit, unit, unit), 'field', 0, field);
    }
    const line = stairLine(key);
    const w = Math.min(.88 / line.width, .21);
    // The comma and Q descend past the six rows of a capital. Fit
    // the full stroke so it stays on the dark square under the name.
    let height = 6;
    for (const { glyph } of line.letters) {
        for (const shape of glyph.face) for (const [, v] of shape) height = Math.max(height, v);
    }
    const stroke = { glass: glassTile(.94 * pitch / height) };
    for (const letter of line.letters) {
        for (const shape of letter.glyph.face) {
            tile(shape.map(([u, v]) => [
                x + pitch * (.5 + w * (letter.x + u - line.width / 2)),
                y + pitch * (.03 + .94 * v / height),
            ]), 'letter', 0, stroke);
        }
    }
}

function drawSquares(squares: Square[], x: number, y: number, pitch: number, height: number, tile: PlaceTile) {
    squares.forEach((square, i) => {
        const left = x + i * pitch;
        if (Array.isArray(square)) tile(rectangle(left, y, pitch, height), 'caption', 0, { print: square });
        else glassSquare(square.glass, left, y, pitch, tile);
    });
}

// The earlier IRT stations have a one-piece-wide glass rim around
// the caption. Fit its top and bottom to two courses of white brick.
function irtRow(squares: Square[], grid: CaptionGrid) {
    const pitch = grid.width, face = grid.height;
    const edge = face / 6, glass = { glass: glassTile(edge, .061) };
    const width = pitch * squares.length + 2 * edge;
    const height = face + 2 * edge;
    const across = Math.round(width / edge);
    function draw(cx: number, cy: number, tile: PlaceTile) {
        const x = cx - width / 2, y = cy - height / 2;
        for (let i = 0; i < across; i++) {
            for (const v of [y, y + face + edge]) {
                tile(rectangle(x + width * i / across, v, width / across, edge), 'rim', 0, glass);
            }
        }
        for (let i = 1; i <= 6; i++) {
            for (const u of [x, x + width - edge]) tile(rectangle(u, y + i * edge, edge, edge), 'rim', 0, glass);
        }
        drawSquares(squares, x + edge, y + edge, pitch, face, tile);
        return { x, y, width, height };
    }
    return { width, height, draw, offset: 0 };
}

function row(squares: Square[], { width: pitch, height: face, brickCourse }: CaptionGrid, setting?: ExitTiles) {
    const height = brickCourse ? 2 * brickCourse : face;
    const width = pitch * squares.length;
    function draw(cx: number, cy: number, tile: PlaceTile) {
        const x = cx - width / 2, y = cy - height / 2;
        // The black tiles at 170 St stay square. Mortar fills the
        // narrow ledges above and below them in two courses of brick.
        if (brickCourse) tile(rectangle(x, y, width, height), 'mortar');
        const top = cy - face / 2;
        if (setting && 'omitTip' in setting) {
            // Center the full run, then end the foreground and its
            // grout bed one square early. The wall supplies the white.
            drawSquares(squares.slice(0, -1), x, top, pitch, face, tile);
            return { x, y, width: width - pitch, height };
        }
        if (setting && 'patch' in setting) {
            // Keep one continuous bed where the two black tiles were.
            const { first, count } = setting.patch;
            drawSquares(squares.slice(0, first), x, top, pitch, face, tile);
            tile(rectangle(x + first * pitch, top, count * pitch, face), 'mortar', 0, { troweled: true });
            drawSquares(squares.slice(first + count), x + (first + count) * pitch, top, pitch, face, tile);
        } else drawSquares(squares, x, top, pitch, face, tile);
        return { x, y, width, height };
    }
    return { width, height, draw, offset: (setting?.shift ?? 0) * pitch };
}
