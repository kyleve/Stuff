import * as THREE from 'three';
import { box, place } from '../../rendering/scene-parts.ts';
import type { View } from '../../mosaic/layout.ts';
import type { NewYorkSign } from '../street.ts';
import { crestProfile } from './plate.ts';

// Raised rolled edges run the length of the rectangular blades. A strip
// at each change of slope is enough, even on a high-resolution export.
function rolled(width: number, height: number, sign: NewYorkSign) {
    const fold = sign.era === 'borough' ? .84 : .59;
    const edge = [[0, .04], [.07, .095], [fold - .19, .114], [fold - .11, .082], [fold + .04, .012], [fold + .13, 0]];
    const upper = sign.era === 'modern' && sign.district
        ? [[0, .04], [.07, .09], [.17, .075], [.29, 0]] : edge;
    const profile = upper.concat(edge.map(([y, z]) => [height - y, z]).reverse());
    const face = new THREE.PlaneGeometry(width, height, 1, profile.length - 1);
    const { position, uv } = face.attributes;
    for (const [row, [y, z]] of profile.entries()) {
        for (const i of [2 * row, 2 * row + 1]) {
            position.setY(i, height / 2 - y);
            position.setZ(i, z);
            uv.setY(i, 1 - y / height);
        }
    }
    face.computeVertexNormals();
    return face;
}

export function newYorkBlank(group: THREE.Object3D, plate: View, sign: NewYorkSign, left: boolean) {
    const { width, height } = plate;
    const old = sign.era === 'humpback';
    const metal = new THREE.MeshStandardMaterial({ color: old ? 0x373331 : 0x777872, metalness: .52, roughness: .44 });
    if (!old) {
        box(group, metal, [width + .015, height + .015, .116], [width / 2, -height / 2, -.078], .038);
        return rolled(width, height, sign);
    }

    const crest = crestProfile(left);
    const shape = new THREE.Shape();
    shape.moveTo(crest[0][0], -crest[0][1]);
    for (const p of crest.slice(1)) {
        if (p.length === 2) shape.lineTo(p[0], -p[1]);
        else shape.bezierCurveTo(p[0], -p[1], p[2], -p[3], p[4], -p[5]);
    }
    shape.closePath();
    const body = new THREE.ExtrudeGeometry(shape, { depth: .38, bevelThickness: .105, bevelSize: .12, bevelSegments: 5 });
    place(group, body, metal, [0, 0, -.49]);
    const face = new THREE.ShapeGeometry(shape, 24);
    const { position, uv } = face.attributes;
    for (let i = 0; i < position.count; i++) uv.setXY(i, position.getX(i) / width, 1 + position.getY(i) / height);
    face.translate(-width / 2, height / 2, 0);
    return face;
}
