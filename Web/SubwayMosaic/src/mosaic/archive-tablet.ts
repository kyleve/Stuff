import { rectangle, type Material, type PlaceTile } from '../rendering/geometry.ts';
import type { Design } from './design.ts';
import { placeLine, typeset } from './lines.ts';

type ArchiveTablet = 'mott' | 'inlaidArrow' | 'inlaidSerif';

// The pale frame around Mott Avenue is divided by short joints which
// line up with the two inside corners, then recur along the long rails.
// https://forgotten-ny.com/wp-content/uploads/2012/01/mott.jpg
function mottBorder(x: number, y: number): Material {
    const edge = Math.min(x, y);
    if (edge < 2) return 'outer';
    if (edge === 2 || edge === 8 || (edge < 8 && (x === 8 || x === 31))) return 'rim';
    return edge < 8 ? 'trim' : 'field';
}

function arrowBorder(edge: number, along: number, serif: boolean): Material {
    if (serif) {
        if (edge < 4) return Math.floor(along / 5) % 5 === 3 ? 'accent' : 'outer';
        return edge === 4 ? 'rim' : 'field';
    }
    if (edge < 2) return 'outer';
    if (edge === 2) return 'rim';
    return edge === 3 ? 'trim' : 'field';
}

// Both the arrowhead and the fletching are cut from several courses.
// Keep their proportions fixed while fitting the shaft to the lettering.
function inlaidArrow(cx: number, cy: number, length: number, tile: PlaceTile) {
    const tail = Math.round(length * .27);
    const start = cx - length / 2;
    const end = start + length;
    tile([[start, cy], [start + 2, cy - .5], [start + 2, cy + .5]], 'letter');
    for (let i = 2; i < 10; i++) {
        const h = i * .25, next = (i + 1) * .25;
        const x = start + i;
        for (const side of [-1, 1]) {
            tile([[x, cy], [x, cy + side * h], [x + 1, cy + side * next], [x + 1, cy]], 'letter');
        }
    }
    for (let x = start + 10; x < end - tail; x++) tile(rectangle(x, cy - .8, 1, 1.6), 'letter');
    for (let row = 0; row < 4; row++) {
        const y = cy + row - 2;
        const a = Math.abs(row - 2) * .7, b = Math.abs(row - 1) * .7;
        for (let x = end - tail; x < end; x++) {
            tile([[x + a, y], [x + 1 + a, y], [x + 1 + b, y + 1], [x + b, y + 1]], 'letter');
        }
    }
}

export function archiveTablet(tablet: ArchiveTablet, design: Design, tile: PlaceTile) {
    const mott = tablet === 'mott';
    const serif = tablet === 'inlaidSerif';
    function line(text: string) {
        const run = typeset(text, serif ? 'dual' : 'irt', false, design.ordinals);
        // Vernon uses the later serif alphabet with open word spaces.
        // Keep the advances but leave out the decorative space wedges.
        if (serif) run.letters = run.letters.filter(letter => letter.key !== ' ');
        return run;
    }
    const first = line(design.text);
    const second = design.line2 ? line(design.line2) : undefined;
    const scale = design.layout === 'subtitle' ? .625 : 1;
    const extra = second ? 4 + 16 * scale : 0;
    const run = Math.max(first.width, (second?.width ?? 0) * scale);
    const width = Math.max(55, Math.ceil(run + (mott ? 74 : 24)));
    const height = extra + (mott ? 44 : 40);
    for (let y = 0; y < height; y++) {
        for (let x = 0; x < width; x++) {
            const dx = Math.min(x, width - 1 - x);
            const dy = Math.min(y, height - 1 - y);
            const color = mott ? mottBorder(dx, dy) : arrowBorder(Math.min(dx, dy), Math.max(dx, dy), serif);
            tile(rectangle(x, y, 1, 1), color, color === 'outer' ? 1 : 0);
        }
    }

    const center = mott ? 22 : 15;
    placeLine(first, width / 2, center, 1, tile);
    if (second) placeLine(second, width / 2, center + 12 + 8 * scale, scale, tile);
    if (!mott) {
        inlaidArrow(width / 2, height - 10, Math.round(width * .65), tile);
        if (!serif) {
            for (const cx of [width * .1, width * .9]) {
                for (const side of [-1, 1]) {
                    tile([[cx, height - 8.8], [cx + side * 2, height - 10], [cx, height - 11.2]], 'accent');
                }
            }
        }
    }
    return { width, height, inset: 0 };
}
