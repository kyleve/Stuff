import { rectangle, type Polygon } from '../rendering/geometry.ts';
import type { Design, Direction } from './design.ts';
import { indGlyph } from './ind.ts';

// Both digits are fired on one upright tile. The ruled suffix and
// street abbreviation each have their own tile beside it.
function words(text: string) {
    const tiles: Polygon[][] = [];
    let afterOrdinal = false;
    for (const match of text.matchAll(/\d+|(?<=\d)(ST|ND|RD|TH)\b|[^\s\d]+/g)) {
        const [word, suffix] = match;
        // 42 / ND / ST. occupy adjacent tiles. Leave a blank upright
        // between other words so TO TRAINS stays distinct from TOTRAINS.
        const compact = afterOrdinal && /^ST\.?$/.test(word);
        if (text[match.index - 1] === ' ' && !compact) tiles.push([]);
        afterOrdinal = !!suffix;
        for (const pair of word.match(/..\.?|./g) ?? []) {
            const marks: Polygon[] = [];
            const advance = suffix ? .25 : .38;
            const dot = pair.endsWith('.') && pair.length === 3;
            const span = advance * (pair.length - Number(dot)) + (dot ? .1 : 0);
            Array.from(pair).forEach((key, i) => {
                const { width, face } = indGlyph(key, 0, 'print');
                const period = dot && i === 2;
                const w = period ? .08 : advance * (key === '4' ? .86 : .73);
                const left = (1 - span) / 2 + advance * i + (period ? .01 : (advance - w) / 2);
                for (const shape of face) marks.push(shape.map(([x, y]) => [
                    left + w * x / width, y / (key === ',' ? 18 : 16) * (suffix ? .51 : 1),
                ]));
            });
            if (suffix) marks.push(rectangle(.27, .61, .46, .1));
            tiles.push(marks);
        }
    }
    return tiles;
}

function arrow(right: boolean): Polygon[] {
    const head: Polygon = [[.04, .59], [.04, .47], [.65, .25], [.65, .38], [.98, .38], [.98, .62], [.65, .62], [.65, .75]];
    return [right ? head.map(([x, y]) => [1 - x, y]) : head];
}

function exit({ text, arrow: direction }: Direction) {
    const left = direction === 'left' || direction === 'both';
    const right = direction === 'right' || direction === 'both';
    return { left, right, tiles: words(text) };
}

// A second sign on the same level sets the two exits side by side.
// https://www.nycsubway.org/perl/show?772
export function lowerExits(design: Design, stack: boolean) {
    const lines = design.directions?.map(exit);
    if (!lines?.length) return;
    const stacked = stack && lines.length === 2;
    const ends = (line: ReturnType<typeof exit>) => Number(line.left) + Number(line.right);
    const run = Math.max(...lines.map(line => line.tiles.length));
    const left = Number(lines.some(line => line.left));
    const right = Number(lines.some(line => line.right));
    const count = stacked ? left + run + right :
        lines.reduce((n, line) => n + line.tiles.length + ends(line), lines.length - 1);
    const squares = Array.from({ length: count }, (): Polygon[] => []);
    let cursor = 0;
    lines.forEach((line, i) => {
        const scale = stacked ? .3 : .5;
        const top = stacked ? .13 + i * .42 : .25;
        if (stacked) cursor = left + Math.floor((run - line.tiles.length) / 2) - Number(line.left);
        function add(polygons: Polygon[]) {
            for (const shape of polygons) squares[cursor].push(shape.map(([x, y]) => [x, top + y * scale]));
            cursor++;
        }
        if (line.left) add(arrow(false));
        for (const tile of line.tiles) add(tile);
        if (line.right) add(arrow(true));
        cursor++;
    });
    return squares;
}
