import { rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { disc, indSquare as pitch, type WallContext } from './geometry.ts';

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
