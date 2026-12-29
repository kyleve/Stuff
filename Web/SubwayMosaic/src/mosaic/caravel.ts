import { rectangle, type PlaceTile, type Point } from '../rendering/geometry.ts';
import { scroll } from './bleecker.ts';
import type { Design } from './design.ts';
import { nameLine, placeLine } from './lines.ts';

// https://forgotten-ny.com/wp-content/gallery/original-28-2-columbus-tablets/columbusterracotta.jpg
// https://images.cf.nycsubway.org/images/articles/subwaystations-2.jpg
// The moulded tablet fits into eight courses of subway brick. Three
// slabs above the horizontal joint sit over four narrower ones.
export function caravel(design: Design, place: PlaceTile) {
    const tile: PlaceTile = (shape, color, level, face) => place(shape, color, level, face ?? { cast: 'faience' });
    const first = nameLine(design.text, design);
    const second = design.line2 ? nameLine(design.line2, design) : undefined;
    const scale = design.layout === 'subtitle' ? .625 : 1;
    const run = Math.max(first.width, (second?.width ?? 0) * scale);
    const height = 54 + (second ? 5 + 16 * scale : 0);
    const half = height / 2;
    const width = Math.max(1.45 * height, run + height * 1.15);
    const joint = second ? 37.5 : height;
    const letter: PlaceTile = (shape, color) => {
        if (color === 'letter') tile(shape, color, 1.85);
    };
    function slabs(y: number, h: number, joints: number[]) {
        const spans = width < 237 ? joints : Array.from({ length: Math.round(width / 62) - 1 },
            (_, i) => (i + (y ? .81 : 1.19)) / Math.round(width / 62));
        let left = 0;
        for (const edge of [...spans, 1]) {
            tile(rectangle(left, y, edge * width - left, h), 'field', .38, { ceramicJoint: .71 });
            left = edge * width;
        }
    }
    slabs(0, joint, [.432, .655]);
    if (second) slabs(joint, height - joint, [.301, .55, .734]);
    for (const bottom of [false, true]) {
        const depth = .15 * height;
        const row: PlaceTile = (shape, material, elevation) => tile(shape.map(([x, y]) =>
            [x, bottom ? height - y * depth : y * depth]), material, elevation);
        for (const [a, b, color, level] of [
            [0, .09, 'outer', .47], [.09, .17, 'rim', 1.3], [.17, .23, 'accent', 1.52],
            [.23, .81, 'trim', .9], [.81, .92, 'rim', 1.44], [.92, 1, 'accent', 1.25],
        ] as const) row(rectangle(0, a, width, b - a), color, level);
        const count = Math.round((width - half) / depth);
        const pitch = (width - half) / count;
        for (let i = 0; i < count; i++) {
            const vine: PlaceTile = (shape, material, level) => row(shape.map(([x, y]) =>
                [half / 2 + (i + x) * pitch, y]), material, level);
            scroll(vine, .47, .53, .26, Math.PI / 2);
            vine([[0, .75], [.14, .58], [.26, .45], [.22, .67], [.47, .78], [.16, .75]], 'accent', 1.5);
            vine([[.48, .27], [.81, .41], [1, .28], [.84, .58], [.75, .69], [.77, .52]], 'rim', 1.7);
        }
    }
    for (const side of [-1, 1]) {
        fan((shape, material, level) => tile(shape.map(([x, y]) =>
            [side < 0 ? width - x * half * .93 : x * half * .93, half + y * half * .92]), material, level));
    }
    placeLine(first, width / 2, second ? 25 : half, 1, letter);
    if (second) placeLine(second, width / 2, 38 + 8 * scale, scale, letter);
    return { width, height, inset: 0, directionWidth: width };
}

function fan(tile: PlaceTile) {
    const arc = (radius: number) => Array.from({ length: 61 }, (_, i): Point => {
        const angle = (i - 30) * Math.PI / 60;
        return [Math.cos(angle) * radius, Math.sin(angle) * radius];
    });
    for (const [radius, color, level] of [
        [1, 'rim', 1.6], [.96, 'accent', 1.2], [.92, 'trim', .86],
        [.74, 'rim', 1.93], [.706, 'accent', 1.5], [.67, 'outer', .95],
        [.62, 'rim', 1.43], [.59, 'trim', 1.2],
    ] as const) tile(arc(radius), color, level);

    function radial(angle: number): PlaceTile {
        const c = Math.cos(angle), s = Math.sin(angle);
        return (shape, material, level) => tile(shape.map(([u, v]) =>
            [c * u - s * v, s * u + c * v]), material, level);
    }
    for (let i = -6; i <= 6; i++) {
        const leaf = radial(i * Math.PI / 13);
        scroll(leaf, .835, 0, .084, Math.PI / 2);
        leaf([[.82, -.095], [.9, -.092], [.87, -.08], [.81, -.05]], 'accent', 1.7);
        leaf([[.83, .081], [.76, .047], [.77, .001], [.794, .034]], 'rim', 1.65);
    }
    for (let i = -4; i <= 4; i++) {
        const petal = radial(i * Math.PI / 9);
        for (const side of [-1, 1]) {
            const part: PlaceTile = (shape, color, level) => petal(shape.map(([x, y]) => [x, side * y]), color, level);
            part([[.09, 0], [.23, .029], [.45, .076], [.53, .071], [.58, .018], [.57, 0]], 'accent', 1.55);
            part([[.12, 0], [.46, .041], [.53, .029], [.57, 0]], 'rim', 1.82);
        }
        petal([[.14, 0], [.49, -.014], [.54, 0], [.48, .012]], 'trim', 1.71);
    }
    tile(arc(.165), 'trim', 1.8);
    tile(arc(.135), 'rim', 2);
    tile(arc(.08), 'accent', 1.92);
}
