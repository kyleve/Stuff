import { Group, Mesh, type BufferGeometry } from 'three';
import { block, sample, sides, surface, weld, type XYZ } from '../car/parts.ts';
import type { Finishes } from './finish.ts';
import { aperture, attach, decal, windscreen } from './panels.ts';
import { cabDepth, cabSlope, rail } from './dimensions.ts';
import { coupler, footplate, guards, lights } from './hardware.ts';

// Form the pressing and all its fittings together, in end-local space.
// For z' = z + f(x) the inverse transpose subtracts f'(x) * nz from nx.
// Preserving the original split normals keeps the trim edges crisp.
function formCab(face: Group) {
    for (const child of weld(face).children) {
        if (!(child instanceof Mesh)) continue;
        const geometry = child.geometry as BufferGeometry;
        const points = geometry.getAttribute('position');
        const normals = geometry.getAttribute('normal');
        for (let i = 0; i < points.count; i++) {
            const x = points.getX(i);
            points.setZ(i, points.getZ(i) + cabDepth(x) - rail.endWall);
            normals.setX(i, normals.getX(i) - cabSlope(x) * normals.getZ(i));
        }
        geometry.normalizeNormals();
    }
}

// A rounded return around the two upper corners runs all the way back
// to the end door. Keep the back edge straight while the front follows
// the bow, so there is no daylight between the recess and its jambs.
function vestibule(face: Group, m: Finishes) {
    const { jamb, eave, recess, endWall } = rail;
    const top = rail.lintel;
    const radius = 0.067;
    const front = (x: number, y: number): XYZ => [x, y, cabDepth(x) - endWall];
    const lip: XYZ[] = [], boundary: XYZ[] = [];
    for (const s of sides) {
        const arc = sample(8, t => {
            const a = t * Math.PI / 2;
            return front(s * (jamb - radius + radius * Math.cos(a)), top - radius + radius * Math.sin(a));
        });
        const corner = arc.map(() => front(s * jamb, eave));
        if (s < 0) {
            lip.push(...arc, ...sample(12, t => front((2 * t - 1) * (jamb - radius), top)).slice(1, -1));
            boundary.push(...corner, ...sample(12, t => front((2 * t - 1) * jamb, eave)).slice(1, -1));
        } else {
            lip.push(...arc.reverse());
            boundary.push(...corner);
        }
    }
    surface(face, m.steel, [boundary, lip]);
    lip.unshift(front(-jamb, rail.floor - 0.045));
    lip.push(front(jamb, rail.floor - 0.045));
    const behind = (depth: number) => lip.map(([x,y]): XYZ => [x, y, -depth]);
    surface(face, m.sill, [lip, behind(0.062)]);
    surface(face, m.iron, [behind(0.062), behind(recess - 0.031)]);
    surface(face, m.black, [behind(recess - 0.031), behind(recess + 0.034)]);
    block(face, m.iron, [0, 1.046, -0.071], [jamb * 2, 0.197, 0.115]);
}

function endDoor(g: Group, m: Finishes) {
    const z = -rail.recess;
    const width = rail.jamb * 2;
    aperture(g, m, [0, 2.579, z], [width, 1.176], [0.545, 0.941], 0.074);
    block(g, m.black, [0, 2.579, z - 0.038], [0.613, 1.026, 0.026]);
    surface(g, m.steel, [1.139, 1.334, 1.641, 1.991].map(y =>
        sample(12, t => [width * (0.5 - t), y, z])));
    block(g, m.sill, [0, 1.163, z + 0.002], [width, 0.051, 0.015]);
    for (const s of sides) block(g, m.sill, [s * 0.376, 2.137, z + 0.004], [0.03, 1.933, 0.019]);
    block(g, m.iron, [-0.283, 1.956, z + 0.006], [0.145, 0.021, 0.016]);
    block(g, m.marker, [0.228, 2.014, z + 0.005], [0.151, 0.031, 0.009]);
    for (const y of [1.295, 2.316, 3.072]) block(g, m.sill, [-0.369, y, z + 0.017], [0.056, 0.072, 0.034]);
}

// Horizontal pressed ribs run from the doorway, around the corners,
// and onto the sides. Use the same bend as the outer stainless panels.
function cheek(g: Group, m: Finishes, side: number) {
    const { jamb, skirt, brow } = rail;
    const at = (y: number, z = 0) => sample(18, t => [side * (jamb + (brow - jamb) * t), y, z]);
    const base = 1.96;
    surface(g, m.steel, [at(skirt), at(base)]);
    for (const y of rail.belt) {
        surface(g, m.steel, [at(y - 0.017), at(y - 0.006, 0.012), at(y + 0.008, 0.011), at(y + 0.016)]);
    }
    windscreen(g, m, side, base);
}

export function cabEnd(body: Group, m: Finishes, leading: boolean) {
    const face = new Group();
    for (const side of sides) {
        cheek(face, m, side);
        lights(face, m, side * rail.markerX, leading);
    }
    // The rollsign and its casing sit behind the right window at both ends.
    const x = rail.pane;
    block(face, m.black, [x, 2.6, -0.159], [0.783, 1.116, 0.141]);
    decal(face, m.rollsign, [x, 2.591, -0.066], 0.706, 0.996);
    guards(face, m);
    formCab(face);
    vestibule(face, m);
    endDoor(face, m);
    footplate(face, m);
    coupler(face, m);
    face.rotation.y = leading ? Math.PI : 0;
    face.position.z = leading ? -rail.endWall : rail.endWall;
    attach(body, face);
}
