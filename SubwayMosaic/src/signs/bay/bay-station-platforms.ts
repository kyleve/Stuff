import * as THREE from 'three';
import { box } from '../../rendering/scene-parts.ts';
import { cladding, finish, lamp, repeat, seam, shadow, tube } from './bay-station-materials.ts';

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
        lamp(scene, 0xfff2d9, 6.4, [-2, ceiling - .42, -5.3]);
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
            lamp(scene, side > 0 ? 0xffefdc : 0xe2efff, 8, [side * 3.23, ceiling - .36, -3.3]);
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

export function castro(scene: THREE.Scene) {
    const tile = cladding(['#60332f', '#a56852', '#73382c'], 17, 1, ctx => {
        for (let i = 0; i < 32; i++) {
            ctx.fillStyle = ['#35251840', '#3b1b1333', '#ffc08213'][i % 3];
            ctx.fillRect(i * 16, 0, 16, 512);
            ctx.fillStyle = '#512d29';
            ctx.fillRect(i * 16, 0, 1.1, 512);
        }
    });
    const dark = finish(0x282127);
    const reveal = finish(0xfeac24, .2);
    const bulb = new THREE.MeshBasicMaterial({ color: 0xfffceb });
    box(scene, tile, [96, 7.4, .14], [0, 2.1, -5.8]);
    box(scene, dark, [96, .32, 15], [0, 2.57, .3]);
    box(scene, reveal, [96, .062, .1], [0, 1.54, -5.48]);
    box(scene, dark, [96, .26, 1.19], [0, 1.79, -5.34]);
    const handrail = finish(0xb89d83, .72, .33);
    const concrete = finish(0x827669);
    const angle = Math.atan(2.38 / 5.45);
    box(scene, concrete, [13, .34, .75], [5.63, .684, -5.2]);
    box(scene, concrete, [6.04, .324, .21], [-3.55, -.45, -5]).rotation.z = angle;
    box(scene, reveal, [6.04, .059, .21], [-3.55, .24, -5]).rotation.z = angle;
    repeat(scene, handrail, [.022, .589, .08], Array.from({ length: 40 }, (_, i) => {
        const dx = (i - 19.5) * .139;
        return [-3.55 + dx, dx * Math.tan(angle) - .033, -5];
    }));
    repeat(scene, handrail, [.022, .616, .08], Array.from({ length: 94 }, (_, i) => [-.81 + i * .139, 1.144, -5]));
    box(scene, reveal, [13, .059, .21], [5.63, 1.44, -5]);
    box(scene, tile, [.62, 2.21, .68], [3.44, -.54, -5.38]);
    shadow(scene, 12, .46, [5.31, .29, -5.03]);
    shadow(scene, 96, .92, [0, 1.08, -5.7]);
    repeat(scene, dark, [96, .12, .06], Array.from({ length: 27 }, (_, i) => [0, 2.23, i * .35 - 5]));
    box(scene, finish(0x6f493a), [96, .34, 2.4], [0, -1.77, -4.64]);
    box(scene, dark, [96, .44, .16], [0, -2.04, -3.5]);
    box(scene, reveal, [96, .061, .3], [0, -1.6, -3.55]);
    box(scene, dark, [96, .8, 11], [0, -2.83, -.54]);
    const silver = finish(0x9a9a96, .59);
    for (const z of [-2.93, -1.55]) box(scene, silver, [96, .116, .1], [0, -2.32, z], .02);
    repeat(scene, dark, [.26, .13, 2.3], Array.from({ length: 94 }, (_, i) => [i * .62 - 29, -2.41, -2.18]));
    for (const x of [-5.2, -1.87, 1.46, 4.79]) {
        tube(scene, bulb, .057, .156, [x, 1.61, -5.3], 'y');
        lamp(scene, 0xffd3af, 1.63, [x, 1.28, -5.15]);
    }
    box(scene, tile, [96, .36, 7], [0, -1.87, 3]);
    box(scene, reveal, [96, .05, .32], [0, -1.69, -.32]);
}
