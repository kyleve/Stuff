import * as THREE from 'three';
import { box, contactShadow, place, texture } from '../rendering/scene-parts.ts';
import type { View } from '../mosaic/layout.ts';
import type { Plate } from './plates.ts';
import type { StreetSign } from './street.ts';
import { noise } from './grain.ts';
import { socket, type Projection } from './projection.ts';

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

export function post(group: THREE.Object3D, length: number, wear: number, center: number, corner?: Projection) {
    const lamp = corner?.mount === 'lamp';
    const map = texture(zinc(wear));
    map.wrapT = THREE.RepeatWrapping;
    map.repeat.y = length / 25;
    map.offset.y = .5 - map.repeat.y / 2;
    const material = new THREE.MeshStandardMaterial({
        color: lamp ? 0x35383c : 0xffffff, map, metalness: .39, roughness: lamp ? .38 : .47, bumpMap: map, bumpScale: .026,
    });
    const cylinder = new THREE.CylinderGeometry(2.08, 2.08, length, 64, 1, true, Math.PI);
    place(group, cylinder, material, [corner ? 0 : poleX, center, corner ? 0 : poleZ]);
    if (lamp) {
        const black = new THREE.MeshStandardMaterial({ color: 0x262828, roughness: .32, metalness: .55 });
        for (const end of [-1, 1]) {
            for (const [radius, height, offset] of [[2.46, .27, 0], [2.37, .92, .6], [2.58, .46, 1.3]]) {
                const rim = new THREE.CylinderGeometry(radius, radius, height, 48);
                place(group, rim, black, [0, end * (6.7 + offset), 0]);
            }
            const bead = new THREE.TorusGeometry(2.35, .21, 10, 48).rotateX(Math.PI / 2);
            place(group, bead, black, [0, end * 8.42, 0]);
        }
    }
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

export function clamp(group: THREE.Object3D, sign: StreetSign, plate: Plate, reach: number) {
    const { height, y: offset } = plate;
    const old = sign.era === 'humpback', top = plate.bracketTop ?? 0;
    const map = texture(zinc(sign.wear));
    map.repeat.set(.16, .37);
    const brace = new THREE.MeshStandardMaterial({
        map, color: old ? 0x787877 : 0xffffff, roughness: .43, metalness: .32, bumpMap: map, bumpScale: .03,
    });
    const metal = new THREE.MeshStandardMaterial({ color: 0xc1c6cc, roughness: .28, metalness: .57 });
    const edge = new THREE.MeshStandardMaterial({ color: 0x33302f, roughness: .6 });
    const base = (height + top) / -2 - offset;
    // Only the lip and its bolts project over the sign face. The web
    // behind the blade still meets the same socket and band.
    const lip = .97 * reach, front = .445 * reach;
    box(group, brace, [lip + .51, height - top + .18, front - .085], [(lip - .51) / 2, base, (front + .085) / 2], .069);
    box(group, brace, [.5, height - top + .14, 1.45], [-.27, base, -.47], .08);
    box(group, brace, [1.4, height - top + .18, .21], [.21, base, old ? -.64 : -.31], .041);
    box(group, metal, [.055, height - top + .10, .064], [lip - .058, base, front - .025], .023);
    for (const y of [-offset - top - .63, .63 - height - offset]) {
        bolt(group, metal, .54 * reach, y, front, .33 * reach);
        const band = new THREE.CylinderGeometry(2.135, 2.135, .52, 64, 1, true);
        place(group, new THREE.CylinderGeometry(2.091, 2.091, .66, 64, 1, true), edge, [poleX, y - .06, poleZ]);
        place(group, new THREE.CylinderGeometry(2.127, 2.145, .05, 64, 1, true), metal, [poleX, y + .264, poleZ]);
        place(group, band, metal, [poleX, y, poleZ]);
        box(group, brace, [.77, .77, .31], [-1.14, y, .71], .07);
        box(group, metal, [.47, .39, .24], [-1.14, y, .88], .04);
        box(group, edge, [.064, .34, .028], [-1.13, y, 1], .012);
    }
    if (sign.city === 'nyc' && sign.era === 'modern') bolt(group, metal, .54 * reach, base, front, .315 * reach);
    if (old) for (const x of [8.03, 15.97]) bolt(group, metal, x, -1.37, .015, .136);
}

export function support(scene: THREE.Object3D, plates: Plate[], view: View, modern: boolean) {
    const [blade, number] = plates;
    const x = blade.x + blade.width / 2;
    const top = -(number ?? blade).y, base = -blade.y - blade.height;
    const bottom = -view.y - view.height * 1.1 - 2;
    const iron = new THREE.MeshStandardMaterial({ color: modern ? 0x898a86 : 0x353b39, roughness: .49, metalness: .58 });
    const pole = new THREE.CylinderGeometry(1.35, 1.35, top - bottom, 48);
    place(scene, pole, iron, [x, (top + bottom) / 2, -2]);
    turning(scene, iron, x, base, -2, [[1.34, -1.1], [1.62, -.96], [1.68, -.83], [1.68, -.54], [1.45, -.47], [1.45, .5]]);
    cap(scene, iron, x, top, -2, modern);
    rails(scene, plates, iron);
}

function turning(scene: THREE.Object3D, iron: THREE.Material, x: number, y: number, z: number, profile: [number, number][]) {
    const points = profile.map(([radius, rise]) => new THREE.Vector2(radius, rise));
    place(scene, new THREE.LatheGeometry(points, 48), iron, [x, y, z]);
}

function cap(scene: THREE.Object3D, iron: THREE.Material, x: number, y: number, z: number, modern: boolean) {
    turning(scene, iron, x, y, z, modern ? [[1.4, -.2], [1.44, .12], [1.37, .25], [0, .32]] : [
        [1.36, -.3], [1.39, .12], [1.45, .17], [1.45, .3], [.68, .42], [.61, .82],
        [.87, 1.01], [.87, 1.14], [.31, 1.38], [.2, 2.53], [0, 2.62],
    ]);
}

export function cappedPost(group: THREE.Object3D, corner: Projection, length: number) {
    const { top, bottom } = corner;
    const iron = new THREE.MeshStandardMaterial({ color: 0x3f4340, metalness: .6, roughness: .45 });
    place(group, new THREE.CylinderGeometry(1.61, 1.7, length, 48), iron, [0, bottom - length / 2, 0]);
    place(group, new THREE.CylinderGeometry(.9, .95, top - bottom, 32), iron, [0, (top + bottom) / 2, 0]);
    turning(group, iron, 0, bottom, 0, [
        [1.61, -2.1], [1.93, -1.94], [1.93, -1.7], [1.7, -1.57], [1.67, -1.21],
        [1.49, -.9], [1.12, -.61], [1.1, -.39], [1.57, -.36], [1.57, -.12], [.92, .15],
    ]);
    cap(group, iron, 0, top, 0, false);
}

export function rack(group: THREE.Object3D, plates: Plate[], centered: boolean) {
    const iron = new THREE.MeshStandardMaterial({ color: centered ? 0x4b504e : 0x828787, metalness: .58, roughness: .49 });
    rails(group, plates, iron);
    if (!centered) return;
    const x = plates[0].width / 2;
    for (const plate of plates) {
        const y = -plate.y - plate.height / 2;
        place(group, new THREE.CylinderGeometry(1.02, 1.02, 1.1, 32), iron, [x, y, -1.5]);
    }
}

function rails(scene: THREE.Object3D, plates: Plate[], iron: THREE.Material) {
    const [blade, number] = plates;
    const x = blade.x + blade.width / 2;
    for (const plate of plates) {
        box(scene, iron, [plate.width - .4, .72, .55], [x, -plate.y - plate.height / 2, -.41], .075);
    }
    if (number) {
        for (const side of [-1, 1]) box(scene, iron, [.66, 2.3, .45], [x + side * 3.3, -blade.y, -.41], .055);
    }
}
