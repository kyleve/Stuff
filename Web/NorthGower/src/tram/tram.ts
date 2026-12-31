import { Group } from 'three';
import { weld } from '../car/parts.ts';
import type { Articulation } from '../drive/articulation.ts';
import type { Pose } from '../world/roads.ts';
import { saloon } from './body.ts';
import { cab } from './cab.ts';
import { tram } from './dimensions.ts';
import { bellows, pantograph } from './equipment.ts';
import { finishes } from './finish.ts';

export function gvb15g() {
    const chassis = new Group();
    chassis.name = 'GVB 15G 3048';
    chassis.scale.setScalar(tram.scale);
    const m = finishes();
    const body = new Group();
    body.name = 'Body';
    chassis.add(body);
    const gap = tram.gap / 2;
    saloon(body, m, gap - tram.inner, tram.inner - gap, 'centre', 1);
    weld(body);

    function half(front: boolean) {
        const curb = front ? 1 : -1;
        function module(name: string, build: (panels: Group) => void) {
            const g = new Group();
            g.name = (front ? 'Front ' : 'Rear ') + name;
            build(g);
            body.add(weld(g));
            const rest = front ? 0 : Math.PI;
            g.rotation.y = rest;
            return ({ x, z, heading }: Pose) => {
                g.position.set(x / tram.scale, 0, z / tram.scale);
                g.rotation.y = rest - heading;
            };
        }
        const inner = module('inner bellows', g => bellows(g, m, tram.inner));
        const link = module('link', g => {
            saloon(g, m, tram.inner + gap, tram.outer - gap, 'suspended', curb);
            if (front) pantograph(g, m);
        });
        const outer = module('outer bellows', g => bellows(g, m, tram.outer));
        const end = module('cab', g => {
            saloon(g, m, tram.outer + gap, tram.cab, 'cab', curb);
            cab(g, m, front);
        });
        return (wing: Articulation['front']) => {
            inner(wing.inner);
            link(wing.link);
            outer(wing.outer);
            end(wing.cab);
        };
    }
    const front = half(true);
    const rear = half(false);
    function update(car: { rig: Articulation; brakes: boolean }, headlights: boolean) {
        front(car.rig.front);
        rear(car.rig.rear);
        m.beam.emissiveIntensity = headlights ? 7.6 : 0.58;
        m.red.emissiveIntensity = car.brakes ? 16 : 4.6;
        m.tube.emissiveIntensity = headlights ? 3.15 : 0.7;
        m.liner.emissiveIntensity = headlights ? 3.3 : 0.7;
        return headlights;
    }
    return {
        chassis, suspension: body.quaternion, update, materials: m,
        reflective: [m.white, m.blue, m.surround, m.glass, m.metal, m.mirror],
    };
}
