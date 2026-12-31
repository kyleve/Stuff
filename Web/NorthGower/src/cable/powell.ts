import { Group } from 'three';
import { block, disc, ring, sides, weld } from '../car/parts.ts';
import { rigidTrucks, suspendBody } from '../car/trucks.ts';
import type { Car } from '../drive/car.ts';
import { cabin } from './cabin.ts';
import { powell } from './dimensions.ts';
import { dash, platformGate } from './ends.ts';
import { finishes, type Finishes } from './finish.ts';
import { rod } from './joinery.ts';
import { platform } from './platform.ts';
import { roof } from './roof.ts';

function underframe(chassis: Group, body: Group, m: Finishes) {
    const frame = new Group(), wheels = new Group();
    const { floor, gauge, radius, axle } = powell;
    for (let i = -9; i <= 9; i++) {
        block(body, m.boards, [i * 0.101, floor - 0.023, 0], [0.099, 0.046, 8.09]);
    }
    block(body, m.black, [0, floor - 0.067, 0], [1.901, 0.042, 8.086]);
    block(frame, m.iron, [0, 0.103, 0], [1.409, 0.162, 0.345]);
    rod(wheels, m.iron, 0.06, [-0.71, 0, 0], [0.71, 0, 0]);
    for (const s of sides) {
        const x = s * gauge / 2;
        block(body, m.black, [s * 0.312, 0.537, 0], [0.129, 0.188, 8.081]);
        block(body, m.iron, [s * 0.68, 0.459, 0], [0.144, 0.267, 2.623]);
        disc(wheels, m.iron, [x, 0, 0], radius, 0.106).rotation.set(0, 0, Math.PI / 2);
        disc(wheels, m.black, [x + s * 0.051, 0, 0], 0.265, 0.046).rotation.set(0, 0, Math.PI / 2);
        ring(wheels, m.silver, [x + s * 0.055, 0, 0], 0.298, 0.012).rotation.y = Math.PI / 2;
        for (let i = 0; i < 5; i++) {
            block(wheels, m.iron, [x + s * 0.08, 0, 0], [0.024, 0.544, 0.028]).rotation.x = i * Math.PI / 5;
        }
        block(frame, m.iron, [s * 0.696, 0.131, 0], [0.114, 0.092, 1.472]);
        block(frame, m.black, [s * 0.696, -0.104, 0], [0.108, 0.095, 1.385]);
        for (const t of sides) {
            const z = t * axle;
            block(frame, m.iron, [s * 0.698, 0, z], [0.15, 0.236, 0.234]);
            rod(frame, m.black, 0.092, [s * 0.768, 0, z], [s * 0.795, 0, z]);
            rod(frame, m.silver, 0.044, [s * 0.79, 0, z], [s * 0.801, 0, z]);
            for (let i = -2; i <= 2; i++) {
                ring(frame, m.iron, [s * 0.706, i * 0.04, z * 0.379], 0.075, 0.012).rotation.x = Math.PI / 2;
            }
        }
    }
    return rigidTrucks(chassis, powell, weld(frame), weld(wheels));
}

export function powellCar() {
    const chassis = new Group(), body = new Group();
    chassis.name = 'Powell ' + powell.number;
    body.name = 'Body';
    const m = finishes();
    const trucks = underframe(chassis, body, m);
    const { grip, brake } = platform(body, m);
    cabin(body, m);
    dash(body, m);
    platformGate(body, m);
    roof(body, m);
    chassis.add(weld(body));

    function update(car: Car, headlights: boolean, dt: number, preview: boolean) {
        suspendBody(body, car, dt, preview);
        // The gripman pulls the lever aft to take up the cable. A road
        // reverse is available in the game with the grip released.
        grip.rotation.x = car.pullingForward ? 0.43 * car.speed / powell.cableSpeed : 0;
        brake.rotation.x = car.brakes ? 0.38 : 0;
        trucks(car.steer, car.travel);
        m.beam.emissiveIntensity = headlights ? 9.4 : 0;
        m.red.emissiveIntensity = car.brakes ? 18 : 6;
        m.bulb.emissiveIntensity = headlights ? 3 : 0;
        m.lamplit.emissiveIntensity = headlights ? 1 : 0;
        return headlights;
    }
    return { chassis, suspension: body.quaternion, update, materials: m, reflective: [m.silver, m.glass, m.gold, m.oak, m.lamplit] };
}
