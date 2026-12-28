import { curve, random, type Point, type Polygon } from '../../rendering/geometry.ts';
import { noise } from '../../rendering/noise.ts';
import { indSquare as pitch, type Wall, type WallSubject, type WallTile } from './geometry.ts';

// AMNH's photograph shows the neck tucked under the 81. The tail
// curves up nearly fourteen courses to the left of the two squares.
// https://www.amnh.org/explore/news-blogs/coelophysis-subway-display
export function coelophysis({ bounds, sign }: WallSubject): Wall {
    const center = sign.x + sign.width / 2, bottom = bounds.y + bounds.height;
    const x = Math.min(bounds.x, center - 14.5 * pitch) - .5 * pitch;
    const right = Math.max(bounds.x + bounds.width, center + 2.2 * pitch) + .5 * pitch;
    const area = { x, y: bounds.y - .7 * pitch, width: right - x, height: bounds.height + 9.6 * pitch };
    return { area, grid: 'square', pitch, draw({ tile }) {
        const scale = pitch / 67;
        cast((shape, color, elevation) => tile(eroded(shape).map(([u, v]) =>
            [center + (u - 974) * scale, bottom + (v - 113) * scale]), color, elevation, 'bronze'));
    } };
}

// The matrix and the skeleton share the same irregular surface. Move
// coincident cuts together, sampling long edges as well as the corners.
function eroded(shape: Polygon) {
    const result: Polygon = [];
    const shift = (x: number, y: number) =>
        4.8 * noise(.044 * x, .044 * y) + 2.7 * noise(.121 * x, .121 * y) + 1.26 * noise(.31 * x, .31 * y);
    shape.forEach(([x, y], i) => {
        const [u, v] = shape[(i + 1) % shape.length];
        const steps = Math.ceil(Math.hypot(u - x, v - y) / 2.1);
        for (let j = 0; j < steps; j++) {
            const a = x + (u - x) * j / steps, b = y + (v - y) * j / steps;
            result.push([a + shift(a, b), b + shift(b + 124, a - 47)]);
        }
    });
    return result;
}

const rock = '#59503a', recess = '#302419', bronze = '#58482f', polished = '#897146', oxide = '#556451';

function cast(tile: WallTile) {
    const roll = random(1947);
    // The broken edge of the matrix follows the tail, then cuts in
    // at a sharp angle behind the skull.
    const contour: Polygon = [
        [23, 320], [32, 283], [58, 273], [126, 263], [141, 350], [138, 418], [147, 459],
        [180, 493], [223, 515], [279, 526], [313, 519], [426, 459], [517, 372],
        [625, 349], [609, 267], [660, 214], [706, 180], [767, 152], [811, 146],
        [883, 147], [974, 164], [1027, 184], [1083, 230], [1094, 315], [1110, 487],
        [1064, 541], [926, 570], [719, 608], [478, 650], [375, 665], [261, 670],
        [214, 664], [163, 644], [120, 620], [67, 577], [25, 379],
    ];
    tile(contour, rock, .22);

    // Bend each ridge along the bone. The raised crown narrows at
    // midshaft and widens again where the bones meet.
    function ridge(path: Point[], width: number, z: number, color = bronze) {
        const left: Point[] = [], right: Point[] = [];
        path.forEach(([x, y], i) => {
            const [a, b] = path[Math.max(0, i - 1)], [c, d] = path[Math.min(i + 1, path.length - 1)];
            const neck = Math.sin(Math.PI * i / (path.length - 1));
            const radius = width * (.57 - .21 * neck + .15 * roll()) / Math.hypot(c - a, d - b);
            const dx = (b - d) * radius, dy = (c - a) * radius;
            left.push([x + dx, y + dy]);
            right.push([x - dx, y - dy]);
        });
        const tip = (index: number, next: number): Point => {
            const [x, y] = path[index], [u, v] = path[next];
            const t = width * .32 / Math.hypot(x - u, y - v);
            return [x + (x - u) * t, y + (y - v) * t];
        };
        const last = path.length - 1;
        tile([tip(0, 1), ...left, tip(last, last - 1), ...right.reverse()], color, z);
    }
    function bone(path: Point[], width: number, z = 1) {
        ridge(path.map(([x, y]) => [x, y + width * .22]), width * 1.13, .42, recess);
        ridge(path, width * .86, z, bronze);
        const worn = path.slice(1, -2);
        ridge(worn.map(([x, y]) => [x, y - width * .26]), width * .22, z + .4, polished);
    }
    function tarnish(path: Point[]) {
        for (const [x, y] of path) {
            for (let i = 0; i < 7; i++) {
                const a = x + (roll() - .5) * 13, b = y + (roll() - .5) * 14;
                ridge([[a, b], [a + 3.7, b + roll() * 4 - 1]], .7 + roll() * 2.1, .25, oxide);
            }
        }
    }
    // A series of short knuckles breaks up the silhouette of the spine.
    function spine(path: Point[], start: number, end: number) {
        for (let i = 1; i < path.length; i++) {
            const [x, y] = path[i - 1], [u, v] = path[i];
            const w = start + (end - start) * i / (path.length - 1);
            const d = Math.hypot(u - x, v - y);
            function p(along: number, across: number): Point {
                return [x + (u - x) * along + (y - v) * across * w / d, y + (v - y) * along + (u - x) * across * w / d];
            }
            const peak = .46 + .48 * roll();
            tile([p(-.14, -.43), p(.22, -.78), p(.29, -peak), p(.68, -.54), p(.99, -.4), p(1.04, .33),
                p(.73, .58), p(.46, .36), p(.17, .52), p(-.12, .28)], roll() < .14 ? '#55563b' : bronze, .95 + .3 * roll());
            tile([p(.06, -.38), p(.46, -.52), p(.9, -.31), p(.59, -.18), p(.16, -.06)], polished, 1.5);
            if (w > 14) ridge([p(.08, -.14), p(.44, -.48), p(.63, -peak)], 4, 1.37);
        }
    }

    // Tail, pelvis and folded hind legs.
    spine(curve(106, 285, 55, 340, 39, 502, 168, 570), 3.4, 7);
    spine(curve(168, 570, 278, 630, 391, 608, 446, 549), 7, 11);
    spine(curve(446, 549, 548, 437, 555, 424, 686, 412), 11, 23);
    ridge(curve(615, 500, 640, 498, 721, 564, 729, 558), 6.7, .7);
    bone(curve(693, 429, 678, 457, 659, 463, 647, 504), 11, .84);
    bone(curve(699, 428, 740, 442, 752, 506, 734, 537), 14);
    bone(curve(732, 545, 689, 540, 671, 512, 616, 494), 12, 1.4);
    for (let i = 0; i < 3; i++) {
        const y = 481 + 9 * i;
        bone(curve(600 + 3 * i, y, 559, y + 17, 496 + 11 * i, y + 36, 496 + 12 * i, 548 + 10 * i), 5.7);
        ridge(curve(496 + 12 * i, 548 + 10 * i, 494 + 12 * i, 555 + 9 * i, 497 + 12 * i, 568 + 6 * i,
            501 + 12 * i, 575), 3.3, 1.2);
    }
    tile([[576, 425], [613, 405], [674, 377], [730, 390], [751, 420], [709, 436], [651, 428]], '#59482f', .72);
    tarnish(curve(650, 395, 695, 384, 650, 362, 714, 334));
    bone(curve(668, 365, 706, 366, 784, 347, 816, 336), 16);
    bone(curve(718, 393, 748, 388, 795, 370, 821, 349), 12);
    bone(curve(717, 421, 764, 437, 806, 444, 839, 483), 10);
    ridge(curve(738, 409, 774, 414, 817, 452, 838, 471), 8, .94);

    // Ribs fan down from the spine. Some are broken across the chest.
    for (let i = 0; i < 11; i++) {
        const x = 795 + i * 15, length = 25 + 67 * Math.sin(Math.PI * i / 13);
        const end = x + 16 - 7.7 * i, y = 376 + length;
        const rib = curve(x, 375, x - 6 - i * 3, 389, end + 5, y - 13, end, y);
        ridge(rib.slice(i % 3, i % 4 === 3 ? 12 : 17), 4.8 + 2.4 * roll(), .86, i % 4 === 0 ? '#685637' : bronze);
    }
    ridge(curve(807, 401, 846, 415, 869, 453, 894, 468), 4, 1.05);
    ridge(curve(843, 481, 867, 462, 921, 440, 935, 420), 7.4, .92);
    ridge(curve(811, 410, 837, 414, 838, 445, 878, 455), 4, 1.11);
    ridge(curve(850, 399, 847, 427, 847, 443, 887, 461), 4.6, 1.04);
    ridge(curve(847, 527, 841, 496, 889, 497, 906, 470), 8.2, .67);
    spine(curve(616, 414, 695, 423, 742, 405, 817, 380), 23, 16);
    spine(curve(817, 380, 881, 364, 932, 396, 987, 366).filter((_, i) => i % 2 === 0), 17, 20);

    // The forelimbs fold back toward the neck.
    bone(curve(964, 390, 970, 373, 990, 354, 1007, 342), 10);
    bone(curve(979, 359, 962, 350, 944, 329, 941, 319), 8);
    bone(curve(943, 318, 953, 310, 966, 297, 980, 289), 5);
    ridge([[976, 282], [950, 281], [935, 270], [924, 267], [921, 279]], 6, 1.23);
    ridge(curve(913, 398, 945, 396, 976, 404, 998, 415), 14, 1);
    ridge(curve(934, 406, 939, 396, 944, 395, 973, 417), 6, .9, polished);
    ridge(curve(963, 420, 951, 436, 923, 515, 924, 528), 10, .61);
    ridge(curve(959, 408, 995, 416, 959, 471, 976, 480), 9, 1.16);
    for (let i = 0; i < 3; i++) ridge(curve(981, 476 + 7 * i, 1006, 474 + 7 * i,
        1032, 504, 1071 - 13 * i, 443 + 17 * i), 5, .97);

    // Blue-green oxidation follows the inside of the curved neck.
    tarnish(curve(977, 368, 1005, 266, 975, 217, 921, 218));
    ridge(curve(995, 363, 1045, 326, 1014, 223, 884, 227), 24, .63, '#444029');
    spine(curve(987, 366, 1050, 332, 1011, 218, 887, 225), 21, 13);
    tile([[738, 227], [765, 213], [825, 209], [845, 200], [885, 212], [876, 251],
        [846, 256], [784, 245]], recess, .58);
    bone(curve(750, 225, 806, 208, 836, 224, 886, 211), 13);
    ridge(curve(753, 229, 783, 213, 816, 221, 845, 210), 16, 1.07);
    ridge(curve(744, 226, 772, 242, 837, 256, 866, 251), 9, 1.12);
    ridge(curve(757, 225, 786, 243, 825, 215, 870, 220), 8, 1.32);
    for (const x of [818, 845, 863]) ridge([[x, 219], [x + 6, 233], [x + 10, 246]], 6, 1.15);
    for (let i = 0; i < 6; i++) ridge([[769 + 7 * i, 219], [772 + 7 * i, 226]], 3, 1.68, polished);
}
