import * as THREE from 'three';
import type { BaySign } from './bay-art.ts';
import { box, place, texture } from '../../rendering/scene-parts.ts';
import { cladding, finish, lamp, repeat, seam, shadow, tube } from './bay-station-materials.ts';

// Aim the light down the wall so the metal housing above a tube
// does not catch a second, overexposed reflection at night.
function wallLights(scene: THREE.Scene, y: number, z: number, power: number) {
    for (const x of [-2, 2]) {
        const lamp = new THREE.SpotLight(0xfff7e8, power, 10, .94, .72);
        lamp.position.set(x, y, z);
        lamp.target.position.set(x, 0, 0);
        scene.add(lamp, lamp.target);
    }
}

export function market(scene: THREE.Scene, sign: BaySign, w: number, h: number) {
    const blue = sign.option === 'Montgomery blue';
    const steel = finish(0x534944, .65, .37);
    const cream = cladding(['#847969', '#f6f4ea', '#dad4c9'], 31, 2, seam);
    const paint = cladding(blue ? ['#1751a5', '#1a54bb', '#154090'] : ['#cd2934', '#c71d2a', '#ac1622'], 31, 1, seam);
    box(scene, cream, [31 * w, 16, .25], [0, h / 2, -.26]);
    box(scene, paint, [31 * w, h, .11], [0, 0, -.08]);
    const top = h / 2;
    shadow(scene, 31 * w, .24, [0, top - .09, .015]);
    tube(scene, steel, 31 * w, .052, [0, top + .084, 0]);
    repeat(scene, steel, [.112, .173, .148], Array.from({ length: 45 }, (_, i) => [(i - 22) * 2.68 + .86, top + .08, 0]));
    // A pair of contact shadows crosses the panel above the red raceway.
    const shade = new THREE.MeshBasicMaterial({ color: 0x331a09, transparent: true, opacity: .13 });
    for (const lift of [.7, .83]) box(scene, shade, [31 * w, .036, .01], [0, top + lift, -.121]);
    box(scene, steel, [31 * w, .025, .07], [0, -top, -.045]);
    box(scene, steel, [31 * w, .22, 12], [0, top + 2.92, 4]);
    repeat(scene, finish(0x9c9186), [74, .13, .13], Array.from({ length: 52 }, (_, i) => [0, top + 2.8, i * .18]));
    box(scene, new THREE.MeshBasicMaterial({ color: 0xfff7e3 }), [60, .09, .49], [0, top + 2.676, 3.1]);
    box(scene, steel, [31 * w, 2, 8], [0, -top - 2.38, 2]);
    for (const z of [1.3, 2.8]) tube(scene, steel, 60, .08, [0, -top - 1.35, z]);
    lamp(scene, 0xfff6e3, 3.4, [-2, top + 2.1, 1.5]);
    if (sign.lighting === 'night') wallLights(scene, top + 2.35, 3.1, 22);
}

// The sign reads as one long source in the curved steel. A point light
// array would break the reflection into a string of bright dots.
function conduitReflection(length: number, w: number, y: number, z: number) {
    const sheet = document.createElement('canvas');
    sheet.width = 192;
    sheet.height = 256;
    const ctx = sheet.getContext('2d')!;
    const values = ctx.createImageData(sheet.width, sheet.height);
    // A horizontal cylinder wraps U around its circumference. Put the
    // specular highlight halfway between the viewer and the panel.
    const angle = Math.atan2(-y, -z) / 2;
    for (let i = 0; i < sheet.width; i++) {
        const normal = Math.PI * 2 * (i + .5) / sheet.width;
        const response = Math.max(0, Math.cos(normal - angle));
        const power = (response ** 18 * .39 + response ** 116 * .61) / (y * y + z * z);
        for (let j = 0; j < sheet.height; j++) {
            const x = Math.abs(((j + .5) / sheet.height - .5) * length);
            const alpha = Math.min(1, Math.max(0, .5 + (w / 2 - x) / .7));
            const at = 4 * (j * sheet.width + i);
            values.data[at] = values.data[at + 1] = values.data[at + 2] = 154 * alpha * power;
            values.data[at + 3] = 255;
        }
    }
    ctx.putImageData(values, 0, 0);
    return texture(sheet);
}

// The return light from the edge fades up the wall inside the cutout.
function wallSpill(scene: THREE.Scene, w: number) {
    const glow = new THREE.PlaneGeometry(w + 1, .67, 16, 8);
    const positions = glow.getAttribute('position');
    const colors = new THREE.BufferAttribute(new Float32Array(positions.count * 4), 4);
    for (let i = 0; i < positions.count; i++) {
        const x = Math.abs(positions.getX(i));
        const y = positions.getY(i) / .67 + .5;
        colors.setXYZW(i, .52, .75, 1, .21 * (1 - y) ** 2 * Math.min(1, Math.max(0, w / 2 - x + .5)));
    }
    glow.setAttribute('color', colors);
    const haze = new THREE.MeshBasicMaterial({
        vertexColors: true, blending: THREE.AdditiveBlending, transparent: true, depthWrite: false,
    });
    place(scene, glow, haze, [0, .75, -.89]);
}

export function central(scene: THREE.Scene, w: number) {
    const span = w + 1.28;
    const enamel = cladding(['#e2dfd6', '#fffdf5', '#ebe6de'], 1, 1, ctx => {
        ctx.scale(512 / span, 512 / 2.96);
        ctx.fillStyle = '#151311';
        ctx.fillRect(0, 0, span, .14);
        ctx.fillRect(0, 0, .12, 2.96);
        // Each fiber cement panel has a solid perimeter and twelve
        // staggered rows. The holes stay round as the board widens.
        for (let row = 0; row < 12; row++) {
            for (let x = .37 + row % 2 * .2; x < span - .25; x += .4) {
                ctx.beginPath();
                ctx.arc(x, .45 + row * .2, .07, 0, Math.PI * 2);
                ctx.fill();
            }
        }
    });
    // The sign sits above the middle of an open panel. A narrow line
    // crosses over it and a separate bundle fills the space underneath.
    const conduit = finish(0x1c1d20, .41, .39);
    const clasp = finish(0x9d9686, .66, .32);
    const backing = cladding(['#473f37', '#615f5c', '#1a1715'], 15, 1, seam);
    box(scene, backing, [15 * span, 3.1, .2], [0, -.26, -1]);
    for (const x of [-.34 * w, .29 * w]) box(scene, conduit, [.06, 2.96, .27], [x, -.26, -.74]);
    for (const [i, y] of [.965, -.71, -1.13, -1.55].entries()) {
        const radius = i ? .2 : .085;
        const z = i ? -.47 : -.65;
        const pipe = conduit.clone();
        pipe.emissive.set(0x6f80a2);
        pipe.emissiveMap = conduitReflection(span + .48, w, y, z);
        tube(scene, pipe, span + .48, radius, [0, y, z]);
        if (i) tube(scene, finish(0x464641), span + .48, .009, [0, y - .093, z + .18]);
        shadow(scene, span, radius, [0, y - radius, -.83]);
        tube(scene, clasp, .09, radius + .014, [.24 * w + i * .05, y, z]);
    }
    box(scene, finish(0xd3caa9), [.36, .09, .02], [.13 * w, -.745, -.27]);
    box(scene, finish(0xd39b26), [.19, .134, .019], [.17 * w + .10, -.765, -.272]).rotation.z = -.08;
    const bays: [number, number, number][] = [];
    for (let col = -6; col <= 6; col++) {
        for (let row = -8; row <= 8; row++) {
            if (col || row) bays.push([col * span, row * 2.96 - .26, -.08]);
        }
    }
    repeat(scene, enamel, [span, 2.96, .25], bays);
    shadow(scene, span, .39, [0, 1.025, -.28]);
    shadow(scene, w, .29, [0, -.65, -.24]);
    lamp(scene, 0xfff4dd, .77, [-3.1, 1.7, 2]);
    wallSpill(scene, w);
}

export function bartWall(scene: THREE.Scene, sign: BaySign, w: number, h: number, wall: boolean) {
    const stripe = sign.style === 'bart-stripe';
    const steel = finish(0x28201e, .56, .41);
    const clip = finish(0x634c40, .65, .33);
    const top = stripe ? h / 2 : h / 2 + 1.58;
    const z = stripe ? .009 : -.12;
    const span = wall ? 120 : 6.48;
    if (stripe || wall) {
        for (const y of [top - .285, top - 1.065]) {
            tube(scene, steel, span, .043, [0, y, z]);
            for (const x of [-8.82, -2.94, 2.94, 8.82]) {
                if (Math.abs(x) > span / 2) continue;
                tube(scene, clip, .096, .065, [x, y, z]);
                tube(scene, steel, .018, .013, [x, y, z + .066], 'z');
            }
        }
    }
    if (!wall) return;
    const red = sign.option === 'Montgomery burgundy';
    const band = cladding(red ? ['#642338', '#843549', '#6b2839'] : ['#b9411b', '#e55b31', '#b93914'], 20, 1, seam);
    if (stripe) {
        band.metalness = .032;
        band.roughness = .63;
        for (const x of [-3.26, 3.26]) box(scene, clip, [.019, h, .01], [x, 0, .004]);
    } else {
        shadow(scene, w, .18, [0, -h / 2 - .086, -.212]);
    }
    shadow(scene, span, .22, [0, top - 1.42, -.216]);
    const plaster = cladding(['#c6b89f', '#e2dac6', '#cdc3ac'], 21, 7, seam);
    box(scene, plaster, [120, 18, .13], [0, top - 1.32 - 9, -.325]);
    box(scene, band, [120, 1.32, .1], [0, top - .66, z - .084]);
    const slats = finish(0xb39677, .28, .58);
    box(scene, steel, [120, .2, 30], [0, top + .19, 14]);
    repeat(scene, slats, [.119, .13, 24], Array.from({ length: 720 }, (_, i) => [(i - 360) * .136, top + .075, 11.77]));
    box(scene, steel, [120, .11, .21], [0, top - .023, 4.15]);
    box(scene, clip, [112, .33, .62], [0, top - .09, 6.66]);
    const bulb = new THREE.MeshBasicMaterial({ color: 0xfffce4 });
    for (const x of [-3.6, 0, 3.6]) box(scene, bulb, [3.35, .06, .155], [x, top - .094, 4.16]);
    lamp(scene, 0xffe8c5, 1.85, [-2.46, top - .31, 2.11]);
    if (sign.lighting === 'night') wallLights(scene, top - .29, 4.16, 15);
    box(scene, steel, [120, .5, 38], [0, top - 4.4, 16]);
    repeat(scene, clip, [.19, .09, 2.7], Array.from({ length: 105 }, (_, i) => [(i - 52) * .65, top - 4.14, 1.55]));
    for (const z of [.83, 2.4]) tube(scene, clip, 112, .08, [0, top - 4.1, z]);
}
