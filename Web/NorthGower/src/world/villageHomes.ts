import { Color } from 'three';
import { charcoal, trim, type Exterior } from './exterior.ts';
import { hillHousePlan } from './floorPlans.ts';

const slate = new Color(0x51575c).multiplyScalar(1.68);
const right = Math.PI / 2;

export function hillHouse(b: Exterior) {
    const { front, rear, door } = hillHousePlan;
    const base = { foundation: 0.51 };
    for (const [section, eave] of [[front, 4.41], [rear, 3.08], [door, 3.17]] as const) {
        const block = { ...section, tint: trim, eave, base };
        b.walls(block);
        b.pitched({ ...block, roof: slate, peak: section.height, across: section !== door, joinedRear: section === door });
    }
    b.entrance(door.x, 0.47, 10.36, charcoal);
    b.steps(door.x, 0.43, 10.47, 1.83);
    for (const x of [-4.79, 2.81]) b.sash(x, 1.27, 8.34, 1.56, 1.69);
    for (const side of [-1, 1]) {
        const x = front.x + side * front.width / 2, angle = side * right;
        for (const z of [2.36, 6.1]) b.sash(x, 1.29, z, 1.37, 1.68, angle);
        b.sash(x, 4.51, 4.26, 1.12, 1.41, angle);
        for (const z of [-7.26, -2.76]) b.sash(rear.x + side * rear.width / 2, 1.31, z, 1.7, 1.18, angle);
    }
    for (const x of [-6.4, -1.86, 3.61]) b.sash(x, 1.33, -9.38, 1.84, 1.24, Math.PI);
}
