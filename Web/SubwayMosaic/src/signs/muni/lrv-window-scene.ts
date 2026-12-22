import * as THREE from 'three';
import type { BaySign } from '../bay/bay-art.ts';
import { brushes } from '../bay/cab-glass.ts';
import { sideWindow } from './muni-electronic.ts';
import { cabinLight, holdOn } from './muni-lrv.ts';
import { box, place, texture } from '../../rendering/scene-parts.ts';
import { fontFamily } from '../sign-layout.ts';

function finish(color: number, metalness = .3, roughness = .46) {
    return new THREE.MeshStandardMaterial({ color, metalness, roughness });
}

function decal() {
    const canvas = document.createElement('canvas');
    canvas.width = 1830;
    canvas.height = 81;
    const ctx = canvas.getContext('2d')!;
    ctx.scale(3, 3);
    ctx.fillStyle = '#d6c3a8';
    ctx.beginPath();
    ctx.roundRect(0, 0, 610, 27, 7);
    ctx.fill();
    ctx.fillStyle = '#221e1b';
    ctx.textAlign = 'center';
    ctx.font = '800 19px ' + fontFamily;
    ctx.fillText(holdOn, 305, 19, 536);
    return texture(canvas);
}

function interior(scene: THREE.Scene, w: number, h: number, face: HTMLCanvasElement) {
    const top = h / 2;
    const span = 12 * w;
    const black = finish(0x271e17, .32, .48);
    const chrome = finish(0xf2e7cd, .89, .14);
    box(scene, finish(0x998271), [span, 5 * w, .26], [0, 0, -.51]);
    box(scene, finish(0x897467, .35, .34), [span, .86, .49], [0, top + 1.39, -.46], .17);
    box(scene, finish(0x151411), [span, 3 * w, .18], [0, top + .56 - 1.5 * w, -.28]);
    box(scene, black, [span, .46, .39], [0, top + .23, -.13], .066);
    box(scene, black, [span, .44, .33], [0, -top - .22, -.082], .085);
    box(scene, finish(0xb29c86), [span, .43, .29], [0, top + .77, -.21], .044);
    const label = decal();
    const strip = new THREE.MeshStandardMaterial({ map: label, alphaTest: .5 });
    place(scene, new THREE.PlaneGeometry(6.1, .27), strip, [0, top + .79, -.055]);
    const mirrored = new THREE.MeshBasicMaterial({ map: label, transparent: true, opacity: .095 });
    place(scene, new THREE.PlaneGeometry(6.1, .24), mirrored, [0, top + 1.19, -.21]).scale.y = -1;

    // The curved lip reflects the actual display, foreshortened vertically.
    const reflection = new THREE.MeshBasicMaterial({ map: texture(face), transparent: true, opacity: .29, color: 0xffc472 });
    place(scene, new THREE.PlaneGeometry(w, .19), reflection, [0, -top - .29, .09]).scale.y = -1;
    const glass = new THREE.MeshStandardMaterial({ metalness: .66, roughness: .21, transparent: true, opacity: .10 });
    place(scene, new THREE.PlaneGeometry(w, h), glass, [0, 0, .084]);

    const y = -top - .86;
    const window = finish(0x42545a, .36, .44);
    box(scene, black, [span, .08, .15], [0, y - .32, -.12], .026);
    for (const x of [-.54, .02, .58]) {
        box(scene, window, [w * .52, 4.3, .47], [x * w, y - 2.61, -.31], .23);
    }
    const tube = new THREE.CylinderGeometry(.08, .08, span, 32);
    place(scene, tube, chrome, [0, y, .08]).rotation.z = Math.PI / 2;
    for (const x of [-.33 * w, .22 * w]) {
        place(scene, new THREE.CylinderGeometry(.062, .062, w, 24), chrome, [x, y - w / 2, .08]);
        place(scene, new THREE.CylinderGeometry(.11, .11, .4, 24), chrome, [x, y, .08]).rotation.z = Math.PI / 2;
        place(scene, new THREE.CylinderGeometry(.10, .085, .19, 24), chrome, [x, y - .082, .097]);
        for (const offset of [-.13, .13]) place(scene, new THREE.SphereGeometry(.023, 12, 8), black, [x + offset, y, .181]);
    }
    for (const end of [-1, 1]) {
        place(scene, new THREE.CylinderGeometry(.16, .16, 6 * w, 48), chrome, [end * (w / 2 + .36), 0, .21]);
    }
}

// Bevel the rubber around an open frame so the sign, poles and lamps
// behind the pane remain visible right up to its curved corners.
function outline(w: number, h: number, radius: number) {
    const shape = new THREE.Shape();
    const x = w / 2 - radius;
    const y = h / 2 - radius;
    const quarter = Math.PI / 2;
    shape.absarc(x, y, radius, 0, quarter, false);
    shape.absarc(-x, y, radius, quarter, 2 * quarter, false);
    shape.absarc(-x, -y, radius, 2 * quarter, 3 * quarter, false);
    shape.absarc(x, -y, radius, 3 * quarter, 4 * quarter, false);
    shape.closePath();
    return shape;
}

function side(scene: THREE.Scene, sign: BaySign, w: number, h: number) {
    const siemens = sign.style === 'siemens';
    const top = h / 2;
    const y = top + .17 - w / 2;
    const span = w * 12;
    const black = finish(0x0b0e13, .12, .62);
    const silver = finish(0xc9d1d9, .44, .46);
    const metal = finish(0x868584, .75, .22);
    const band = (mat: THREE.Material, at: number, height: number, z: number, radius = 0) =>
        box(scene, mat, [span, height, .12], [0, at, z - .06], radius);
    band(silver, top + 1.32, 1.84, .06);
    band(silver, top - w - 1.22, 2.48, .06);
    band(black, top - w - 2.5 - w * 1.5, w * 3 + .16, -.18);
    band(finish(0xd43225), top - w - 1.45, .74, .071);
    band(black, top + .39, .11, .067);
    band(silver, top + .398, .046, .11, .02);
    if (!siemens) {
        for (let i = 0; i < 6; i++) band(silver, top + .55 + i * .13, .102, .11, .046);
    }
    const trim = finish(siemens ? 0x181c20 : 0x3c4653);
    const radius = siemens ? .09 : .28;
    const body = outline(span, w + .34, .01);
    body.holes.push(outline(w + .73, w + .29, radius + .15));
    place(scene, new THREE.ShapeGeometry(body), trim, [0, y, .01]);
    for (const inset of [0, .078]) {
        const frame = outline(w + .74 - inset * 2, w + .3 - inset * 2, radius + .15 - inset);
        frame.holes.push(outline(w + .59 - inset * 2, w + .15 - inset * 2, radius + .075 - inset));
        const rim = new THREE.ExtrudeGeometry(frame, { depth: .18, bevelSize: .014, bevelThickness: .019, bevelSegments: 4 });
        place(scene, rim, inset ? black : trim, [0, y, -.064 + inset / 2]);
    }

    box(scene, black, [w + .12, h + .16, .21], [0, -.02, -.13], .047);
    for (const end of [-1, 1]) {
        const x = end * (w / 2 - .24);
        box(scene, black, [.14, .24, .09], [x, top + .09, -.013], .016);
        place(scene, new THREE.SphereGeometry(.027, 12, 8), metal, [x, top + .11, .027]);
    }
    const back = finish(0x2d2925);
    // The far side projects smaller than the opening. Extend it beyond
    // the frame so daylight cannot leak in around the corners.
    box(scene, back, [w + 1.8, w + 2.6, .18], [0, y, -1.42]);
    const window = finish(siemens ? 0x525f68 : 0xafaba1, .15, .92);
    for (const x of [-.65, -.04, .57]) {
        box(scene, window, [w * .54, w * .63, .42], [x * w, -top - .8 - w * .315, -1.24], .21);
    }
    const diffuser = document.createElement('canvas');
    diffuser.width = 1;
    diffuser.height = 64;
    const light = diffuser.getContext('2d')!;
    const { box: fill, vertical } = brushes(light);
    fill(0, 0, 1, 64, vertical(0, 64, ...cabinLight));
    const lamp = new THREE.MeshBasicMaterial({ map: texture(diffuser), transparent: true, opacity: siemens ? .52 : .88 });
    place(scene, new THREE.PlaneGeometry(w + 1.2, .43), lamp, [0, -top - .27, -.79]);
    for (const x of [-.44, .07, .39]) {
        place(scene, new THREE.CylinderGeometry(.06, .06, w, 28), metal, [x * w, y, -.46]);
        place(scene, new THREE.CylinderGeometry(.091, .091, .07, 24), metal, [x * w, -top - .18, -.46]);
    }

    const canvas = document.createElement('canvas');
    canvas.width = 1280;
    canvas.height = Math.round(1280 * w / (w + .44));
    const ctx = canvas.getContext('2d')!;
    ctx.scale(canvas.width / (100 * w + 44), canvas.height / (100 * w));
    ctx.translate(22, 17);
    sideWindow(ctx, w * 100, sign.lighting ?? 'station');
    const glazing = new THREE.MeshBasicMaterial({ map: texture(canvas), transparent: true, depthWrite: false });
    const pane = new THREE.PlaneGeometry(w + .44, w);
    place(scene, pane, glazing, [0, y, .105]);
    for (const end of [-1, 1]) {
        const x = end * (w + (siemens ? .89 : 1.33));
        place(scene, new THREE.ShapeGeometry(outline(w + .64, w + .2, radius + .1)), black, [x, y, .054]);
        place(scene, pane, glazing, [x, y, .105]);
    }
}

export function windowCab(scene: THREE.Scene, sign: BaySign, w: number, h: number, face: HTMLCanvasElement) {
    if (sign.option === 'Inside') interior(scene, w, h, face);
    else side(scene, sign, w, h);
}
