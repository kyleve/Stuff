import * as THREE from 'three';
import { random } from '../../rendering/geometry.ts';
import { coating } from './mta-surface.ts';
import { box, contactShadow, place, texture } from '../../rendering/scene-parts.ts';

function tilework(floor: boolean) {
    const canvas = document.createElement('canvas');
    canvas.width = canvas.height = 512;
    const ctx = canvas.getContext('2d')!;
    const die = random(419);
    ctx.fillStyle = floor ? '#302c24' : '#746b65';
    ctx.fillRect(0, 0, 512, 512);
    for (let j = 0; j < 8; j++) for (let i = -1; i < 8; i++) {
        const x = i * (floor ? 64 : 128) + (!floor && j % 2 ? 64 : 0);
        const y = j * 64;
        const w = floor ? 62 : 126;
        const shaded = die() * 8;
        ctx.fillStyle = floor ? 'hsl(33 12% ' + (42 + shaded) + '%)' : 'hsl(42 22% ' + (79 + shaded) + '%)';
        ctx.fillRect(x + 1, y + 1, w, 62);
        ctx.fillStyle = floor ? '#ffedd932' : '#fffbe4d4';
        ctx.fillRect(x + 1, y + 1, w, 1.6);
        ctx.fillRect(x + 1, y + 1, 1.3, 62);
        ctx.fillStyle = '#130c083d';
        ctx.fillRect(x + 2, y + 61, w, 2);
    }
    for (let i = 0; i < 18000; i++) {
        ctx.fillStyle = i % 2 ? '#24140721' : '#fffffd26';
        ctx.fillRect(die() * 512, die() * 512, 1.3, 1.3);
    }
    const map = texture(canvas);
    map.wrapS = map.wrapT = THREE.RepeatWrapping;
    map.repeat.set(floor ? 29 : 60, floor ? 6 : 4);
    return new THREE.MeshStandardMaterial({ map, roughness: floor ? .44 : .3 });
}

export function subway(
    scene: THREE.Scene, column: boolean, width: number, height: number, night: boolean, lamp: number, thumbnail: boolean,
) {
    const paint = coating(0x5688b0, 1, 5, .21);
    const pipe = new THREE.MeshStandardMaterial({ color: 0x9c998d, roughness: .41, metalness: .55 });
    const black = new THREE.MeshStandardMaterial({ color: 0x161419, roughness: .55, metalness: .38 });
    const plaster = coating(0xd6c2a9, 92, 1, 0);
    const lampFace = new THREE.MeshBasicMaterial({ color: night ? 0xffedca : 0xfffcf5 });
    const top = height / 2;
    const ceiling = top + (column ? 1.56 : .66);
    const bottom = -top - (column ? 3.8 : 5.9);
    const rise = ceiling - bottom;
    const middle = (bottom + ceiling) / 2;
    scene.background = new THREE.Color(0x141217);
    box(scene, coating(0xbbaa94, 50, 9, 0), [240, .3, 42], [0, ceiling + .15, 1]);
    place(scene, new THREE.PlaneGeometry(240, rise), tilework(false), [0, middle, -16]);
    place(scene, new THREE.PlaneGeometry(240, 28), tilework(true), [0, bottom, -6]).rotation.x = -Math.PI / 2;
    const stripe = new THREE.MeshStandardMaterial({ color: 0x7a2e20, roughness: .27 });
    box(scene, black, [240, .76, .03], [0, -.32, -15.97]);
    box(scene, stripe, [240, .57, .05], [0, -.32, -15.94]);
    box(scene, black, [240, .57, .12], [0, bottom + .28, -15.96]);

    // The I-beams and fluorescent fixtures converge above the stair landing.
    const beam = new THREE.InstancedMesh(new THREE.BoxGeometry(240, .33, .45), plaster, 16);
    const fixtures = new THREE.InstancedMesh(new THREE.BoxGeometry(3.16, .11, .3), black, 75);
    const tubes = new THREE.InstancedMesh(new THREE.BoxGeometry(2.98, .11, .24), lampFace, 75);
    const move = new THREE.Matrix4();
    for (let i = 0; i < beam.count; i++) {
        const z = -.11 - 2.54 * (i - 9);
        beam.setMatrixAt(i, move.makeTranslation(0, ceiling - .16, z));
        if (i === beam.count - 1) break;
        for (let j = 0; j < 5; j++) {
            const x = (j - 2.35) * 5.47;
            fixtures.setMatrixAt(i * 5 + j, move.makeTranslation(x, ceiling - .26, z - .74));
            tubes.setMatrixAt(i * 5 + j, move.makeTranslation(x, ceiling - .366, z - .74));
        }
    }
    scene.add(beam, fixtures, tubes);
    for (const x of [-2.41, 2.96]) {
        for (const dx of [-.09, 0, .09]) {
            place(scene, new THREE.CylinderGeometry(.036, .036, 35, 8), pipe, [x + dx, ceiling - .42, 1]).rotation.x = Math.PI / 2;
        }
    }
    const shadow = contactShadow();
    const base = new THREE.PlaneGeometry(2.29, 2.36);
    for (const x of [-3.15, 3.15]) {
        const light = new THREE.PointLight(x > 0 ? lamp : 0xecf3ff, night ? 8 : 26, 12);
        light.position.set(x, ceiling - .64, x > 0 ? -13.7 : -5.2);
        scene.add(light);
        for (const z of [-3.5, -8.58, -13.66]) {
            const end = x * (column ? .68 : 1.23);
            box(scene, paint, [.4, rise, .43], [end, middle, z]);
            box(scene, paint, [.56, rise, .08], [end, middle, z + .24], .024);
            box(scene, black, [.035, rise, .018], [end, middle, z + .285]);
            box(scene, black, [.61, .46, .68], [end, bottom + .23, z]);
            place(scene, base, shadow, [end, bottom + .011, z]).rotation.x = -Math.PI / 2;
            box(scene, paint, [.73, .28, .78], [end, ceiling - .4, z]);
        }
    }
    if (!thumbnail) {
        const light = new THREE.PointLight(lamp, night ? 2.2 : 7, 10);
        light.position.set(1.36, ceiling - 1.24, 5.4);
        scene.add(light);
        for (const z of [-.44, -4.7, 2.47, 7.55, 12.63]) {
            const cable = new THREE.CylinderGeometry(.038, .038, 160, 10);
            place(scene, cable, pipe, [0, ceiling - .48, z]).rotation.z = Math.PI / 2;
            for (let x = -6; x <= 6; x += 2) box(scene, black, [.075, .2, .12], [x, ceiling - .43, z]);
        }
        const posts = new THREE.InstancedMesh(new THREE.BoxGeometry(.051, 2.56, .055), pipe, 43);
        for (let i = 0; i < posts.count; i++) posts.setMatrixAt(i, move.makeTranslation((i - 21) * .28, bottom + 1.28, -9));
        scene.add(posts);
        for (const x of [-5.86, 0, 5.86]) box(scene, pipe, [.085, 2.72, .09], [x, bottom + 1.36, -9]);
        for (const y of [.3, 2.51, 2.72]) box(scene, pipe, [12, .081, .096], [0, bottom + y, -9]);
    }
    if (column) {
        box(scene, black, [width + .12, rise, .36], [0, middle, -.34]);
        for (const side of [-1, 1]) {
            const x = (width / 2 + .064) * side;
            box(scene, paint, [width / 2 + .05, rise, .08], [side * (width / 4 + .04), middle, -.16], .016);
            box(scene, paint, [.09, rise, .15], [x, middle, -.15], .013);
            const rivets = new THREE.InstancedMesh(new THREE.SphereGeometry(.028, 8, 5), paint, Math.floor(rise / .31));
            for (let i = 0; i < rivets.count; i++) rivets.setMatrixAt(i, move.makeTranslation(x, ceiling - .31 * (i + 1), -.077));
            scene.add(rivets);
        }
    } else {
        for (const x of [-.31 * width, .31 * width]) {
            box(scene, black, [.084, .43, .082], [x, top + .18, -.07], .012);
            box(scene, black, [.38, .12, .26], [x, top + .32, -.06], .012);
            box(scene, black, [.17, .069, .13], [x, top + .03, -.057]);
            const nut = new THREE.CylinderGeometry(.024, .029, .018, 6);
            for (const offset of [-.13, .13]) place(scene, nut, pipe, [x + offset, top + .32, .074]).rotation.x = Math.PI / 2;
        }
    }
}
