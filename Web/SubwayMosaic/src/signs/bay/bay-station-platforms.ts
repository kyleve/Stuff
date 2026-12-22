import * as THREE from 'three';
import { castroTrack } from '../muni/muni-metro.ts';
import type { BaySign } from './bay-art.ts';
import { diffuser } from './diffuser.ts';
import { softLayer } from './cab-glass.ts';
import { box, contactShadow, place, type ScenePlate } from '../../rendering/scene-parts.ts';
import { cladding, finish, lamp, repeat, seam, shadow, tube } from './bay-station-materials.ts';

export function wayfinding(map: THREE.Texture, plate: ScenePlate, sign: BaySign) {
    const night = sign.lighting === 'night';
    // The black face masks the diffuser everywhere except the white
    // lettering, which skews cooler on the newer destination signs.
    const face = diffuser(map, 'uniform');
    face.emissive.set(sign.style === 'bart-transfer' ? 0xf9f3ff : 0x82caff);
    face.lightMapIntensity = 8.8;
    face.emissiveIntensity = night ? .53 : .33;
    // Scatter a little light across the acrylic in panel coordinates.
    // The plate texture is shared by the preview and tiled PNG exports.
    const { canvas, width, height } = plate;
    const ctx = canvas.getContext('2d')!;
    ctx.save();
    ctx.setTransform(canvas.width / width, 0, 0, canvas.height / height, 0, 0);
    softLayer(ctx, width, height, 4, night ? .14 : .075, layer => {
        layer.drawImage(canvas, 0, 0, width, height);
    }, 'lighter');
    ctx.restore();
    return face;
}

export function suspended(scene: THREE.Scene, w: number, h: number, classic: boolean) {
    const dark = finish(0x211f20, .54);
    const steel = finish(0x938678, .63, .32);
    const ceiling = h / 2 + .86;
    for (const x of [-.32 * w, .32 * w]) {
        tube(scene, dark, .9, .031, [x, ceiling - .42, -.09], 'y');
        for (const y of [ceiling - .05, ceiling - .8]) {
            tube(scene, steel, .07, .055, [x, y, -.09], 'y');
            box(scene, dark, [.27, .05, .19], [x, y + (y < ceiling - .2 ? -.045 : .045), -.09], .01);
        }
    }
    const diffuser = new THREE.MeshBasicMaterial({ color: 0xfffaee });
    const panel = cladding(['#9b9289', '#dedbcf', '#b8b5a6'], 20, 1, seam);
    box(scene, dark, [96, .22, 56], [0, ceiling + .2, -14]);
    if (classic) {
        // Lake Merritt has a continuous slotted ceiling and a flush light
        // strip between the old name board and the wall across the tracks.
        repeat(scene, finish(0xafa495), [.245, .12, 22], Array.from({ length: 270 }, (_, i) => [(i - 135) * .276, ceiling + .07, -2]));
        box(scene, panel, [96, 12, .3], [0, ceiling - 6, -9]);
        box(scene, finish(0x994737), [96, 1.14, .23], [0, ceiling - .61, -8.7]);
        box(scene, dark, [96, .16, .22], [0, ceiling - 1.24, -8.7]);
        for (const x of [-6.4, -3.2, 0, 3.2, 6.4]) {
            box(scene, dark, [3.2, .084, .34], [x, ceiling - .042, -5.3]);
            box(scene, diffuser, [3.02, .062, .24], [x, ceiling - .076, -5.3]);
        }
        // This older sign has painted lettering. A second row of
        // fluorescents on the platform side lights the face at night.
        for (const side of [-1, 1]) {
            lamp(scene, 0xfff2d9, 1.46, [side * 2, ceiling - .51, -5.3]);
            lamp(scene, 0xfff6e9, 12, [side * w * .24, ceiling - .36, 2.48]);
        }
    } else {
        // Looking along the island platform, the fluorescent troffers
        // converge behind the sign on either side of the center piers.
        box(scene, panel, [9, .26, 54], [0, ceiling + .14, -13]);
        repeat(scene, dark, [5.74, .04, .035], Array.from({ length: 31 }, (_, i) => [0, ceiling + .01, 11 - i * 1.65]));
        repeat(scene, steel, [.021, .023, 54], Array.from({ length: 7 }, (_, i) => [i * .87 - 2.61, ceiling, -13]));
        const tiled = cladding(['#827e65', '#989481', '#867f68'], 1, 1, ctx => {
            for (let x = 0; x < 8; x++) for (let y = 0; y < 8; y++) {
                ctx.fillStyle = ['#c0b991', '#ddd1b5', '#a3a390', '#838567', '#d1c5ae'][(x * 3 + y * x + y) % 5];
                ctx.fillRect(x * 64, y * 64, 62, 63);
            }
        });
        const facing = cladding(['#211e1d', '#665b4e', '#92836b', '#302c24'], 13, 1, seam);
        for (const side of [-1, 1]) {
            box(scene, steel, [1.2, .64, 54], [side * 4.62, ceiling - .21, -13]);
            tube(scene, steel, 53, .064, [side * 4, ceiling - .12, -13], 'z');
            box(scene, dark, [.62, .17, 54], [side * 3.23, ceiling - .02, -13]);
            repeat(scene, diffuser, [.44, .1, 3.74], Array.from({ length: 13 }, (_, i) => [side * 3.23, ceiling - .086, 10 - i * 4]));
            box(scene, steel, [2.79, .82, 54], [side * 6.59, ceiling - .2, -13]);
            box(scene, facing, [.32, 8, 52], [side * 7.6, -2.1, -14]);
            box(scene, dark, [3.52, .22, 54], [side * 5.87, -4.43, -13]);
            tube(scene, steel, 53, .083, [side * 4.7, -4.27, -13], 'z');
            repeat(scene, steel, [.42, 7.2, .72], Array.from({ length: 8 }, (_, i) => [side * 7.36, -1.81, -i * 5]));
            // The fixtures continue past the sign toward the viewer. The
            // near pair lights the hangers and face, the far pair the platform.
            const light = side > 0 ? 0xffefdc : 0xe2efff;
            lamp(scene, light, 5, [side * 3.23, ceiling - .49, -3.3]);
            lamp(scene, light, 3.4, [side * 3.23, ceiling - .49, 2.64]);
        }
        box(scene, dark, [16, 8, .24], [0, -2, -32]);
        for (const z of [-7.5, -17.5, -27.5]) {
            box(scene, tiled, [2.68, 7, 1.18], [0, ceiling - 3.5, z], .045);
            box(scene, dark, [1.91, .88, .08], [0, -.17, z + .59]);
            repeat(scene, steel, [.012, .8, .05], Array.from({ length: 24 }, (_, i) => [i * .074 - .86, -.17, z + .62]));
            box(scene, finish(0x157a8e), [.67, 1.79, .035], [.02, -1.54, z + .605]);
            box(scene, dark, [.48, .73, .1], [.12, -1.23, z + .64]);
            box(scene, steel, [.35, .25, .12], [.12, -1.34, z + .69]);
            shadow(scene, 2.68, .54, [0, ceiling - .26, z + .6]);
        }
    }
    const floor = cladding(['#ad775a', '#a16f57', '#9c6346'], 12, 78, ctx => {
        seam(ctx);
        ctx.strokeStyle = '#3f2517';
        ctx.lineWidth = 16;
        ctx.strokeRect(0, 0, 512, 512);
    });
    box(scene, floor, [8, .39, 54], [0, -4.19, -13]);
    for (const side of [-1, 1]) box(scene, finish(0xf4bc3f), [.54, .09, 54], [3.71 * side, -4, -13]);
}

export function castro(scene: THREE.Scene, w: number, h: number) {
    // The near row of ceiling lights grazes the post without relighting
    // the tracks and wall on the far side of the station.
    const downlight = new THREE.PointLight(0xffe3c7, 5.4, 5.1);
    downlight.position.set(-.88, 2.13, 1.65);
    scene.add(downlight);
    const tile = cladding(['#563632', '#a16852', '#64362e'], 30, 2, ctx => {
        ctx.fillStyle = '#4f271e55';
        for (let i = 0; i < 32; i++) {
            ctx.fillRect(0, i * 16, 512, 1);
            for (let x = i % 2 * 20; x < 512; x += 40) ctx.fillRect(x, i * 16, 1, 16);
        }
    });
    const dark = finish(0x0c0a0d);
    const caution = finish(0xffd655);
    const concrete = cladding(['#89877f', '#aaa799', '#79756a'], 5, 1, seam);
    const handrail = finish(0xb8b4ab, .54, .31);
    const bulb = new THREE.MeshBasicMaterial({ color: 0xfffceb });
    box(scene, tile, [96, 7.4, .14], [0, 2.1, -5.8]);
    const pier = cladding(['#734539', '#814e3c', '#734539'], 6, 23, seam);
    box(scene, pier, [.72, 3.1, .72], [-2.9, 1.15, -5.38]);
    // Leave a well above the escalator so the stair flight clears the ceiling.
    box(scene, dark, [96, .32, 14], [0, 2.54, 3.15]);
    repeat(scene, dark, [96, .12, .06], Array.from({ length: 24 }, (_, i) => [0, 2.33, i * .35 - 3.8]));
    box(scene, dark, [96, .29, .69], [0, 1.95, -5.41]);
    for (const y of [1.12, 1.21]) tube(scene, dark, 96, .008, [0, y, -1.68]);
    shadow(scene, 96, .89, [0, 1.37, -5.7]);
    for (const x of [-6, -3.45, -.9, 1.65, 4.2, 6.75]) {
        tube(scene, bulb, .047, .123, [x, 1.8, -4.86], 'y');
        lamp(scene, 0xffd3af, 1.84, [x, 1.46, -5.13]);
    }

    // Opposite platform, with the orange escalator behind the stair rail.
    const angle = Math.atan(.48);
    const pitch = .137;
    const posts = 58;
    const run = pitch * (posts - 1);
    const span = run / Math.cos(angle);
    const x = .34 + run / 2;
    const y = run / 2 * Math.tan(angle);
    box(scene, finish(0xe76520), [span, .69, .12], [x, y + .33, -4.91]).rotation.z = angle;
    box(scene, dark, [span, .046, .14], [x, y + .721, -4.9]).rotation.z = angle;
    const tread = cladding(['#c39874', '#634b39'], 1, 1, seam);
    repeat(scene, tread, [.148, .08, .4], Array.from({ length: posts }, (_, i) =>
        [.34 + i * pitch, i * pitch * Math.tan(angle) + .025, -4.66]));
    box(scene, concrete, [span, .42, .25], [x, y - .25, -4.39]).rotation.z = angle;
    box(scene, handrail, [span, .062, .09], [x, y + .52, -4.33], .028).rotation.z = angle;
    repeat(scene, handrail, [.025, .55, .066], Array.from({ length: posts }, (_, i) =>
        [.34 + i * pitch, .22 + i * pitch * Math.tan(angle), -4.33]));
    box(scene, finish(0x9e7761), [96, .085, 2.42], [0, -.302, -4.56]);
    box(scene, caution, [96, .094, .39], [0, castroTrack.edgeY, castroTrack.edgeZ]);
    box(scene, dark, [96, 1.65, .16], [0, -1.18, -3.44]);
    shadow(scene, 96, .56, [0, -.63, -3.31], .89);
    box(scene, dark, [96, .36, 3.16], [0, -1.42, -1.77]);
    repeat(scene, dark, [.19, .13, 2.45], Array.from({ length: 84 }, (_, i) => [i * .41 - 17, -1.19, -1.8]));
    for (const z of castroTrack.rails) {
        box(scene, dark, [96, .13, .094], [0, -1.08, z]);
        box(scene, handrail, [96, .036, .11], [0, castroTrack.railY, z], .013);
    }
    const floor = cladding(['#373638', '#403d3b', '#373638'], 57, 6, seam);
    box(scene, floor, [96, .21, 7], [0, -h / 2 - .14, 2.93]);
    place(scene, new THREE.PlaneGeometry(w * 1.94, .72), contactShadow(), [0, -h / 2 - .034, -.05]).rotation.x = -Math.PI / 2;
    box(scene, dark, [w - .04, .047, .32], [0, -h / 2 - .02, -.2], .013);
}
