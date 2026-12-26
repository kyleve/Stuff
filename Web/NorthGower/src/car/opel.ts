import { Group } from 'three';
import type { Car } from '../drive/car.ts';
import { shell } from './body.ts';
import { cabin } from './cabin.ts';
import { frontDetails } from './front.ts';
import { interior } from './interior.ts';
import { finishes, weld } from './parts.ts';
import { twoTone } from './paint.ts';
import { rearDetails } from './rear.ts';
import { mountWheels } from './wheels.ts';

export function opel() {
    const chassis = new Group();
    const body = new Group();
    chassis.name = '1971 Opel GT';
    body.name = 'Body';
    const m = finishes();
    shell(body, m);
    cabin(body, m);
    const steering = interior(body, m);
    rearDetails(body, m);
    const rollLamps = frontDetails(body, m);
    weld(body);
    const sides = twoTone(body, m.paint);
    // Keep the scene's light count fixed across dusk. Three already
    // detects when a lamp is dark, out of range or aimed away. Skip
    // evaluating the metal and clear coat for those lights.
    for (const material of [...Object.values(m), sides]) {
        material.onBeforeCompile = shader => {
            shader.fragmentShader = shader.fragmentShader.replace('#include <lights_fragment_begin>', `
                #undef RE_Direct
                #define RE_Direct if (directLight.visible) RE_Direct_Physical
                #include <lights_fragment_begin>
            `);
        };
    }
    chassis.add(body);
    const wheels = mountWheels(chassis, m);
    let opening = 0;
    rollLamps(opening);
    function update(car: Car, headlights: boolean, dt: number, preview: boolean) {
        const damp = 1 - Math.exp(-7 * dt);
        body.rotation.x += (car.acceleration * 0.0024 - body.rotation.x) * damp;
        body.rotation.z += (car.yawRate * car.speed * 0.0032 - body.rotation.z) * damp;
        wheels(car.steer, car.travel);
        steering.rotation.z = -car.steer * 12;
        m.gauges.emissiveIntensity = headlights ? 1.6 : 0;
        m.red.emissiveIntensity = car.brakes ? 29 : headlights ? 12 : 0.8;
        if (preview) opening = Number(headlights);
        opening = Math.max(0, Math.min(1, opening + (headlights ? 1 : -1) * dt * 2.5));
        rollLamps(opening);
        return opening === 1;
    }
    return { chassis, update, materials: m, reflective: [m.paint, sides, m.glass, m.chrome, m.alloy, m.polished] };
}
