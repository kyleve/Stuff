import * as THREE from 'three';
import type { BaySign } from './bay-art.ts';
import { windowCab } from '../muni/lrv-window-scene.ts';
import { random } from '../../rendering/geometry.ts';
import { box, type ScenePlate } from '../../rendering/scene-parts.ts';
import { cab } from './vehicle-cab.ts';
import { display } from './vehicle-display.ts';

function station(scene: THREE.Scene, width: number) {
    const end = new THREE.MeshStandardMaterial({ color: 0x463f39, roughness: .78 });
    const beam = new THREE.MeshStandardMaterial({ color: 0x454043, metalness: .33, roughness: .49 });
    const lamp = new THREE.MeshBasicMaterial({ color: 0xfffaeb });
    const span = 15 * width;
    const y = width * .59;
    box(scene, end, [span, .2, width * 5], [0, y, -width * 1.8]);
    box(scene, end, [span, width * 3, .2], [0, -width, -width * 3.8]);
    box(scene, beam, [span, .2, width * 5], [0, -width * 1.85, -width * 1.8]);
    for (let i = 0; i < 17; i++) {
        box(scene, beam, [span, .18, .094], [0, y - .18, (1 - i) * width * .24]);
    }
    for (const side of [-1, 1]) {
        const x = side * width * .67;
        box(scene, beam, [.35, .13, width * 4], [x, y - .31, -width * 1.6]);
        box(scene, lamp, [.23, .15, width * 4], [x, y - .36, -width * 1.6]);
    }
}

function wear(plate: ScenePlate, amount: number) {
    const { canvas } = plate;
    const { width, height } = canvas;
    const ctx = canvas.getContext('2d')!;
    const roll = random(158);
    ctx.save();
    ctx.resetTransform();
    ctx.globalCompositeOperation = 'source-atop';
    for (let i = 0; i < width * height * .009 * amount; i++) {
        ctx.fillStyle = i % 3 ? '#19110d68' : '#fff3dd6e';
        const x = roll() * width;
        const y = i % 5 ? roll() * height : height * (i % 2 ? roll() * .1 : .9 + roll() * .1);
        ctx.fillRect(x, y, 1 + roll() ** 7 * 12, .7 + roll());
    }
    ctx.restore();
}

export function buildVehicle(
    scene: THREE.Scene, sign: BaySign, plate: ScenePlate, wall: boolean, thumbnail: boolean, skin?: HTMLCanvasElement,
) {
    const w = plate.width / 100;
    const h = plate.height / 100;
    const night = sign.lighting === 'night';
    const day = sign.lighting === 'daylight';
    const warm = sign.lighting === 'sunset';
    const studio = sign.lighting === 'studio';
    const exposure = night ? .16 : day ? 1.15 : studio ? .97 : .64;
    scene.environmentIntensity = .32 * exposure;
    scene.add(new THREE.HemisphereLight(day ? 0xcde6ff : 0xfff5e8, 0x68747b, .94 * exposure));
    const sun = new THREE.DirectionalLight(warm ? 0xff9951 : night ? 0x86aaff : 0xfff6e5, exposure * 1.35);
    sun.position.set(-4, 3, 3);
    scene.add(sun);
    if (wall) {
        scene.background = new THREE.Color(night ? 0x0d1019 : warm ? 0xe9a479 : day ? 0x9ec5ee : 0x1d1b19);
        if (sign.option !== 'Inside' && !day && !warm && !studio) station(scene, w);
        for (const end of [-1, 1]) {
            const lamp = new THREE.PointLight(end > 0 ? 0xd6eaff : 0xffe9bf, exposure * 3.4, w * 1.5);
            lamp.position.set(end * w * .61, h / 2 + 1.06, 1.94);
            scene.add(lamp);
        }
        if (sign.option === 'Side' || sign.option === 'Inside') windowCab(scene, sign, w, h, plate.emission ?? plate.canvas);
        else cab(scene, sign, w, h, skin);
    }
    if (!thumbnail) wear(plate, sign.wear);
    display(scene, sign, plate, thumbnail, wall);
}
