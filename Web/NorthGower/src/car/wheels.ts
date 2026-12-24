import { Group, LatheGeometry, Vector2 } from 'three';
import { axles, track } from './dimensions.ts';
import { disc, oval, part, ring, sides, weld, type Finishes } from './parts.ts';

const radius = 0.304;

function wheel(m: Finishes) {
    const g = new Group();
    const tread = [
        [0.157, -0.073], [0.219, -0.089], [0.268, -0.088], [0.292, -0.08], [0.302, -0.067],
        [radius, -0.05], [radius, -0.047], [0.298, -0.046], [0.298, -0.041], [radius, -0.04],
        [radius, -0.018], [0.298, -0.017], [0.298, -0.013], [radius, -0.012],
        [radius, 0.012], [0.298, 0.013], [0.298, 0.017], [radius, 0.018],
        [radius, 0.04], [0.298, 0.041], [0.298, 0.046], [radius, 0.047],
        [0.302, 0.065], [0.298, 0.075], [0.285, 0.085], [0.265, 0.092],
        [0.251, 0.094], [0.213, 0.092], [0.179, 0.084], [0.157, 0.073],
    ];
    part(g, m.tyre, new LatheGeometry(tread.map(([r, h]) => new Vector2(r, h)), 64)).rotation.x = Math.PI / 2;
    for (const r of [0.193, 0.208, 0.251, 0.262]) ring(g, m.tyre, [0, 0, 0.092], r, 0.0018);
    disc(g, m.black, [0, 0, 0], 0.167, 0.128);
    disc(g, m.alloy, [0, 0, 0.058], 0.156, 0.018);
    ring(g, m.chrome, [0, 0, 0.07], 0.164, 0.012);
    ring(g, m.alloy, [0, 0, 0.074], 0.148, 0.006);
    oval(g, m.alloy, [0, 0, 0.065], [0.121, 0.121, 0.025]);
    // The 1971 steel wheel has fifteen oval ports and a polished centre cap.
    for (let i = 0; i < 15; i++) {
        const a = 2 * Math.PI * i / 15;
        oval(g, m.black, [0.125 * Math.cos(a), 0.125 * Math.sin(a), 0.068], [0.013, 0.019, 0.004]).rotation.z = a;
    }
    ring(g, m.chrome, [0, 0, 0.086], 0.086, 0.005);
    for (let i = 0; i < 4; i++) {
        const a = Math.PI / 2 * i;
        const x = 0.066 * Math.sin(a), y = 0.066 * Math.cos(a);
        disc(g, m.black, [x, y, 0.086], 0.013, 0.004);
        disc(g, m.chrome, [x, y, 0.091], 0.009, 0.014);
    }
    oval(g, m.chrome, [0, 0, 0.085], [0.051, 0.051, 0.029]);
    disc(g, m.black, [0, 0, 0.113], 0.023, 0.003);
    ring(g, m.chrome, [0, 0, 0.115], 0.016, 0.002);
    oval(g, m.chrome, [0, 0, 0.116], [0.02, 0.002, 0.002]);
    return weld(g);
}

export function mountWheels(chassis: Group, m: Finishes) {
    const model = wheel(m);
    const wheels = axles.flatMap(axle => sides.map(side => {
        const pivot = model.clone();
        pivot.name = (axle < 0 ? 'Front ' : 'Rear ') + (side < 0 ? 'left' : 'right');
        pivot.position.set(side * track / 2, radius - 0.004, axle);
        chassis.add(pivot);
        return { pivot, side, front: axle < 0 };
    }));
    return (steer: number, travel: number) => {
        for (const { pivot, side, front } of wheels) {
            pivot.rotation.set(0, side * Math.PI / 2 - (front ? steer : 0), -side * travel / radius, 'YXZ');
        }
    };
}
