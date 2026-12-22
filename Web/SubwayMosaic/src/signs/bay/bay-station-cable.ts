import * as THREE from 'three';
import { random } from '../../rendering/geometry.ts';
import { box, place } from '../../rendering/scene-parts.ts';
import { cladding, finish, repeat, seam, shadow, tube } from './bay-station-materials.ts';

export function cable(scene: THREE.Scene, gold: boolean, night: boolean) {
    const mahogany = finish(gold ? 0x541722 : 0x0f382a);
    const wood = cladding(['#784222', '#eeb676', '#bc7533', '#6a3418'], 2, 1, ctx => {
        const rand = random(391);
        for (let i = 0; i < 360; i++) {
            ctx.fillStyle = i % 2 ? '#3d181433' : '#fce4b233';
            ctx.fillRect(rand() * 512, rand() * 512, rand() * 220, 1 + rand() * 1.4);
        }
    });
    const trim = finish(0xb67a42, .26, .34);
    const brass = finish(0xdcb274, .72, .27);
    const window = cladding(['#251a17', '#323335', '#696960', '#aaa688'], 1, 1, ctx => {
        ctx.fillStyle = '#b3deed42';
        ctx.beginPath();
        ctx.moveTo(0, 70);
        ctx.lineTo(508, 370);
        ctx.lineTo(508, 470);
        ctx.lineTo(0, 116);
        ctx.fill();
        for (let i = 0; i < 4; i++) ctx.fillRect(285 + i * 52, 85, 44, 71);
    });
    window.metalness = .32;
    window.roughness = .21;
    if (night) {
        window.emissiveMap = window.map;
        window.emissive.set(0xffb882);
    }
    shadow(scene, 36, .34, [0, 1.45, -.014]);
    shadow(scene, 36, .39, [0, -1.23, .24]);
    box(scene, wood, [36, 1.82, .28], [0, .79, -.32]);
    box(scene, mahogany, [37, 8.8, .2], [0, -4.4, -.29]);
    box(scene, finish(0xdacbad), [37, 1.09, .33], [0, -8.28, -.12]);
    const chassis = finish(0x211f1e, .58);
    box(scene, chassis, [37, 1.84, 5], [0, -9.78, -2.91]);
    box(scene, wood, [37, .18, .93], [0, -9.61, .08]);
    for (const x of [-9, -6, 6, 9]) {
        tube(scene, chassis, .48, 1.08, [x, -10.19, -.94], 'z');
        tube(scene, finish(0x514537), .28, .39, [x, -10.19, -.63], 'z');
    }
    const cobbles = cladding(['#74625d', '#b6a19a', '#ae9b87'], 138, 230, seam);
    box(scene, cobbles, [128, .15, 72], [0, -11.37, -5]);
    box(scene, chassis, [128, .09, .12], [0, -11.28, -.82]);
    repeat(scene, brass, [.028, 2.3, .024], Array.from({ length: 9 }, (_, i) => [(i - 4) * 3.9, -6.53, -.172]));
    for (const y of [-5.54, -7.49, -7.57]) tube(scene, brass, 37, .024, [0, y, -.155]);
    box(scene, wood, [37, 4.12, .17], [0, -3.14, -.11]);
    for (const [y, thickness] of [[1.78, .21], [1.62, .09], [-.65, .18], [-.92, .1], [-1.18, .08], [-5.34, .055]]) {
        box(scene, y > 1 || y < -1 ? wood : mahogany, [37, thickness, .92], [0, y, -.06], .034);
        tube(scene, brass, 37, .026, [0, y - thickness / 2, .37]);
    }
    // A shallow arch joins each pair of stiles below the roof board.
    const arch = new THREE.QuadraticBezierCurve3(
        new THREE.Vector3(-1.64, -.21, 0), new THREE.Vector3(0, .24, 0), new THREE.Vector3(1.64, -.21, 0),
    );
    const molding = new THREE.TubeGeometry(arch, 24, .081, 8);
    for (let i = -4; i < 4; i++) {
        const x = (i + .5) * 3.9;
        box(scene, window, [3.53, 1.28, .12], [x, .92, -.175]);
        box(scene, trim, [.109, 1.036, .207], [x, 1.053, -.16]);
        box(scene, window, [3.26, 3.43, .085], [x, -3.24, .02]);
        place(scene, molding, trim, [x, -1.53, .148]);
        for (const side of [-1, 1]) {
            box(scene, trim, [.14, 3.28, .16], [x + side * 1.642, -3.35, .135], .03);
            tube(scene, brass, .11, .046, [x + side * 1.694, -1.4, .03], 'z');
        }
        box(scene, wood, [3.3, .106, .26], [x, -4.39, .18], .025);
        box(scene, mahogany, [.145, 3.94, .34], [x - 1.95, -3.24, .14]);
    }
    const stucco = cladding(['#735549', '#d2b59c', '#b2937b'], 3, 7, ctx => {
        ctx.fillStyle = '#56352c48';
        for (let i = 0; i < 30; i++) {
            ctx.fillRect(0, i * 17, 512, 1);
            for (let j = 0; j < 12; j++) ctx.fillRect(j * 45 + (i % 2) * 22, i * 17, 1, 17);
        }
    });
    const panes = cladding(['#314051', '#8299a8', '#5a5f5a'], 1, 1, ctx => {
        ctx.strokeStyle = '#42352c';
        ctx.lineWidth = 28;
        ctx.strokeRect(0, 0, 512, 512);
        ctx.fillStyle = '#c2b6a7';
        for (const x of [168, 336]) ctx.fillRect(x, 0, 7, 512);
        ctx.fillRect(0, 152, 512, 8);
    });
    for (const x of [-12, 16]) {
        box(scene, trim, [19.62, .45, 1.28], [x, x + 24, -11]);
        box(scene, stucco, [19, 48, .5], [x, x, -11]);
        for (let i = -1; i <= 1; i++) for (let j = 0; j < (x < 0 ? 1 : 5); j++) {
            box(scene, panes, [3.1, 4.8, .18], [x + 5.36 * i, 3.89 + j * 7.5, -10.69]);
            box(scene, trim, [3.64, .19, .48], [x + 5.36 * i, 1.42 + j * 7.5, -10.5]);
        }
    }
}
