import { random, rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { markerLine } from '../ind-marker.ts';
import { disc, indSquare as pitch, type WallContext, type WallSubject } from './geometry.ts';

type Destinations = [street: string, first: string, second: string];
export interface Directory {
    offset: number;
    face: 'removed' | { left: Destinations; right: Destinations };
}

// The sheet and its mounting marks have the same footprint. Let an
// added exit or ornament move them down before fitting the bench.
// https://www.nycsubway.org/perl/show?899
// https://commons.wikimedia.org/wiki/File:Clinton_Washington_Crosstown_2_vc.jpg
export function directory({ sign, bounds }: WallSubject, { face, offset }: Directory) {
    const center = sign.x + sign.width / 2 + offset * pitch;
    const top = Math.max(sign.y + sign.height, bounds.y + bounds.height) + .21 * pitch;
    const x = Math.min(bounds.x, center - 9 * pitch);
    const right = Math.max(bounds.x + bounds.width, center + 9 * pitch);
    return {
        bounds: { x, y: bounds.y, width: right - x, height: top + 4.52 * pitch - bounds.y },
        draw(context: WallContext) {
            if (face === 'removed') return remnants(context, center, top);
            const { overhang, fired, tile } = context;
            const cut = (u: number, v: number, w: number, h: number) =>
                rectangle(center + u * pitch, top + v * pitch, w * pitch, h * pitch);
            overhang(cut(-9, 0, 18, 4.52), '#171522', .34, { kind: 'ledge', reach: .28 * pitch });
            tile(cut(-8.96, .06, 17.92, .09), '#514357', .43, 'plaster');
            // Use a single printable enamel face. The lettering is
            // narrower on the left to accommodate the longer names.
            const ink: Polygon[] = [];
            function line(text: string, u: number, v: number, length: number) {
                const { letters, width } = markerLine(text);
                for (const { face } of letters) {
                    for (const mark of face) ink.push(mark.map(([a, b]) => [u + length * a / width, v + .86 * b]));
                }
            }
            line(face.left[0], -5.79, .77, 5.4);
            line(face.right[0], .34, .77, 6.04);
            for (const row of [1, 2]) {
                line(face.left[row], -8.13, .77 + row * 1.02, 7.85);
                line(face.right[row], .34, .77 + row * 1.02, 7.72);
            }
            // The arrows and rule are red ink on the same enamel as
            // the names. Only the screws rise above the printed face.
            const red: Polygon[] = [rectangle(-.062, .76, .124, 2.95)];
            for (const side of [-1, 1]) {
                const tip = side * 8.23, w = side === -1 ? 2.22 : -1.83;
                red.push([[tip, 1.19], [tip + .64 * w, .99], [tip + .64 * w, 1.39]],
                    rectangle(tip + .61 * w, 1.106, .39 * w, .168));
            }
            const layer = (color: string, marks: Polygon[]) => ({
                color,
                marks: marks.map(mark => mark.map(([x, y]): Point => [(8.43 + x) / 16.86, (y - .56) / 3.4])),
            });
            fired(cut(-8.43, .56, 16.86, 3.4), '#eeeae3', [layer('#11101b', ink), layer('#960f1a', red)], .48);
            for (const side of [-1, 1]) {
                for (const y of [.52, 2.26, 4]) {
                    tile(disc(center + side * 8.73 * pitch, top + y * pitch, .043 * pitch), '#89777e', .54, 'plaster');
                }
            }
        },
    };
}

function remnants({ tile, stencil }: WallContext, center: number, top: number) {
    const roll = random(419);
    for (const u of [-8, -4, 0, 4, 8]) {
        for (const v of [.09, 4.28]) {
            const x = center + u * pitch;
            const y = top + (v + .062 * roll()) * pitch;
            tile(disc(x, y, .107 * pitch), '#ac8b71', -.21, 'plaster');
            tile(disc(x, y - .019 * pitch, .071 * pitch), '#341e16', -.72, 'plaster');
        }
    }
    // Dirt below the lip survives in a broken line and two short
    // runs up the sides. It crosses the joints without filling them.
    for (let i = 0; i < 77; i++) {
        const x = center + (roll() - .5) * 16.26 * pitch;
        const y = top + (4.04 + .41 * roll()) * pitch;
        const w = (.04 + .29 * roll()) * pitch;
        const h = (.015 + .082 * roll()) * pitch;
        const stain = Array.from({ length: 10 }, (_, j): Point => {
            const a = Math.PI * j / 5;
            return [x + w * Math.cos(a), y + h * Math.sin(a) * (roll() + .36)];
        });
        stencil(stain, i % 3 ? '#c9b69a' : '#a08772');
    }
    for (const u of [-8.13, 8.02, 8.49]) {
        stencil(rectangle(center + u * pitch, top + .24 * pitch, .058 * pitch, 4 * pitch), '#a18b71');
    }
}
