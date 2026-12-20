import * as THREE from 'three';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';
import { arrivalLamps } from './arrival-lamps.ts';
import type { BaySign } from './bay-art.ts';
import { random } from './geometry.ts';
import { fontFamily } from './sign-layout.ts';

type Point = [number, number, number];

function place(scene: THREE.Scene, geometry: THREE.BufferGeometry, material: THREE.Material, center: Point) {
    const mesh = new THREE.Mesh(geometry, material);
    mesh.position.set(...center);
    scene.add(mesh);
    return mesh;
}

function box(scene: THREE.Scene, material: THREE.Material, size: Point, center: Point, radius = 0) {
    const geometry = radius ? new RoundedBoxGeometry(...size, 1, radius) : new THREE.BoxGeometry(...size);
    return place(scene, geometry, material, center);
}

function coating(sign: BaySign) {
    const canvas = document.createElement('canvas');
    canvas.width = 1500;
    canvas.height = 546;
    const ctx = canvas.getContext('2d')!;
    const roll = random(972);
    const edge = ctx.createLinearGradient(0, 0, 0, canvas.height);
    // Bake the short shadows under the lip and along the recessed glass.
    edge.addColorStop(0, '#09080a');
    edge.addColorStop(.065, '#140e14');
    edge.addColorStop(.15, '#3c3939');
    edge.addColorStop(.5, '#25252a');
    edge.addColorStop(.96, '#403f41');
    edge.addColorStop(1, '#171619');
    ctx.fillStyle = edge;
    ctx.fillRect(0, 0, 1500, 546);
    const enamel = ctx.getImageData(0, 0, 1500, 546);
    for (let i = 0; i < enamel.data.length; i += 4) {
        const grain = (roll() - .5) * (7 + 26 * sign.wear);
        for (let c = 0; c < 3; c++) enamel.data[i + c] += grain;
    }
    ctx.putImageData(enamel, 0, 0);
    for (let i = 0; i < sign.wear * 12000; i++) {
        const x = roll() * 1500;
        const y = i % 3 ? roll() * 546 : i % 2 ? roll() * 5 : 546 - roll() * 5;
        ctx.fillStyle = i % 4 ? '#0000004a' : '#fff4d851';
        ctx.fillRect(x, y, roll() ** 4 * 8 + .5, 1 + roll() * 2);
    }
    ctx.fillStyle = '#171614';
    ctx.fillRect(69, 486, 384, 51);
    ctx.font = '700 54px ' + fontFamily;
    ctx.fillStyle = '#fffcf2';
    ctx.fillText('PLATFORM ' + sign.option, 75, 531, 372);
    const map = new THREE.CanvasTexture(canvas);
    map.colorSpace = THREE.SRGBColorSpace;
    return new THREE.MeshStandardMaterial({ map, roughness: .62, metalness: .19 });
}

function flutes() {
    const canvas = document.createElement('canvas');
    canvas.width = canvas.height = 512;
    const ctx = canvas.getContext('2d')!;
    const roll = random(417);
    const colors = ['#2b2423', '#594a3e', '#857260', '#95816e', '#ae9e8c', '#998978', '#514739', '#211d1c'];
    for (let x = 0; x < 512; x += 128) {
        const edge = ctx.createLinearGradient(x, 0, x + 128, 0);
        colors.forEach((c, i) => edge.addColorStop(i / (colors.length - 1), c));
        ctx.fillStyle = edge;
        ctx.fillRect(x, 0, 128, 512);
        ctx.fillStyle = '#ffedd7';
        ctx.fillRect(x + 23, 0, 1.5, 512);
        ctx.fillRect(x + 115, 0, 3.5, 512);
        ctx.fillRect(x, 2, 128, 1);
        ctx.fillStyle = '#201816';
        ctx.fillRect(x, 0, 128, 2);
    }
    for (let i = 0; i < 11000; i++) {
        ctx.fillStyle = i % 2 ? '#150c0b24' : '#fbf3de0d';
        ctx.fillRect(roll() * 512, roll() * 512, 1.1, .6 + roll() ** 3 * 9);
    }
    const map = new THREE.CanvasTexture(canvas);
    map.colorSpace = THREE.SRGBColorSpace;
    map.wrapS = map.wrapT = THREE.RepeatWrapping;
    map.repeat.set(200, 12);
    map.anisotropy = 4;
    return new THREE.MeshStandardMaterial({ map, roughness: .53, metalness: .27 });
}

// Looking up towards the cabinet, the flutes converge behind it. Build
// them as one instanced row so the red spill lights individual ribs.
function canopy(scene: THREE.Scene, steel: THREE.Material, black: THREE.Material) {
    const tilt = -.55;
    box(scene, flutes(), [320, .08, 48], [0, -3.79, -9]).rotation.x = tilt;
    const ribs = new THREE.InstancedMesh(new THREE.BoxGeometry(.046, .13, 48), steel, 320);
    const transform = new THREE.Matrix4().makeRotationX(tilt);
    for (let i = 0; i < ribs.count; i++) ribs.setMatrixAt(i, transform.setPosition((i - 160) * .4, -3.91, -9));
    scene.add(ribs);
    for (const z of [-5.4, -9.6, -13.8, -18]) {
        box(scene, steel, [128, .18, .14], [0, 1.36 - z * Math.tan(tilt), z], .022);
    }
    // A portrait wallpaper can see underneath the far end of the canopy.
    const wall = new THREE.MeshStandardMaterial({ color: 0x312929, roughness: .84 });
    box(scene, wall, [400, 220, .12], [0, -108, -20]);
    box(scene, black, [400, 1.2, .15], [0, -10.45, -19.82]);
    const posts = new THREE.InstancedMesh(new THREE.BoxGeometry(.64, 18, .88), steel, 24);
    for (let i = 0; i < posts.count; i++) posts.setMatrixAt(i, transform.makeTranslation((i - 11.5) * 8, -18, -18.8));
    scene.add(posts);
    const louvers = new THREE.InstancedMesh(new THREE.BoxGeometry(200, .15, .33), black, 42);
    for (let i = 0; i < louvers.count; i++) louvers.setMatrixAt(i, transform.makeTranslation(0, -12 - i * .34, -19.68));
    scene.add(louvers);
    for (const x of [-1.68, 1.68]) {
        box(scene, steel, [.129, .91, .16], [x, 1.28, -.17]);
        for (const y of [.955, 1.45]) {
            box(scene, black, [.34, .07, .29], [x, y, -.17], .012);
            for (const end of [-.11, .11]) box(scene, steel, [.032, .032, .02], [x + end, y, -.02]);
        }
    }
    const diffuser = new THREE.MeshBasicMaterial({ color: 0xfff9eb });
    for (const x of [-3.4, 2.6, 8.6]) {
        box(scene, black, [.35, .18, 5], [x, .50, -1.7], .018).rotation.x = tilt;
        box(scene, diffuser, [.245, .12, 4.84], [x, .39, -1.65], .05).rotation.x = tilt;
        for (const z of [-7.6, -13]) {
            box(scene, diffuser, [.26, .12, 4], [x, 1.45 - z * Math.tan(tilt), z], .04).rotation.x = tilt;
        }
    }
}

export function buildArrival(scene: THREE.Scene, sign: BaySign, wall: boolean) {
    const night = sign.lighting === 'night';
    const daylight = sign.lighting === 'daylight';
    const warm = sign.lighting === 'sunset';
    const studio = sign.lighting === 'studio';
    const strength = night ? .16 : daylight ? 1.3 : studio ? 1.1 : .77;
    scene.environmentIntensity = .32 * strength;
    scene.add(new THREE.HemisphereLight(warm ? 0xffac7f : night ? 0xa2beff : 0xfff5e3, 0x857b78, .86 * strength));
    const key = new THREE.DirectionalLight(warm ? 0xffb166 : daylight ? 0xebf5ff : 0xfff2e1, 1.56 * strength);
    key.position.set(-4, 1, 5);
    scene.add(key);
    const steel = new THREE.MeshStandardMaterial({ color: 0xb7b0a6, metalness: .78, roughness: .37 });
    const black = new THREE.MeshStandardMaterial({ color: 0x191718, roughness: .53, metalness: .35 });
    if (wall) {
        scene.background = new THREE.Color(0x130f10);
        canopy(scene, steel, black);
        for (const x of [-3.4, 2.6]) {
            const lamp = new THREE.PointLight(warm ? 0xffb979 : 0xffefd4, strength * 3.5, 7);
            lamp.position.set(x, .16, .95);
            scene.add(lamp);
        }
    }
    box(scene, coating(sign), [5, 1.82, .42], [0, 0, -.24], .022);
    box(scene, black, [4.56, 1.31, .034], [0, -.055, -.028], .014);
    box(scene, steel, [4.48, .006, .009], [0, -.71, -.006]);
    box(scene, black, [4.51, .025, .046], [0, .59, -.006], .006);
    // The hood shades the latch plates and catches light from the top row.
    box(scene, black, [5, .06, .61], [0, .88, -.155], .009);
    box(scene, steel, [5, .009, .032], [0, .904, .14]);
    box(scene, steel, [4.96, .024, .46], [0, -.897, -.215], .007);
    for (const side of [-1, 1]) {
        box(scene, black, [.041, 1.78, .51], [2.479 * side, -.014, -.20], .012);
        box(scene, black, [.25, .088, .038], [1.47 * side, .675, -.012], .013);
        const pin = new THREE.CylinderGeometry(.027, .027, .017, 6);
        place(scene, pin, steel, [1.47 * side, .675, .013]).rotation.x = Math.PI / 2;
        box(scene, black, [.029, .006, .005], [1.47 * side, .675, .023]).rotation.z = .3 * side;
    }
    place(scene, new THREE.SphereGeometry(.024, 10, 6), black, [0, .675, -.024]);
    arrivalLamps(scene, sign);
    // A fluorescent strip catches the smoked glass at a shallow angle.
    const pane = document.createElement('canvas');
    pane.width = 512;
    pane.height = 128;
    const ctx = pane.getContext('2d')!;
    const strip = ctx.createLinearGradient(0, 0, 510, 38);
    strip.addColorStop(0, '#55111d');
    strip.addColorStop(.8, '#2e151c');
    strip.addColorStop(.955, '#ffe3d9');
    strip.addColorStop(1, '#654c5d');
    ctx.fillStyle = strip;
    ctx.fillRect(0, 0, 512, 128);
    const map = new THREE.CanvasTexture(pane);
    map.colorSpace = THREE.SRGBColorSpace;
    const glass = new THREE.MeshStandardMaterial({
        map, roughness: .23, transparent: true, opacity: studio ? .054 : .15, depthWrite: false,
    });
    place(scene, new THREE.PlaneGeometry(4.51, 1.26), glass, [0, -.055, .018]).renderOrder = 1;
}
