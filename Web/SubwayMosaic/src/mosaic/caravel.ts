import { rectangle, type PlaceTile, type Point } from '../rendering/geometry.ts';
import { scroll } from './bleecker.ts';

// https://forgotten-ny.com/wp-content/gallery/original-28-2-columbus-tablets/columbusterracotta.jpg
// https://images.cf.nycsubway.org/images/articles/subwaystations-2.jpg
// Two courses of dark green cast panels meet behind the gap in the
// lettering. Keep the fan ends intact when fitting a longer station name.
export function caravel(width: number, height: number, tile: PlaceTile) {
    const radius = Math.min(31, height * .45);
    const half = height / 2;
    const rail = height * .15;
    const columns = Math.round(width / (half * .68));
    const block = width / columns;
    for (let i = 0; i < columns; i++) {
        for (const y of [0, half]) tile(rectangle(i * block, y, block, half), 'field');
    }
    for (const bottom of [false, true]) {
        const row: PlaceTile = (shape, material, elevation) => tile(shape.map(([x, y]) =>
            [x, bottom ? height - y * rail : y * rail]), material, elevation);
        for (let i = 0; i < columns; i++) {
            for (const [a, b, color, level] of [
                [0, .13, 'outer', 1], [.13, .23, 'rim', 2], [.23, .32, 'accent', 1.5],
                [.32, .84, 'trim', .8], [.84, .94, 'rim', 2], [.94, 1, 'outer', 1],
            ] as const) row(rectangle(i * block, a, block, b - a), color, level);
        }
        const count = Math.round((width - radius) / rail);
        const pitch = (width - radius) / count;
        for (let i = 0; i < count; i++) {
            const vine: PlaceTile = (shape, material, level) => row(shape.map(([x, y]) =>
                [radius / 2 + (i + x) * pitch, y]), material, level);
            scroll(vine, .49, .58, .24, Math.PI / 2);
            vine([[0, .77], [.16, .58], [.26, .45], [.22, .67], [.47, .81], [.16, .75]], 'accent', 1.5);
            vine([[.53, .35], [.81, .41], [1, .35], [.84, .58], [.75, .69], [.77, .52]], 'rim', 1.5);
        }
    }
    for (const right of [false, true]) {
        const end: PlaceTile = (shape, material, level) => tile(shape.map(([x, y]) =>
            [right ? width - x * radius : x * radius, half + y * half * .93]), material, level);
        fan(end);
    }
}

function fan(tile: PlaceTile) {
    const arc = (radius: number) => Array.from({ length: 49 }, (_, i): Point => {
        const angle = (i - 24) * Math.PI / 48;
        return [Math.cos(angle) * radius, Math.sin(angle) * radius];
    });
    for (const [radius, color, level] of [
        [1, 'outer', 1], [.97, 'rim', 1.8], [.94, 'trim', 1], [.77, 'accent', 1.8],
        [.74, 'outer', 1], [.69, 'rim', 2], [.65, 'trim', 1.5], [.58, 'outer', 1],
    ] as const) tile(arc(radius), color, level);

    // Work in radial and tangential coordinates so the same small leaves
    // follow the cornice from its top joint around to the lower rail.
    function radial(angle: number): PlaceTile {
        const c = Math.cos(angle), s = Math.sin(angle);
        return (shape, material, level) => tile(shape.map(([u, v]) =>
            [c * u - s * v, s * u + c * v]), material, level);
    }
    for (let i = -6; i <= 6; i++) {
        const leaf = radial(i * Math.PI / 13);
        scroll(leaf, .855, 0, .083, Math.PI / 2);
        leaf([[.82, -.095], [.9, -.092], [.87, -.08], [.81, -.05]], 'accent', 1.7);
    }
    for (let i = -4; i <= 4; i++) {
        const petal = radial(i * Math.PI / 9);
        petal([[.1, 0], [.39, -.056], [.51, -.065], [.58, 0], [.51, .065], [.39, .056]], 'accent', 1.7);
        petal([[.11, 0], [.44, -.026], [.53, 0], [.42, .028]], 'rim', 2);
        petal([[.33, 0], [.53, -.02], [.54, 0]], 'trim', 1.8);
    }
    tile(arc(.18), 'trim', 1.8);
    tile(arc(.135), 'rim', 2);
    tile(arc(.08), 'accent', 2);
}
