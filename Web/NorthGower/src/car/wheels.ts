import { Float32BufferAttribute, Group, LatheGeometry, Vector2, type Material } from 'three';
import { axles, front, type Axle } from './dimensions.ts';
import { disc, oval, part, ring, sides, surface, weld, type Finishes, type XYZ } from './parts.ts';

// Radial sections spin around local z. Positive depth faces outwards.
function turn(g: Group, material: Material, section: [number, number][]) {
    const geometry = new LatheGeometry(section.map(([r, z]) => new Vector2(r, z)), 72);
    part(g, material, geometry).rotation.x = Math.PI / 2;
}

function tyre(g: Group, m: Finishes, { radius: r, rim, halfWidth: w }: Axle) {
    // Sweep a tread block around the tyre. Vary its angle across the face
    // so the diagonal slots cross the four longitudinal water channels.
    const half: [number, number][] = [[0, 0]];
    for (const f of [0.17, 0.47]) {
        const gap = Math.min(0.043, 0.005 / w);
        half.push([f - gap, 0], [f - 0.68 * gap, 0.009], [f + 0.68 * gap, 0.009], [f + gap, 0]);
    }
    half.push([0.734, 0.001], [0.847, 0.005], [0.939, 0.018], [0.992, 0.039],
        [1, r - rim - 0.031], [0.91, r - rim], [0.79, r - rim + 0.019]);
    const profile = [...half.slice(1).reverse().map(([u, drop]) => [-u, drop]), ...half];
    const blocks = 32;
    const rows: XYZ[][] = [];
    const shades: number[] = [];
    for (let i = 0; i <= blocks; i++) {
        for (const t of [0, 0.051, 0.078, 0.36, 0.922, 0.949]) {
            if (i === blocks && t > 0) break;
            rows.push(profile.map(([u, drop]) => {
                const across = Math.abs(u);
                const groove = t < 0.07 || t > 0.94;
                const depth = groove && across < 0.95 ? 0.007 : 0;
                const radius = r - drop - depth;
                const shift = (Math.sqrt(across + 0.025) - 0.53 * across ** 2) * w * 7.6;
                const a = (i + t + shift) * 2 * Math.PI / blocks;
                const shade = across > 0.95 ? 0.31 : depth || (across < 0.65 && drop) ? 0.075 : 0.91;
                shades.push(shade, shade, shade);
                return [radius * Math.sin(a), -radius * Math.cos(a), u * w];
            }));
        }
    }
    const tyre = surface(g, m.tread, rows);
    tyre.geometry.setAttribute('color', new Float32BufferAttribute(shades, 3));
    ring(g, m.tyre, [0, 0, w * 0.975], rim + 0.021, 0.00187);
    ring(g, m.tyre, [0, 0, w * 0.994], r - 0.041, 0.00164);
}

function wheel(m: Finishes, axle: Axle) {
    const g = new Group();
    const { rim, halfWidth } = axle;
    tyre(g, m, axle);
    const deep = axle !== front;
    const lip = halfWidth * 0.89;
    const face = lip - (deep ? 0.072 : 0.023);
    const boltCircle = rim * (deep ? 0.775 : 0.744);
    disc(g, m.black, [0, 0, face - 0.054], rim - 0.008, 0.043);
    // Rolled outer lip, recessed barrel and spun aluminium wheel centre.
    turn(g, m.polished, [
        [rim - 0.002, -halfWidth * 0.88], [rim + 0.003, lip - 0.016], [rim + 0.003, lip],
        [rim - 0.002, lip + 0.005], [rim - 0.011, lip + 0.004], [rim - 0.014, lip],
        [rim - 0.021, lip - 0.004], [rim - 0.027, face + 0.017], [boltCircle + 0.017, face + 0.006],
        [boltCircle + 0.011, face], [boltCircle - 0.012, face], [boltCircle - 0.027, face - 0.008],
        [0.104, face - 0.019], [0.089, face - 0.018], [0.076, face - 0.012],
        [0.067, face + 0.001], [0.056, face + 0.005], [0, face + 0.005],
    ]);
    ring(g, m.chrome, [0, 0, lip + 0.004], rim - 0.004, 0.0037);
    ring(g, m.alloy, [0, 0, lip], rim - 0.019, 0.0024);
    ring(g, m.chrome, [0, 0, face], boltCircle - 0.011, 0.0019);
    for (let i = 0; i < 28; i++) {
        const a = Math.PI * i / 14;
        const x = boltCircle * Math.cos(a), y = boltCircle * Math.sin(a);
        disc(g, m.vinyl, [x, y, face], 0.0062, 0.002);
        oval(g, m.chrome, [x, y, face + 0.002], [0.0058, 0.0058, 0.0052]);
    }
    if (deep) {
        for (let i = 0; i < 10; i++) {
            const a = Math.PI * i / 5;
            const x = 0.067 * Math.cos(a), y = 0.067 * Math.sin(a);
            disc(g, m.black, [x, y, face + 0.004], 0.0099, 0.003);
            if (i % 2 === 0) disc(g, m.chrome, [x, y, face + 0.012], 0.0072, 0.019);
        }
    } else {
        for (let i = 0; i < 3; i++) {
            const a = 2 * Math.PI * i / 3;
            oval(g, m.chrome, [0.046 * Math.cos(a), 0.046 * Math.sin(a), face + 0.026],
                [0.041, 0.011, 0.012]).rotation.z = a + 0.28;
        }
    }
    disc(g, m.polished, [0, 0, face + 0.019], 0.038, 0.031);
    ring(g, m.chrome, [0, 0, face + 0.034], 0.035, 0.0038);
    oval(g, m.alloy, [0, 0, face + 0.034], [0.031, 0.031, 0.009]);
    return weld(g);
}

export function mountWheels(chassis: Group, m: Finishes) {
    const wheels = axles.flatMap(axle => {
        const model = wheel(m, axle);
        return sides.map(side => {
            const pivot = model.clone();
            pivot.name = (axle === front ? 'Front ' : 'Rear ') + (side < 0 ? 'left' : 'right');
            pivot.position.set(side * axle.track / 2, axle.radius - 0.004, axle.z);
            // Preserve the direction of the tread on the opposite wheel.
            pivot.scale.x = side;
            chassis.add(pivot);
            return { pivot, side, axle };
        });
    });
    return (steer: number, travel: number) => {
        for (const { pivot, side, axle } of wheels) {
            const yaw = side * Math.PI / 2 - (axle === front ? steer : 0);
            pivot.rotation.set(0, yaw, -side * travel / axle.radius, 'YXZ');
        }
    };
}
