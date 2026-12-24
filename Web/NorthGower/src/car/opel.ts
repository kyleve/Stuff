import { Group } from 'three';
import type { Car } from '../drive/car.ts';
import { shell } from './body.ts';
import { cabin } from './cabin.ts';
import { frontDetails } from './front.ts';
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
    rearDetails(body, m);
    const lamps = frontDetails(body, m);
    weld(body);
    twoTone(body, m.paint);
    for (const lamp of lamps) {
        lamp.pivot.name = lamp.side < 0 ? 'Left headlight' : 'Right headlight';
        body.add(lamp.pivot);
    }
    chassis.add(body);
    const wheels = mountWheels(chassis, m);
    let angle = 0;
    function update(car: Car, headlights: boolean, dt: number) {
        const damp = 1 - Math.exp(-7 * dt);
        body.rotation.x += (car.acceleration * 0.0024 - body.rotation.x) * damp;
        body.rotation.z += (car.yawRate * car.speed * 0.0032 - body.rotation.z) * damp;
        wheels(car.steer, car.travel);
        m.red.emissiveIntensity = car.brakes ? 14 : headlights ? 4 : 0.8;
        m.beam.emissiveIntensity = headlights ? 2 : 0;
        angle = Math.max(0, Math.min(1, angle + (headlights ? 1 : -1) * dt * 2.5));
        for (const { pivot, side } of lamps) {
            pivot.visible = angle > 0;
            pivot.rotation.z = side * Math.PI * (1 - angle);
        }
    }
    return { chassis, update };
}
