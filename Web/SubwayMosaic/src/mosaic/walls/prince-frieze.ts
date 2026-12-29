import { random, rectangle, type Polygon } from '../../rendering/geometry.ts';
import { letterCourses } from '../classic.ts';
import { typeset } from '../lines.ts';
import { backgrounds } from './catalog.ts';
import { diamond, type WallTile } from './geometry.ts';

// The staggered cream and slate courses stop at a square grid around
// the pendant. The six-by-six inset is turned 45 degrees in that grid.
// https://commons.wikimedia.org/wiki/File:Prince_Street_BMT_002.JPG
export function prince(tile: WallTile, panel: number, badge?: string) {
    const roll = random(302 + panel);
    const pick = (colors: string[], sample = roll) => colors[Math.floor(sample() * colors.length)];
    const slate = ['#354159', '#343c4b', '#545c66', '#3d4757', '#4c5262', '#343d52', '#60656b'];
    const amber = ['#bd9245', '#c29749', '#c09a51', '#ab8139', '#cc9e57'];
    const green = ['#879368', '#8b9a70', '#819467', '#89945e', '#788c5a'];
    const cream = ['#d8c5a8', '#deceb5', '#dfd7c6', '#cebf98', '#b2a784', '#e8d8c8', '#e2d9be', '#c0b59e', '#b8b598', '#ccc59f'];
    const olive = ['#50633c', '#545d3c', '#535d33', '#5b633d', '#606738'];
    // A pair of diamonds flanks a blue initial one bay beyond
    // the pendants on either side of the name.
    // https://commons.wikimedia.org/wiki/File:NYC_Subway_-_Prince_Street_Station_-_Sign_2.jpg
    const lettered = (panel - 1) % 3 === 0;
    const shift = lettered ? 11 : 0;
    const wing = 46 - shift;
    const center = 55.5;
    for (let row = 0; row < 24; row++) {
        const y = Math.abs(row + .5 - 12);
        const stagger = y < 6 || y > 9;
        if (stagger) {
            const count = (lettered ? 29 : 39) + Math.floor(5 * roll());
            for (const left of [0, 111 - wing]) {
                let x = left;
                for (let i = 1; i <= count; i++) {
                    const end = left + (i === count ? wing : i * wing / count + .45 * (roll() - .5));
                    tile(rectangle(x, row, end - x, 1), pick(y < 6 ? cream : slate));
                    x = end;
                }
            }
        }
        for (let column = stagger ? wing : 0; column < (stagger ? 111 - wing : 111); column++) {
            const distance = Math.abs(column + .5 - center);
            if (lettered && distance <= 8 && y < 8) continue;
            const x = Math.abs(distance - shift);
            if (x + y < 4.5) continue;
            let color = pick(y > 9 ? slate : y > 8 ? amber : y > 6 ? green : cream);
            if (x <= 9 && y < 7) color = x >= 7 || y >= 6 ? pick(green) : x === 6 || y >= 5 ? '#1a2f55' : pick(cream);
            if (x <= 2) color = pick(x === 2 ? amber : slate);
            // The field pieces touching the inset are triangles.
            // The center column meets its tip.
            const square = rectangle(column, row, 1, 1);
            const cut = x && x + y === 4.5 ? square.filter(([u, v]) => Math.abs(Math.abs(u - center) - shift) + Math.abs(v - 12) >= 4.5) : square;
            tile(cut, color);
        }
    }
    if (lettered) plaque(tile, center, badge ?? backgrounds.prince.badge, pick);
    // Changing the initial changes the number of pieces in the plaque.
    // Choose the glass on either side independently.
    const ornament = lettered ? random(1917 + panel) : roll;
    for (const x of lettered ? [center - shift, center + shift] : [center]) {
        for (let i = 0; i < 6; i++) {
            for (let j = 0; j < 6; j++) {
                const border = i === 0 || i === 5 || j === 0 || j === 5;
                diamond(tile, x + (i - j) * .75, 12 + (i + j - 5) * .75, .75, pick(border ? amber : olive, ornament));
            }
        }
    }
    if (lettered) return;
    for (let y = 24; y < 30; y++) {
        for (let x = 54; x <= 56; x++) tile(rectangle(x, y, 1, 1), pick(slate));
    }
    diamond(tile, center, 30, 2.14, '#111f3f');
    diamond(tile, center, 30, 1.9, '#233b62');
}

// The P on the platform runs ten rows high. The glass around its
// eye turns with the bowl. The blue field outside it stays horizontal.
// https://commons.wikimedia.org/wiki/File:Prince_Street_BMT_001.JPG
function initial() {
    const { face, outline, course, curve } = letterCourses('P', 1, 1917);
    course([[-5.2, -5, -5.2, -4], [.54, -5, .54, -4]]);
    course([[-4.12, -4, -2.13, -4], [-4.12, 4, -2.13, 4]], true);
    course([[-5.24, 4, -5.24, 5], [-1, 4, -1, 5]]);
    course([[-2.13, -1.12, -2.13, -.12], [.54, -1.12, .54, -.12]]);
    curve([.54, -5, .54, -4],
        [[2.68, -5, 1.61, -4], [3.94, -4.05, 2.08, -3.38], [3.94, -2.54, 2.08, -2.54]],
        [[3.94, -.98, 2.08, -1.77], [2.38, -.12, 1.5, -1.12], [.54, -.12, .54, -1.12]]);
    face.push([[-5.2, -4], [-4.12, -4], [-4.12, -3.14]],
        [[-5.24, 4], [-4.12, 4], [-4.12, 3.04]], [[-2.13, 3.04], [-2.13, 4], [-1, 4]]);
    return { face, outline };
}

function plaque(tile: WallTile, middle: number, badge: string, pick: (colors: string[]) => string) {
    const blues = ['#223c66', '#203762', '#132d56', '#2e4e83', '#174383', '#314a73', '#243762'];
    const ivory = ['#eee0be', '#f7eacb', '#efdebc', '#f5e9d1'];
    const cut = (shape: Polygon, color: string) => tile(shape.map(([x, y]) => [x + middle, y + 12]), color);
    for (let i = 0; i < 16; i++) {
        cut(rectangle(i - 8, -8, 1, .5), pick(ivory));
        cut(rectangle(i - 8, 7.5, 1, .5), pick(ivory));
        cut(rectangle(-8.5, i - 8, .5, 1), pick(ivory));
        cut(rectangle(8, i - 8, .5, 1), pick(ivory));
        for (let j = 0; j < 15; j++) cut(rectangle(i - 8, j - 7.5, 1, 1), pick(blues));
    }
    if (badge === 'P') {
        const { face, outline } = initial();
        for (const shape of outline) cut(shape, pick(blues));
        for (const shape of face) cut(shape, pick(ivory));
        return;
    }
    const { letters, width } = typeset(badge, 'dual');
    const scale = Math.min(10 / 16, 11 / width);
    for (const { x: origin, glyph } of letters) {
        for (const shape of glyph.face) {
            cut(shape.map(([x, y]) => [(x + origin - width / 2) * scale, (y - 8) * scale]), pick(ivory));
        }
    }
}
