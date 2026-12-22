import * as THREE from 'three';
import type { BaySign } from './bay-art.ts';
import { cable } from './bay-station-cable.ts';
import { diffuser } from './diffuser.ts';
import { finish, tube } from './bay-station-materials.ts';
import { castro, suspended, wayfinding } from './bay-station-platforms.ts';
import { bartWall, central, market } from './bay-station-walls.ts';
import { random } from '../../rendering/geometry.ts';
import { box, place, texture, type ScenePlate } from '../../rendering/scene-parts.ts';

function lighting(scene: THREE.Scene, sign: BaySign, wall: boolean) {
    const night = sign.lighting === 'night';
    const sun = sign.lighting === 'sunset';
    const day = sign.lighting === 'daylight';
    const studio = sign.lighting === 'studio';
    const power = night ? .24 : sun ? .97 : day ? 1.15 : studio ? 1.14 : .97;
    const sky = night ? 0xa0b7ed : sun ? 0xf4c8a5 : day ? 0xdfeaff : 0xfff8f0;
    const key = new THREE.DirectionalLight(sun ? 0xffb46b : night ? 0xe2e7ff : day || studio ? 0xffffff : 0xfff1db, 1.7 * power);
    key.position.set(-3, 4, 5);
    scene.environmentIntensity = .25 * power;
    scene.add(key, new THREE.HemisphereLight(sky, studio ? 0xeaded2 : 0x836961, 1.13 * power));
    if (wall) {
        const skyColor = sun ? 0xf1b18e : night ? 0x181b2f : 0xaacadc;
        scene.background = new THREE.Color(sign.style === 'muni-cable' ? skyColor : 0x161411);
    }
}

function lacquer(canvas: HTMLCanvasElement, wear: number) {
    const { width, height } = canvas;
    const ctx = canvas.getContext('2d')!;
    ctx.resetTransform();
    const shade = ctx.createLinearGradient(0, 0, .018 * height, height);
    shade.addColorStop(0, '#120904a0');
    shade.addColorStop(.035, '#12090424');
    shade.addColorStop(.093, '#f6eadd09');
    shade.addColorStop(.125, '#fff9ef13');
    shade.addColorStop(.15, '#f1dcb802');
    shade.addColorStop(.7, '#0a070600');
    shade.addColorStop(1, '#17090652');
    ctx.fillStyle = shade;
    ctx.fillRect(0, 0, width, height);
    const rand = random(519);
    for (let i = 0; i < width * height / 34; i++) {
        ctx.fillStyle = i % 2 ? '#fff1da20' : '#160b041d';
        ctx.fillRect(rand() * width, rand() * height, rand() * 1.18 + .3, .4 + rand() * (1 + wear * 5));
    }
}

function roofStraps(scene: THREE.Scene, width: number, gold: boolean) {
    const clamp = finish(gold ? 0xdfb370 : 0xb7b29e, .85, .24);
    const slot = finish(0x3d3124);
    for (const side of [-1, 1]) {
        const x = side * (width / 2 - .24);
        box(scene, clamp, [.38, 1, .092], [x, 0, .003], .024);
        for (const y of [-.26, .28]) {
            tube(scene, slot, .02, .082, [x, y, .05], 'z');
            tube(scene, clamp, .034, .068, [x, y, .065], 'z');
            box(scene, slot, [.108, .013, .003], [x, y, .082]).rotation.z = side * y * 3;
        }
    }
}

function stationFace(map: THREE.Texture, plate: ScenePlate, sign: BaySign) {
    if (sign.style === 'bart-platform' || sign.style === 'bart-transfer') return wayfinding(map, plate, sign);
    if (sign.style === 'muni-central') return diffuser(map, 'uniform');
    if (sign.style === 'bart-classic') {
        // The low sheen keeps the dark enamel dark under the platform tubes.
        return new THREE.MeshPhysicalMaterial({
            map, color: 0xc0c1c3, roughness: .78, metalness: .08, specularIntensity: .36, envMapIntensity: .17,
        });
    }
    if (sign.style === 'muni-castro') {
        const polished = sign.option === 'Polished';
        // Three.js reads metalness from blue. The orange vinyl has almost
        // none, so reflections are strongest on the exposed steel.
        return new THREE.MeshPhysicalMaterial({
            map, metalnessMap: map, metalness: polished ? .47 : .4, roughness: polished ? .31 : .55, specularIntensity: .36,
        });
    }
    return new THREE.MeshStandardMaterial({ map, roughness: .63, metalness: .032 });
}

export function buildBayStation(scene: THREE.Scene, sign: BaySign, plate: ScenePlate, wall: boolean) {
    lighting(scene, sign, wall);
    const { style } = sign;
    const w = plate.width / 100;
    const h = plate.height / 100;
    const column = style === 'muni-castro';
    const hanging = style === 'bart-classic' || style === 'bart-platform' || style === 'bart-transfer';
    const panel = style === 'muni-central';
    const polished = column && sign.option === 'Polished';
    const metal = finish(column ? 0x666364 : 0x1a1817, .59, polished ? .34 : .47);
    const depth = column ? .43 : panel ? .38 : hanging ? .215 : .062;
    box(scene, metal, [w, h, depth], [0, 0, -depth / 2 - .008], column ? .048 : .016);
    if (!panel && !column && style !== 'bart-classic') lacquer(plate.canvas, sign.wear);
    const map = texture(plate.canvas);
    map.anisotropy = 4;
    const face = stationFace(map, plate, sign);
    const skin = new THREE.PlaneGeometry(w, h, column ? 40 : 1);
    if (column) {
        // Roll the edges around a vertical radius without bending the
        // printed letters on the center of the stainless steel sheet.
        const positions = skin.getAttribute('position');
        const radius = .052;
        for (let i = 0; i < positions.count; i++) {
            const intoBend = Math.max(0, Math.abs(positions.getX(i)) - w / 2 + radius);
            positions.setZ(i, Math.sqrt(Math.max(0, radius ** 2 - intoBend ** 2)) - radius);
        }
        skin.computeVertexNormals();
    }
    place(scene, skin, face, [0, 0, 0]);
    if (hanging || panel) {
        const steel = finish(0x5f5952, .67, .32);
        for (const side of [-1, 1]) {
            box(scene, metal, [w, .039, depth], [0, (h / 2 - .012) * side, .016 - depth / 2], .008);
            box(scene, steel, [.026, h, .042], [(w / 2 - .008) * side, 0, .002], .009);
            for (const y of [-.36 * h, .36 * h]) tube(scene, steel, .024, .013, [(w / 2 - .043) * side, y, .004], 'z');
        }
    }
    if (column) {
        if (wall) castro(scene, w, h);
    } else if (style === 'muni-cable') {
        const gold = sign.option === 'Gold';
        roofStraps(scene, w, gold);
        if (wall) cable(scene, gold, sign.lighting === 'night');
    } else if (style === 'bart-stripe' || style === 'bart-eye') {
        bartWall(scene, sign, w, h, wall);
    } else if (wall) {
        if (panel) central(scene, w);
        else if (hanging) suspended(scene, w, h, style === 'bart-classic');
        else market(scene, sign, w, h);
    }
}
