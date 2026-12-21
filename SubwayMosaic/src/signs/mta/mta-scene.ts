import * as THREE from 'three';
import { random } from '../../rendering/geometry.ts';
import { outdoor } from './mta-street.ts';
import { subway } from './mta-subway.ts';
import { box, place, texture, type ScenePlate } from '../../rendering/scene-parts.ts';
import type { TransitSign } from '../signs.ts';

function enamel(plate: ScenePlate, sign: TransitSign, thumbnail: boolean) {
    const { canvas } = plate;
    const { width, height } = canvas;
    const ctx = canvas.getContext('2d')!;
    const indoor = sign.kind === 'wayfinding' || (sign.kind === 'station' && sign.placement !== 'entrance');
    // Limit the fold shadow to the lip. Stretching it over the plate
    // darkens the bottom row of every sign, even in diffuse light.
    const lip = height / plate.height;
    ctx.fillStyle = '#08070a47';
    ctx.fillRect(0, 0, width, lip);
    ctx.fillRect(0, height - lip, width, lip);
    ctx.fillStyle = '#fffdf018';
    ctx.fillRect(0, lip, width, lip * .45);
    if (!thumbnail) {
        const grain = random(2381);
        for (let i = 0; i < Math.min(75000, width * height * .047); i++) {
            ctx.fillStyle = i % 2 ? '#fff7ef18' : '#2315111e';
            ctx.fillRect(grain() * width, grain() * height, .35 + grain(), .35 + grain());
        }
        // Keep chips in the same place at different export resolutions.
        const roll = random(426 + plate.y);
        for (let i = 0; i < plate.width * sign.wear * 3; i++) {
            ctx.fillStyle = i % 3 ? '#ab5a32ac' : '#e8d0a67c';
            ctx.fillRect(roll() * width, (i % 2 ? 1 : 0) * height, roll() ** 3 * width / plate.width * 5,
                (i % 2 ? -1 : 1) * roll() ** 3 * height / plate.height * 2.2);
        }
    }
    const map = texture(canvas);
    // Retroreflective lettering returns the fixture light to the observer,
    // while the darker enamel picks up a softer, broader highlight.
    const night = sign.lighting === 'night';
    const fill = indoor && sign.lighting !== 'studio' ? (night ? .32 : .70) : (night ? .23 : .055);
    return new THREE.MeshPhysicalMaterial({
        map, roughness: .66, specularIntensity: .095, envMapIntensity: .12,
        emissiveMap: map, emissive: sign.lighting === 'sunset' ? 0xffd8b3 : 0xfffefa,
        emissiveIntensity: fill,
    });
}

export function buildMta(scene: THREE.Scene, sign: TransitSign, plates: ScenePlate[], wall: boolean, thumbnail: boolean) {
    const rail = sign.kind === 'lirr' || sign.kind === 'north';
    const entrance = sign.kind === 'station' && sign.placement === 'entrance';
    const night = sign.lighting === 'night';
    const warm = sign.lighting === 'sunset';
    const day = sign.lighting === 'daylight';
    const studio = sign.lighting === 'studio';
    const power = night ? .24 : day ? 1.13 : warm ? .88 : 1;
    const lamp = warm ? 0xffba72 : day ? 0xe0efff : 0xfff2de;
    const underground = !(rail || entrance || studio);
    scene.environmentIntensity = (underground ? .085 : .28) * power;
    const sky = new THREE.HemisphereLight(night ? 0x7d9bce : 0xd5e3ff, studio ? 0xffffff : 0x857766,
        (underground ? .32 : .83) * power);
    scene.add(sky);
    const key = new THREE.DirectionalLight(studio ? 0xffffff : lamp, (underground ? .35 : 1.84) * power);
    key.position.set(warm ? 6 : -4, warm ? 2 : 5, 5);
    scene.add(key);

    const span = Math.max(...plates.map(plate => plate.width)) / 100;
    const height = Math.max(...plates.map(plate => plate.y + plate.height)) / 100;
    const dark = new THREE.MeshStandardMaterial({ color: 0x19191c, metalness: .39, roughness: .51 });
    const steel = new THREE.MeshStandardMaterial({ color: 0xc4c0ae, metalness: .62, roughness: .36 });
    for (const plate of plates) {
        const w = plate.width / 100, h = plate.height / 100;
        const x = (plate.x + (plate.width - plates[0].width) / 2) / 100;
        const y = height / 2 - plate.y / 100 - h / 2;
        const thickness = rail || entrance ? .035 : .108;
        box(scene, rail ? steel : dark, [w + .024, h + .025, thickness], [x, y, -thickness / 2 - .003], .011);
        const paint = enamel(plate, sign, thumbnail);
        place(scene, new THREE.PlaneGeometry(w, h), paint, [x, y, 0]);
        if (sign.kind === 'wayfinding') {
            for (let i = 1; i < sign.rows.length; i++) {
                box(scene, dark, [w, .014, .009], [x, y + h / 2 - i, .002]);
            }
        }
        if (rail || entrance || (sign.kind === 'station' && sign.placement === 'column')) {
            const nut = new THREE.CylinderGeometry(.014, .018, .012, 6);
            const rim = new THREE.CircleGeometry(.023, 14);
            for (const edge of [-1, 1]) for (const end of [-1, 1]) {
                const u = x + (w / 2 - .046) * edge, v = y + (h / 2 - .049) * end;
                place(scene, rim, dark, [u, v - .004, .001]);
                place(scene, nut, steel, [u, v, .007]).rotation.x = Math.PI / 2;
            }
        }
    }
    // The station lamp falls across the upper edge of the enamel.
    if (!studio) {
        const pool = new THREE.PointLight(night ? 0xffddab : lamp, night ? 5 : 1.8, 8);
        pool.position.set(-Math.min(1.3, span * .26), height / 2 + 1, 2.25);
        scene.add(pool);
    }
    if (!wall) return;
    if (rail || entrance) outdoor(scene, sign, plates, span, height, thumbnail);
    else subway(scene, sign.kind === 'station' && sign.placement === 'column', span, height, night, lamp, thumbnail);
}
