import { CylinderGeometry, Vector3, type Group, type Material } from 'three';
import { part, sample, surface, trim, type XYZ } from '../car/parts.ts';
import { powell } from './dimensions.ts';
import type { Finishes } from './finish.ts';

const up = new Vector3(0, 1, 0);
export function rod(g: Group, material: Material, radius: number, start: XYZ, end: XYZ) {
    const axis = new Vector3(...end).sub(new Vector3(...start));
    const mesh = part(g, material, new CylinderGeometry(radius, radius, axis.length(), 9));
    mesh.position.set(...start).addScaledVector(axis, 0.5);
    mesh.quaternion.setFromUnitVectors(up, axis.normalize());
}

// Each billboard reads left to right as seen from the street. Mirroring
// the whole car would also reverse the hand-lettered panels.
export function sideSign(g: Group, material: Material, x: number, y: number, z: number, w: number, h: number) {
    const half = Math.sign(x) * w / 2;
    const row = (v: number): XYZ[] => [[x, v, z + half], [x, v, z - half]];
    surface(g, material, [row(y + h / 2), row(y - h / 2)]);
}

export function endSign(g: Group, material: Material, y: number, z: number, w: number, h: number) {
    const half = Math.sign(z) * w / 2;
    const row = (v: number): XYZ[] => [[-half, v, z], [half, v, z]];
    surface(g, material, [row(y + h / 2), row(y - h / 2)]);
}

type Join = (position: number, height: number, relief: number) => XYZ;

// The transom is timber above a genuinely open, curved cutout. Both
// faces are finished because the grip view sees the inside of the sash.
export function sash(g: Group, m: Finishes, width: number, point: Join, guardBars: number) {
    const half = width / 2, bottom = powell.sill + 0.013;
    const arc = (d: number, y: number, rise: number) => sample(12, t => point((2 * t - 1) * half, y + 4 * t * (1 - t) * rise, d));
    const crown = (d: number) => arc(d, powell.eave - 0.162, 0.047);
    for (const s of [-1, 1]) {
        surface(g, m.oak, [arc(s * 0.026, powell.eave - 0.014, 0), crown(s * 0.026)]);
        trim(g, m.mahogany, 0.009, crown(s * 0.027));
    }
    for (let i = 0; i < guardBars; i++) {
        const y = bottom + 0.158 + i * 0.143;
        rod(g, m.silver, 0.009, point(-half, y, 0.048), point(half, y, 0.048));
    }
    surface(g, m.mahogany, [crown(-0.026), crown(0.026)]);
    surface(g, m.glass, [crown(0), arc(0, bottom, 0)]);
    rod(g, m.gold, 0.008, point(-half, bottom, 0.026), point(half, bottom, 0.026));
}
