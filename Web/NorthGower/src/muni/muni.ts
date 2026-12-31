import { Group } from 'three';
import { weld } from '../car/parts.ts';
import type { Articulation } from '../drive/articulation.ts';
import type { Pose } from '../world/roads.ts';
import { saloon } from './body.ts';
import { cab } from './cab.ts';
import { type Carbody, scale } from './dimensions.ts';
import { collector, joint, roof, truck } from './equipment.ts';
import { finishes } from './finish.ts';

export function lightRail(c: Carbody) {
    const chassis = new Group(), body = new Group();
    chassis.name = 'Muni ' + c.name + ' ' + c.number;
    chassis.scale.setScalar(scale);
    body.name = 'Body';
    chassis.add(body);
    const m = finishes(c);
    joint(body, m, c);
    weld(body);

    function half(front: boolean) {
        const coach = new Group(), bogie = new Group();
        saloon(coach, m, c, front ? 1 : -1);
        roof(coach, m, c);
        if (front) collector(coach, m, c);
        cab(coach, m, c, front);
        truck(bogie, m, c, c.truck);
        const rest = front ? 0 : Math.PI;
        function mount(group: Group, name: string) {
            group.name = (front ? 'Front ' : 'Rear ') + name;
            group.rotation.y = rest;
            body.add(weld(group));
            return ({ x, z, heading }: Pose) => {
                group.position.set(x / scale, 0, z / scale);
                group.rotation.y = rest - heading;
            };
        }
        const move = mount(coach, 'cab');
        const steer = mount(bogie, 'truck');
        return (end: Articulation['front']) => {
            move(end.cab);
            steer(end.truck);
        };
    }
    const front = half(true);
    const rear = half(false);
    function update(car: { rig: Articulation; brakes: boolean }, headlights: boolean) {
        front(car.rig.front);
        rear(car.rig.rear);
        m.beam.emissiveIntensity = headlights ? 7.1 : 0.55;
        m.red.emissiveIntensity = car.brakes ? 13.4 : 3.7;
        m.tube.emissiveIntensity = headlights ? 2.38 : 0.47;
        m.liner.emissiveIntensity = headlights ? 2.3 : 0.35;
        return headlights;
    }
    return {
        chassis, suspension: body.quaternion, update, materials: m,
        reflective: [m.skin, m.belt, m.mask, m.steel, m.glass, m.bright],
    };
}
