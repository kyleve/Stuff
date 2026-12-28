import { random, rectangle, type Point } from '../../rendering/geometry.ts';
import { captionInk, captionLetters } from '../caption.ts';
import { indSquare as pitch, type WallContext, type WallSubject } from './geometry.ts';

// The heavy joint stands just left of the step. Two much thinner
// seams run down either side of the next opening.
// https://www.nycsubway.org/perl/show?742
export function canalPosts({ sign, crop, tile }: WallContext, bottom: number) {
    const period = 42 * pitch;
    const start = sign.x - 4.5 * pitch;
    const first = Math.floor((crop.x - start) / period);
    const top = sign.y - 10.2 * pitch;
    for (let i = first; start + i * period < crop.x + crop.width; i++) {
        const x = start + i * period;
        const strip = (offset: number, w: number, color: string) =>
            tile(rectangle(x + offset * pitch, top, w * pitch, bottom - top), color, .12, 'plaster');
        strip(-.274, .546, '#242034');
        strip(-.207, .31, '#504566');
        strip(.173, .048, '#7c7491');
        strip(13.47, .055, '#76616a');
        strip(28.47, .055, '#6b5659');
    }
}

// Count from the left edge of each opening. The older grid
// starts partway into a square. The name ends at the fourth
// vertical joint in the narrow opening and the third in the wider one.
const joints = {
    2011: {
        gap: 4, width: 6.15, following: 19, top: -2.42, foot: 8, column: -.11, count: 6,
        nameEnd: 3, ink: '#e7e0d1', blue: '#1d3266', seams: [-13, 14], post: .04, half: .113,
    },
    2013: {
        gap: 2, width: 4.5, following: 6.5, top: -1, foot: 5, column: .276, count: 4,
        nameEnd: 4, ink: '#c6bda9', blue: '#283461', seams: [-11, 15.5], post: 2.25, half: .28,
    },
};

// The later skin of white tile is missing at an expansion joint.
// In the 2011 photo two courses of old blue show through. In the
// 2013 photo just the lower half of one remains visible. Both show
// the last three letters of the name one course below the new one.
// https://www.nycsubway.org/perl/show?119031
// https://www.nycsubway.org/perl/show?140376
export function canalJoint({ sign, bounds, caption, text }: WallSubject, year: keyof typeof joints) {
    const joint = joints[year];
    const narrow = year === 2013;
    const right = bounds.x + bounds.width;
    const end = Math.round((right - sign.x) / pitch);
    const start = sign.x + (end + joint.gap) * pitch;
    const next = start + joint.following * pitch;
    const edge = narrow && caption ? next + sign.width : start + joint.width * pitch;
    const last = caption ? captionLetters(text).letters.filter(l => l.width).slice(-3) : [];
    const at = (u: number, v: number): Point => [start + u * pitch, sign.y + v * pitch];
    const size = (x: number, y: number, w = 1, h = 1) => rectangle(...at(x, y), w * pitch, h * pitch);
    return {
        next,
        margin: { left: 0, right: edge + 1.5 * pitch - right },
        draw(context: WallContext, bottom: number) {
            const { tile, overhang, white, fired } = context;
            const rows = Math.round((bottom - sign.y) / pitch);
            const { top, width, foot, column, post, half, seams } = joint;
            // The new white courses on the far side of the narrow
            // joint start half a square later, up to the next seam.
            if (narrow) {
                for (let y = -1; y < rows; y++) {
                    for (let x = width; x < seams[1]; x++) tile(size(x, y), white);
                }
            }
            for (const x of seams) {
                tile(size(x - .037, -9, .074, rows + 9), '#413736', .03, 'plaster');
            }
            tile(size(post - half, -9.66, 2 * half, top + 9.66), '#110f11', .31, 'plaster');
            tile(size(post - .67 * half, -9.66, 1.34 * half, top + 9.66), '#1a1819', .35, 'plaster');
            tile(size(0, top, width, rows - top), '#504a43', -.53, 'cement');

            // Fill the recess before replacing the newer white pieces
            // over it. Even a one-letter edit leaves the old grid intact.
            for (let x = 0; x < joint.count; x++) {
                const u = column + x;
                const ink = last[x - joint.nameEnd + last.length];
                const w = !narrow && x === joint.count - 1 ? width - u : 1;
                tile(size(u, -.42, w, .5), '#1a1821', -.51);
                for (let y = -.42; y > top; y--) {
                    tile(size(u, Math.max(top, y - 1), w, Math.min(1, y - top)), joint.blue, -.51);
                }
                for (let row = 0; row < foot; row++) {
                    const face = size(u, row + .08, w);
                    if (row === 1 && ink) {
                        const marks = captionInk(ink.key, { style: 'ind', tablet: 'indCrosstownCaption' });
                        fired(face, '#242123', [{ marks, color: joint.ink }], -.5);
                    } else if (narrow && !x && row === 1 && last.length === 3) {
                        tile(face, '#241f1b', -.5);
                    } else tile(face, row || !narrow ? '#ece8df' : '#c9c2ac', -.5);
                }
            }
            mineralStains(context, at, narrow);

            if (narrow) {
                for (let y = -1; y < 5; y++) tile(size(0, y), white, -.16);
                tile([at(4.16, 1.99), at(4.5, 1.99), at(4.5, 3), at(4, 3)], white, -.16);
                tile(size(4, 3, .5), white, -.16);
                tile([at(3.61, 4), at(4.5, 4), at(4.5, 5), at(3, 5), at(3.25, 4.53)], white, -.16);
            } else {
                tile(size(1.5, 7), white, -.16);
                tile([at(2.5, 6), at(3.38, 6), at(3.5, 6.14), at(3.5, 7), at(2.5, 7)], white, -.16);
                tile(size(3.5, 6), white, -.16);
                for (let x = 2.5; x < 5.5; x++) tile(size(x, 7), white, -.16);
            }
            for (let y = foot; y < rows; y++) {
                for (let x = 0; x < width; x++) {
                    if (y >= 12 && y < 17 && (narrow ? !x || x === 4 : x === 5)) continue;
                    tile(size(x, y, Math.min(1, width - x)), white, -.16);
                }
            }
            if (narrow) {
                brokenPieces(context, at);
            } else {
                tile([at(1.96, 8), at(2, 7.64), at(2.48, 7.16), at(2.48, 8)], '#827965', -.26, 'cement');
                tile([at(0, 3.7), at(.13, 3.71), at(.45, 7.94), at(.39, 8)], '#5e4d43', -.43, 'cement');
            }
            const jamb = narrow ? width - .085 : -.045;
            overhang(size(jamb, top, .098, rows - top), '#352b21', .08,
                { kind: 'upright', reach: .58 * pitch, side: narrow ? 'left' : 'right' });
            overhang(size(0, top - .049, width, .12), '#1d1716', .08, { kind: 'ledge', reach: .43 * pitch });
        },
    };
}

type JointPoint = (x: number, y: number) => Point;

// The stains sit on the older surface. Several faint, overlapping
// marks leave a denser deposit where they collect against the joints.
function mineralStains({ stencil }: WallContext, at: JointPoint, narrow: boolean) {
    const roll = random(narrow ? 140376 : 119031);
    function stain(x: number, y: number, w: number, h: number, color: string) {
        stencil(Array.from({ length: 21 }, (_, i) => {
            const angle = i * 2 * Math.PI / 21;
            const radius = .65 + .65 * roll();
            return at(x + radius * w * Math.cos(angle), y + radius * h * Math.sin(angle));
        }), color);
    }
    const center = narrow ? 1.53 : 3.62;
    const radius = narrow ? .57 : .93;
    const height = narrow ? 5.06 : 6.11;
    for (let i = 0; i < 9; i++) {
        const x = center + radius * (roll() - .5);
        const y = height * (.1 + .8 * roll());
        stain(x, y, .69 * radius, 1.64, narrow ? '#d9d6d3' : '#d2d1cc');
    }
    for (let i = 0; i < 354; i++) {
        const x = center + (2 * roll() - 1) * radius;
        const y = roll() * height;
        const long = i % 3 === 0;
        const w = long ? .009 + .042 * roll() : .025 + .18 * roll();
        const h = long ? .79 * roll() : w * (1 + .48 * roll());
        stain(x, y, w, h, long ? '#d1c9bf' : narrow ? '#d7d2c9' : '#dad9d0');
    }
    if (narrow) {
        for (const x of [1.08, 1.23, 1.97]) {
            stain(x, 3.88, .074, 1.58, '#a99f94');
            stain(x, .87, .12, 1.18, '#aea18a');
        }
        stain(1.11, .61, .33, .86, '#94745b');
        stain(1.91, 2.78, .24, .064, '#564534');
        stain(1.24, 4.13, .36, .18, '#4f4136');
        stain(1.24, 4.64, .26, .49, '#94836c');
        for (const y of [2.19, 2.3, 2.42, 2.53]) {
            stencil([at(2.39, y), at(2.75, y + .21), at(2.64, y + .18), at(2.44, y + .068)], '#8c7c6d');
        }
    } else {
        for (const [x, y] of [[3.57, .82], [3.77, 4.1], [3.17, 5.22], [4.44, 4.42]]) {
            stain(x, y, .40, .69, '#b7b2a3');
            stain(x + .08, y - .081, .25, .66, '#9a9285');
        }
        stain(3.21, .72, .47, .39, '#544930');
        stain(3.35, 5.18, .38, .42, '#4c402a');
        stain(3.19, 5.57, .53, .39, '#b8b17e');
        stain(3.94, 4.31, .18, .79, '#867567');
        stain(.64, 3.87, .24, .078, '#928171');
    }
}

// A corner has broken away across the joint between the older
// white squares. The cuts below it reach into the newer layer.
function brokenPieces({ tile, stencil }: WallContext, at: JointPoint) {
    const chip = (color: string, ...points: Point[]) =>
        tile(points.map(([x, y]) => at(x, y)), color, -.31, 'cement');
    chip('#999186', [-.33, 1], [-.17, .69], [0, .56], [0, 1]);
    chip('#382d2b', [.75, 1], [.82, .87], [.99, .78], [1, 1]);
    chip('#625649', [3.52, 3.12], [3.97, 3.03], [4, 4], [3.58, 4], [3.43, 3.69], [3.62, 3.42]);
    chip('#51483f', [1.87, 5.02], [2.53, 4.92], [2.22, 5.13], [2.05, 5.39], [2.02, 5.22]);
    chip('#413630', [.01, 8], [.21, 8], [.07, 8.29]);
    chip('#292326', [.89, 5], [1.02, 4.85], [1.07, 5]);
    const roll = random(832);
    for (let i = 0; i < 87; i++) {
        const x = 1.1 + 2.9 * roll();
        const y = (i % 2 || x > 2.98 ? 4 : 5) + .058 * (roll() - .5);
        stencil([at(x, y), at(x + .11, y - .04), at(x + .07, y + .114 * roll())], '#887659');
    }
    for (const [x, y, dx, dy] of [[1.64, 5, .31, .73], [3, 4.98, .61, -.93], [3.19, 4.46, .37, -.45], [3.88, 3.18, .23, -1.43]]) {
        stencil([at(x, y), at(x + .071, y), at(x + dx, y + dy), at(x + .47 * dx, y + .51 * dy)], '#635b4b');
    }
}
