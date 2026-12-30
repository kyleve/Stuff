import * as THREE from 'three';
import { noise } from '../grain.ts';
import { box, contactShadow, place, texture } from '../../rendering/scene-parts.ts';
import type { View } from '../../mosaic/layout.ts';
import type { NewYorkSign } from '../street.ts';
import type { Plate } from '../plates.ts';
import { socket } from '../projection.ts';
import { crest } from './plate.ts';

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

export function newYorkBlank(group: THREE.Object3D, plate: View, sign: NewYorkSign) {
    const { width, height } = plate;
    const old = sign.era === 'humpback';
    const metal = new THREE.MeshStandardMaterial({ color: old ? 0x373331 : 0x777872, metalness: .52, roughness: .44 });
    if (!old) {
        box(group, metal, [width + .015, height + .015, .116], [width / 2, -height / 2, -.078], .038);
        return rolled(width, height, sign);
    }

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

// Tiny spangles in the zinc, longer vertical streaks and islands of
// exposed steel. Keep one recent finish while editing the lettering.
let latest: { wear: number; sheet: HTMLCanvasElement } | undefined;

function zinc(wear: number) {
    if (latest?.wear === wear) return latest.sheet;
    const sheet = document.createElement('canvas');
    sheet.width = 256;
    sheet.height = 512;
    const c = sheet.getContext('2d')!;
    const image = c.createImageData(sheet.width, sheet.height);
    const pixels = image.data;
    for (let y = 0, i = 0; y < sheet.height; y++) {
        for (let x = 0; x < sheet.width; x++, i += 4) {
            const grain = noise(x, y);
            const patch = noise(.06 * x + 17, .054 * y);
            const chips = noise(.32 * x, .37 * y);
            const runs = noise(x, y * .013);
            const patina = .4 * patch + .27 * chips + .19 * grain + .14 * runs;
            const rust = Math.max(0, Math.min(1, 13 * (patina - .78 + wear * .21)));
            const light = 152 + grain * 66 + runs * 27 - chips * 52 - patch * 49;
            pixels[i] = light - 9 + rust * 7;
            pixels[i + 1] = light + 2 - rust * 62;
            pixels[i + 2] = light + 9 - rust * 104;
            pixels[i + 3] = 255;
        }
    }
    c.putImageData(image, 0, 0);
    latest = { wear, sheet };
    return sheet;
}

const poleX = -socket.end, poleZ = -socket.front;

export function post(group: THREE.Object3D, length: number, wear: number, center: number) {
    const map = texture(zinc(wear));
    map.wrapT = THREE.RepeatWrapping;
    map.repeat.y = length / 25;
    map.offset.y = .5 - map.repeat.y / 2;
    const material = new THREE.MeshStandardMaterial({ map, metalness: .39, roughness: .47, bumpMap: map, bumpScale: .026 });
    const cylinder = new THREE.CylinderGeometry(2.08, 2.08, length, 64, 1, true, Math.PI);
    place(group, cylinder, material, [poleX, center, poleZ]);
}

function bolt(group: THREE.Object3D, metal: THREE.Material, x: number, y: number, z: number, radius: number) {
    const rim = new THREE.MeshStandardMaterial({ color: 0x423d36, roughness: .66 });
    const shade = contactShadow();
    place(group, new THREE.PlaneGeometry(radius * 3.8, radius * 3.8), shade,
        [x + .22 * radius, y - .25 * radius, z + .008]);
    const axis = Math.PI / 2;
    place(group, new THREE.CylinderGeometry(radius, radius, .04, 30).rotateX(axis), rim, [x, y, z + .026]);
    const ring = new THREE.TorusGeometry(radius * .86, radius * .106, 10, 32);
    place(group, ring, metal, [x, y, z + .052]);
    const cap = new THREE.CylinderGeometry(radius * .56, radius * .8, radius * .43, 6).rotateX(axis);
    place(group, cap, metal, [x, y, z + radius * .36]).rotation.z = y * .31;
}

export function clamp(group: THREE.Object3D, sign: NewYorkSign, plate: Plate) {
    const { height } = plate;
    const old = sign.era === 'humpback', top = plate.bracketTop ?? 0;
    const map = texture(zinc(sign.wear));
    map.repeat.set(.16, .37);
    const brace = new THREE.MeshStandardMaterial({
        map, color: old ? 0x787877 : 0xffffff, roughness: .43, metalness: .32, bumpMap: map, bumpScale: .03,
    });
    const metal = new THREE.MeshStandardMaterial({ color: 0xc1c6cc, roughness: .28, metalness: .57 });
    const edge = new THREE.MeshStandardMaterial({ color: 0x33302f, roughness: .6 });
    const base = (height + top) / -2;
    // The mounting slot holds an inch of the painted surface. The web
    // returns behind the sign and the straps wrap around the post.
    box(group, brace, [1.48, height - top + .18, .36], [.23, base, .265], .069);
    box(group, brace, [.5, height - top + .14, 1.45], [-.27, base, -.47], .08);
    box(group, brace, [1.4, height - top + .18, .21], [.21, base, old ? -.64 : -.31], .041);
    box(group, metal, [.055, height - top + .10, .064], [.912, base, .42], .023);
    for (const y of [-top - .63, .63 - height]) {
        bolt(group, metal, .54, y, .445, .33);
        const band = new THREE.CylinderGeometry(2.135, 2.135, .52, 64, 1, true);
        place(group, new THREE.CylinderGeometry(2.091, 2.091, .66, 64, 1, true), edge, [poleX, y - .06, poleZ]);
        place(group, new THREE.CylinderGeometry(2.127, 2.145, .05, 64, 1, true), metal, [poleX, y + .264, poleZ]);
        place(group, band, metal, [poleX, y, poleZ]);
        box(group, brace, [.77, .77, .31], [-1.14, y, .71], .07);
        box(group, metal, [.47, .39, .24], [-1.14, y, .88], .04);
        box(group, edge, [.064, .34, .028], [-1.13, y, 1], .012);
    }
    if (sign.era === 'modern') bolt(group, metal, .54, base, .445, .315);
    if (old) for (const x of [8.03, 15.97]) bolt(group, metal, x, -1.37, .015, .136);
}
