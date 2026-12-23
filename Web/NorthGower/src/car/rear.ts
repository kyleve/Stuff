import { Group, MeshStandardMaterial, PlaneGeometry } from 'three';
import { deck, flank } from './body.ts';
import { block, disc, label, oval, part, ring, sides, trim, type Finishes, type XYZ } from './parts.ts';

function registration(g: Group, m: Finishes) {
    const plate = label(640, 320, ctx => {
        ctx.fillStyle = '#f2efe1';
        ctx.fillRect(0, 0, 640, 320);
        ctx.strokeStyle = ctx.fillStyle = '#132e65';
        ctx.lineWidth = 6;
        ctx.strokeRect(10, 10, 620, 300);
        ctx.textAlign = 'center';
        ctx.font = 'bold 49px Arial';
        ctx.fillText('ONTARIO', 320, 61);
        ctx.font = 'bold 156px Arial';
        ctx.fillText('GT  1971', 320, 222, 565);
        ctx.font = 'italic bold 35px Arial';
        ctx.fillText('Yours to Discover', 320, 286);
        ctx.beginPath();
        ctx.moveTo(217, 137);
        ctx.lineTo(230, 150);
        ctx.lineTo(247, 128);
        ctx.lineTo(262, 150);
        ctx.lineTo(278, 137);
        ctx.lineTo(271, 169);
        ctx.lineTo(223, 169);
        ctx.fill();
    });
    block(g, m.black, [0, 0.534, 1.925], [0.331, 0.181, 0.024], 0.012);
    block(g, m.chrome, [0, 0.534, 1.937], [0.319, 0.168, 0.01], 0.005);
    part(g, plate, new PlaneGeometry(0.305, 0.153), [0, 0.534, 1.944]);
    for (const x of [-0.088, 0.088]) {
        for (const y of [0.474, 0.594]) disc(g, m.alloy, [x, y, 1.945], 0.0045, 0.004);
    }
    const badge = label(512, 176, ctx => {
        ctx.fillStyle = '#e6e6e1';
        ctx.textAlign = 'center';
        ctx.font = 'bold 90px Arial';
        ctx.fillText('O P E L', 256, 84);
        ctx.font = 'italic bold 74px Arial';
        ctx.fillText('GT', 256, 161);
    });
    badge.metalness = 0.65;
    badge.emissive.setHex(0x454340);
    part(g, badge, new PlaneGeometry(0.237, 0.084), [0, 0.69, 1.915]);
}

function reflector(g: Group, m: Finishes, x: number, lens: MeshStandardMaterial) {
    const y = 0.57;
    disc(g, m.black, [x, y, 1.902], 0.093, 0.048);
    disc(g, m.chrome, [x, y, 1.93], 0.088, 0.017);
    ring(g, m.chrome, [x, y, 1.939], 0.081, 0.0075);
    disc(g, m.black, [x, y, 1.939], 0.077, 0.005);
    oval(g, lens, [x, y, 1.942], [0.073, 0.073, 0.017]);
    for (let i = 1; i < 9; i++) {
        const r = i * 0.008;
        ring(g, lens, [x, y, 1.942 + Math.sqrt(1 - (r / 0.073) ** 2) * 0.017], r, 0.0015);
    }
    for (const side of sides) disc(g, m.alloy, [x + 0.064 * side, y, 1.952], 0.0034, 0.004);
}

export function rearDetails(g: Group, m: Finishes) {
    registration(g, m);
    for (const side of sides) {
        reflector(g, m, side * 0.345, m.red);
        reflector(g, m, side * 0.546, m.amber);
        const edge: XYZ[] = [
            [0.216 * side, 0.43, 1.921], [0.231 * side, 0.41, 1.975],
            [0.375 * side, 0.409, 1.989], [0.548 * side, 0.413, 1.965],
            [0.665 * side, 0.415, 1.914], [0.7 * side, 0.422, 1.828],
        ];
        trim(g, m.chrome, 0.033, edge).scale.y = 0.993;
        trim(g, m.chrome, 0.026, edge.map(([x, y, z]) => [x, y + 0.022, z - 0.022]));
        block(g, m.black, [side * 0.292, 0.385, 1.983], [0.046, 0.088, 0.067], 0.016).rotation.x = -0.28;
        const marker = flank(side, 0.556, 1.73, 0.002);
        block(g, m.chrome, marker, [0.013, 0.092, 0.056], 0.006).rotation.y = side * 0.26;
        block(g, m.red, [marker[0] + side * 0.008, marker[1], marker[2]], [0.012, 0.077, 0.043], 0.005).rotation.y = side * 0.26;
        const exhaust = side * 0.153;
        disc(g, m.alloy, [exhaust, 0.212, 1.751], 0.033, 0.415);
        disc(g, m.black, [exhaust, 0.212, 1.96], 0.029, 0.006);
        ring(g, m.chrome, [exhaust, 0.212, 1.962], 0.031, 0.0025);
    }
    block(g, m.black, [0, 0.274, 1.652], [1.052, 0.097, 0.174], 0.043);
    block(g, m.paint, [0, 0.345, 1.742], [1.195, 0.147, 0.24], 0.07);
    block(g, m.chrome, [0, 0.369, 1.917], [0.154, 0.072, 0.047], 0.023);
    block(g, m.white, [0, 0.369, 1.944], [0.126, 0.049, 0.011], 0.005);
    const cap = deck(0, 1.676, 0.018);
    oval(g, m.black, cap, [0.094, 0.018, 0.094]);
    oval(g, m.chrome, [0, cap[1] + 0.012, cap[2]], [0.091, 0.021, 0.091]);
    oval(g, m.black, [0, cap[1] + 0.028, cap[2]], [0.06, 0.006, 0.06]);
    ring(g, m.chrome, [0, cap[1] + 0.034, cap[2]], 0.044, 0.005).rotation.x = -Math.PI / 2;
    block(g, m.chrome, [0, cap[1] + 0.037, cap[2]], [0.107, 0.009, 0.012], 0.004).rotation.y = 0.19;
}
