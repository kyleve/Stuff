import { Group } from 'three';
import { weld } from '../car/parts.ts';
import { rail } from './dimensions.ts';
import type { Car } from '../drive/car.ts';
import { cabEnd } from './ends.ts';
import { brushedSteel, finishes } from './finish.ts';
import { interior } from './interior.ts';
import { shell } from './shell.ts';
import { undercarriage } from './undercarriage.ts';

// Our road-going 2924 has the full-width operating cab at both ends.
// The two faces differ only in which headlights and markers are active.
export function r68() {
    const chassis = new Group();
    chassis.name = 'R68 2924';
    chassis.scale.setScalar(rail.scale);
    const m = finishes();
    const body = new Group();
    body.name = 'Body';
    shell(body, m);
    cabEnd(body, m, true);
    cabEnd(body, m, false);
    interior(body, m);
    const trucks = undercarriage(chassis, body, m);
    chassis.add(weld(body));
    brushedSteel(body, m);

    function update(car: Car, headlights: boolean, dt: number, preview: boolean) {
        const damp = preview ? 1 : 1 - Math.exp(-4 * dt);
        body.rotation.x += (car.acceleration * 0.0013 - body.rotation.x) * damp;
        body.rotation.z += (car.yawRate * car.speed * 0.0041 - body.rotation.z) * damp;
        trucks(car.steer, car.travel);
        m.beam.emissiveIntensity = headlights ? 9.4 : 0;
        m.red.emissiveIntensity = car.brakes ? 18 : 6;
        return headlights;
    }
    return { chassis, suspension: body.quaternion, update, materials: m, reflective: [m.steel, m.alloy, m.chrome, m.glass, m.sill] };
}
