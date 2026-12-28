import { rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { captionSquares } from '../caption.ts';
import { downtownTablet } from '../ind/downtown.ts';
import { crossingName } from './spring-catalog.ts';
import { firedNumber } from './eighth-marker.ts';
import { disc, indSquare as pitch, type WallContext, type WallSubject } from './geometry.ts';

// A bent conduit crosses the blue band immediately to the right of
// the former exit. Its galvanized strap ends just above the black edge.
// https://commons.wikimedia.org/wiki/File:Spring_St_IND_td_(2018-11-07)_09.jpg
export function springConduit({ sign, crop, tile, overhang }: WallContext, top: number) {
    const x = sign.x + sign.width;
    const world = (shape: Polygon) => shape.map(([u, v]): Point => [x + u * pitch, top + v * pitch]);
    const metal = (shape: Polygon, color: string, z: number) => tile(world(shape), color, z, 'plaster');
    const plate = (u: number, v: number, w: number, h: number, color: string, z: number) =>
        metal(rectangle(u, v, w, h), color, z);

    metal(disc(4.3, -6, .435), '#312b28', .87);
    metal(disc(4.3, -6, .337), '#07080a', .92);
    plate(1.06, 1.52, .24, .71, '#736c5f', .57);
    plate(1.08, 1.65, .16, .53, '#bbb6a5', .64);
    metal(disc(1.18, 2.06, .071), '#322b24', .81);
    metal(disc(1.19, 2.044, .034), '#e8e7dd', .88);

    // The pipe turns from the ceiling toward the wall and follows a
    // quarter circle in the wall plane before the first strap.
    function edge(r: number): Point[] {
        const u = .9 - r;
        const bend = Array.from({ length: 11 }, (_, i): Point => {
            const angle = i * Math.PI / 20;
            return [.9 - r * Math.cos(angle), 1 + r * Math.sin(angle)];
        });
        return [[u + 3.9, -6], [u, .12], ...bend];
    }
    function bend(r: number, width: number, color: string, z: number) {
        metal([...edge(r), ...edge(r + width).reverse()], color, z);
    }
    bend(.22, .56, '#09090e', 1);
    bend(.36, .36, '#141115', 1.13);
    bend(.55, .033, '#2c2520', 1.21);
    metal(disc(.43, .15, .302), '#151419', 1.34);
    metal(disc(.46, .125, .278), '#0b0a0d', 1.43);
    metal([[.54, 1.34], [.7, 1.41], [.63, 1.55], [.48, 1.47]], '#8d7e62', 1.52);

    // Keep each length fixed when the export exposes more wall.
    for (let left = .9; x + left * pitch < crop.x + crop.width; left += 18) {
        overhang(world(rectangle(left, 1.22, 18, .56)), '#09080e', 1, { kind: 'ledge', reach: .46 * pitch });
        plate(left, 1.28, 18, .36, '#171314', 1.13);
        plate(left, 1.42, 18, .037, '#312a28', 1.21);
        plate(left + .15, 1.189, .27, .64, '#302926', 1.34);
        plate(left + .17, 1.21, .23, .41, '#605e5d', 1.45);
        plate(left + .17, 1.407, .23, .05, '#e9e7db', 1.53);
    }
}

// The same missing enamel above the arrow shows up eleven years
// apart. Mark the chips on the wall, leaving the exit free to move.
// https://www.nycsubway.org/perl/show?73011
// https://commons.wikimedia.org/wiki/File:NYC,_to_Vandam.jpg
// https://commons.wikimedia.org/wiki/File:Spring_St_IND_td_(2018-11-15)_13_-_SP_G.jpg
export function vandamRepairs({ sign, stencil }: WallContext) {
    const mark = (shape: Polygon, color: string) =>
        stencil(shape.map(([u, v]) => [sign.x + u * pitch, sign.y + v * pitch]), color);
    const right = Math.ceil(sign.width / pitch - 1e-6) + 8;
    mark(rectangle(right, 1, 2, 1), '#61544b');
    mark(rectangle(right + .05, 1.07, 1.88, .84), '#837766');
    mark([[3.68, 5.983], [3.71, 5.85], [3.86, 5.774], [4.04, 5.78],
        [4.27, 5.85], [4.31, 5.94], [4.15, 5.986]], '#61574d');
    mark([[4.43, 5.98], [4.55, 5.88], [4.7, 5.9], [4.76, 5.98]], '#6c615a');
    mark([[2.47, -2.28], [2.6, -2.58], [2.83, -2.64], [2.88, -2.46]], '#96877b');
    mark([[2.62, -2.38], [2.76, -2.61], [2.88, -2.54], [2.82, -2.435]], '#322e30');
    mark([[2.42, -1], [3.49, -1], [3.13, -.932], [3.02, -.805], [2.61, -.86]], '#837361');
    mark([[-8.46, -.992], [-6.53, -.992], [-7.47, -.89], [-8, -.934], [-8.23, -.77]], '#a19389');
    mark([[-7.97, -.807], [-7.58, -.701], [-7.42, -.5], [-7.15, -.601], [-7.46, -.397],
        [-7.76, -.324], [-7.589, -.561], [-7.704, -.701]], '#998c7c');
}

// Only the right edge of the dark poster survives in the 1999 view.
// https://www.nycsubway.org/perl/show?755
export function springPoster({ sign, tile, overhang }: WallContext) {
    const right = sign.x - 11.54 * pitch;
    const y = sign.y + 2.55 * pitch;
    const box = (inset: number) => rectangle(right - (15 - inset) * pitch, y + inset * pitch,
        (15 - 2 * inset) * pitch, (11.3 - 2 * inset) * pitch);
    overhang(box(0), '#46413c', .53, { kind: 'upright', reach: .4 * pitch });
    tile(box(.064), '#a7998b', .71, 'plaster');
    tile(box(.21), '#2e2438', .78, 'plaster');
}

// The name and its street arrow sit nine columns before the
// underpass. The next short name is above the lower landing.
// https://commons.wikimedia.org/wiki/File:Spring_St_IND_td_(2018-11-05)_04_-_Underpass.jpg
// https://commons.wikimedia.org/wiki/File:Spring_St_IND_td_(2018-11-15)_22_-_Underpass.jpg
export function springNeighbor({ sign, bounds, badge }: WallSubject) {
    const name = badge || crossingName;
    const tablet = downtownTablet({ text: name + ' ST.' }, { setting: 'spring' }, pitch);
    const right = sign.x + Math.min(-9, Math.floor((bounds.x - sign.x) / pitch) - 2) * pitch;
    const left = right - tablet.width - 2 * tablet.inset;
    const top = sign.y - pitch;
    const next = sign.x + (Math.ceil(sign.width / pitch - 1e-6) + 14) * pitch;
    return {
        left,
        draw(context: WallContext) {
            const { tile, crop, fired } = context;
            if (next < crop.x + crop.width) {
                const at = next + (Math.floor((crossingName.length - name.length) / 2) + name.length / 2) * pitch;
                firedNumber(context, name, at, top, 'indCrosstownCaption');
            }
            if (right < crop.x - pitch || left > crop.x + crop.width + pitch) return;
            const x0 = left + tablet.inset;
            const startOfCrop = crop.x - pitch - x0;
            tablet.draw((shape, material) => {
                if (shape.every(([x]) => x < startOfCrop)) return;
                const rim = material === 'outer';
                const color = rim ? '#061f61' : material === 'letter' ? '#d6c9b1' : '#0d0c20';
                tile(shape.map(([x, y]) => [x0 + x, top + tablet.inset + y]),
                    color, 0, rim ? 'satin' : 'smalti');
            });
            const squares = captionSquares({ style: 'ind', tablet: 'indSpring', directions: [{ text: name, arrow: 'left' }] });
            const start = left + Math.floor(((right - left) / pitch - squares.length) / 2 + .001) * pitch;
            squares.forEach((marks, i) => {
                if (Array.isArray(marks)) fired(rectangle(start + i * pitch, top + 6 * pitch, pitch, pitch),
                    '#0e0c0e', [{ marks, color: '#ded6c1' }]);
            });
        },
    };
}
