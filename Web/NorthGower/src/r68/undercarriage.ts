import { Group } from 'three';
import { rail } from '../car/vehicles.ts';
import { block, disc, ring, sides, trim, weld } from '../car/parts.ts';
import type { Finishes } from './finish.ts';
import { attach, vent } from './panels.ts';

function wheelset(m: Finishes) {
    const wheels = new Group();
    disc(wheels, m.iron, [0, 0, 0], 0.092, 2.06).rotation.set(0, 0, Math.PI / 2);
    for (const s of sides) {
        const x = rail.gauge / 2 * s;
        const plate = new Group();
        disc(plate, m.sill, [0, 0, -0.061], rail.radius, 0.024);
        disc(plate, m.iron, [0, 0, 0], rail.radius - 0.021, 0.12);
        disc(plate, m.oxide, [0, 0, 0.058], rail.radius - 0.052, 0.014);
        ring(plate, m.sill, [0, 0, 0.052], 0.395, 0.022);
        disc(plate, m.iron, [0, 0, 0.082], 0.163, 0.071);
        for (let i = 0; i < 6; i++) {
            const a = Math.PI * i / 3;
            disc(plate, m.black, [0.239 * Math.sin(a), 0.239 * Math.cos(a), 0.067], 0.023, 0.013);
        }
        plate.position.x = x;
        plate.rotation.y = s * Math.PI / 2;
        attach(wheels, plate);
    }
    return weld(wheels);
}

function truckFrame(m: Finishes) {
    const frame = new Group();
    block(frame, m.iron, [0, 0.04, 0], [2.04, 0.296, 0.61]);
    for (const s of sides) {
        const side = new Group();
        block(side, m.iron, [0, 0.118, 0], [2.633, 0.185, 0.177]);
        block(side, m.sill, [0, 0.157, 0.084], [2.444, 0.024, 0.036]);
        block(side, m.black, [0, -0.103, 0], [1.16, 0.212, 0.147]);
        for (const t of sides) {
            const x = t * rail.axle;
            block(side, m.iron, [x, -0.015, 0.051], [0.335, 0.295, 0.185]);
            disc(side, m.sill, [x, 0, 0.144], 0.108, 0.048);
            disc(side, m.iron, [x, 0, 0.18], 0.081, 0.028);
            for (let i = 0; i < 3; i++) {
                const a = i * 2 * Math.PI / 3;
                disc(side, m.alloy, [x + Math.cos(a) * 0.055, Math.sin(a) * 0.055, 0.203], 0.014, 0.019);
            }
            const spring = t * 0.556;
            block(side, m.iron, [spring, 0.196, -0.028], [0.404, 0.068, 0.309]);
            for (let i = 0; i < 5; i++) {
                ring(side, m.sill, [spring, -0.093 + i * 0.06, 0.093], 0.126, 0.024).rotation.x = Math.PI / 2;
            }
            trim(side, m.iron, 0.045, [[x, -0.101, 0.133], [x * 0.776, -0.181, 0.14],
                [x * 0.49, -0.198, 0.14], [0, -0.188, 0.141]]);
            block(side, m.iron, [x + t * 0.204, -0.116, 0.092], [0.057, 0.337, 0.081]);
            block(side, m.sill, [x + t * 0.204, -0.276, 0.109], [0.237, 0.051, 0.139]);
        }
        side.rotation.y = s * Math.PI / 2;
        side.position.x = s * 0.967;
        attach(frame, side);
        block(frame, m.iron, [0, 0.112, s * 0.54], [1.117, 0.403, 0.498]);
    }
    return weld(frame);
}

export function undercarriage(root: Group, body: Group, m: Finishes) {
    for (const s of sides) {
        const boxes = new Group();
        for (const [i, width] of [1.465, 1.652, 1.582, 1.345, 1.596, 1.797, 1.638].entries()) {
            const x = (i - 3) * 1.822;
            const depth = i % 2 ? 0.535 : 0.657;
            block(boxes, i % 2 ? m.iron : m.rubber, [x, 0.928 - depth / 2, 0], [width, depth, 0.704]);
            if ((i + s) % 3 === 0) vent(boxes, m, [x, 0.651, 0.358], width - 0.186, 0.329, 7);
            else {
                block(boxes, m.iron, [x, 0.638, 0.356], [width * 0.926, 0.406, 0.034]);
                for (const t of sides) {
                    block(boxes, m.sill, [x + t * width * 0.377, 0.59, 0.392], [0.059, 0.158, 0.058]);
                }
                block(boxes, m.oxide, [x, 0.682, 0.376], [0.245, 0.126, 0.007]);
            }
        }
        boxes.position.x = s * 0.733;
        boxes.rotation.y = s * Math.PI / 2;
        attach(body, boxes);
        block(body, m.iron, [s * 1.256, 0.913, 0], [0.137, 0.089, 21.66]);
    }
    const wheel = wheelset(m);
    const frame = truckFrame(m);
    const trucks = sides.map(s => {
        const truck = frame.clone();
        truck.name = s < 0 ? 'Front truck' : 'Rear truck';
        truck.position.set(0, rail.radius, s * rail.truck);
        const axles = sides.map(t => {
            const axle = wheel.clone();
            axle.name = truck.name + (t < 0 ? ' leading' : ' trailing');
            axle.position.z = t * rail.axle;
            truck.add(axle);
            return axle;
        });
        root.add(truck);
        return { truck, axles, s };
    });
    return (steer: number, travel: number) => {
        for (const { truck, axles, s } of trucks) {
            truck.rotation.y = s * steer;
            for (const axle of axles) axle.rotation.x = -travel / (rail.radius * rail.scale);
        }
    };
}
