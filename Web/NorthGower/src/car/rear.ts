import { Group, MeshStandardMaterial, PlaneGeometry } from 'three';
import { deck, lampHeight, tail, tailAngle } from './body.ts';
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
    block(g, m.black, [0, 0.534, 0.013], [0.331, 0.181, 0.024], 0.012);
    block(g, m.chrome, [0, 0.534, 0.025], [0.319, 0.168, 0.01], 0.005);
    part(g, plate, new PlaneGeometry(0.305, 0.153), [0, 0.534, 0.032]);
    for (const x of [-0.088, 0.088]) {
        for (const y of [0.474, 0.594]) disc(g, m.alloy, [x, y, 0.033], 0.0045, 0.004);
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
    part(g, badge, new PlaneGeometry(0.237, 0.084), [0, 0.69, 0.005]);
}

function reflector(g: Group, m: Finishes, x: number, lens: MeshStandardMaterial) {
    const y = lampHeight;
    disc(g, m.black, [x, y, 0.002], 0.091, 0.01);
    disc(g, m.chrome, [x, y, 0.009], 0.088, 0.007);
    ring(g, m.chrome, [x, y, 0.013], 0.081, 0.0075);
    disc(g, m.black, [x, y, 0.013], 0.077, 0.005);
    oval(g, lens, [x, y, 0.016], [0.073, 0.073, 0.013]);
    for (let i = 1; i < 9; i++) {
        const r = i * 0.008;
        ring(g, lens, [x, y, 0.016 + Math.sqrt(1 - (r / 0.073) ** 2) * 0.013], r, 0.0015);
    }
    for (const side of sides) disc(g, m.alloy, [x + 0.064 * side, y, 0.024], 0.0034, 0.004);
}

export function rearDetails(g: Group, m: Finishes) {
    // Mount the four reflectors and the plate in the same raked plane.
    const panel = new Group();
    registration(panel, m);
    for (const side of sides) {
        reflector(panel, m, side * 0.345, m.red);
        reflector(panel, m, side * 0.546, m.amber);
        const edge: XYZ[] = [
            [0.203 * side, 0.824, 1.88], [0.223 * side, 0.817, 1.929],
            [0.377 * side, 0.814, 1.944], [0.551 * side, 0.819, 1.937],
            [0.664 * side, 0.826, 1.889], [0.704 * side, 0.842, 1.804],
        ];
        trim(g, m.chrome, 0.042, edge).scale.y = 0.5;
        trim(g, m.black, 0.029, [[side * 0.25, 0.406, 1.949], [side * 0.25, 0.354, 1.914],
            [side * 0.25, 0.299, 1.809], [side * 0.25, 0.271, 1.713]]);
        block(g, m.chrome, [side * 0.25, 0.402, 1.969], [0.052, 0.054, 0.038], 0.012);
        const exhaust = side * 0.099;
        disc(g, m.alloy, [exhaust, 0.226, 1.729], 0.029, 0.302);
        disc(g, m.black, [exhaust, 0.226, 1.878], 0.024, 0.006);
        ring(g, m.chrome, [exhaust, 0.226, 1.882], 0.026, 0.0027);
    }
    block(panel, m.chrome, [0, 0.369, 0.014], [0.135, 0.057, 0.039], 0.019);
    block(panel, m.white, [0, 0.369, 0.035], [0.113, 0.044, 0.011], 0.005);
    panel.rotation.x = tailAngle;
    panel.position.set(0, lampHeight * (1 - Math.cos(tailAngle)), tail + 0.018 - lampHeight * Math.sin(tailAngle));
    panel.updateMatrix();
    // Bake the single panel transform before welding the rigid shell.
    for (const part of [...panel.children]) {
        part.applyMatrix4(panel.matrix);
        g.add(part);
    }
    block(g, m.black, [0, 0.269, 1.589], [1.052, 0.097, 0.174], 0.043);
    const cap = deck(0, 1.75, 0.009);
    const h = cap[1];
    oval(g, m.black, cap, [0.076, 0.024, 0.074]);
    oval(g, m.chrome, [0, h + 0.013, cap[2]], [0.076, 0.02, 0.073]);
    oval(g, m.black, [0, h + 0.028, cap[2]], [0.055, 0.006, 0.055]);
    ring(g, m.chrome, [0, h + 0.034, cap[2]], 0.043, 0.005).rotation.x = -Math.PI / 2;
    block(g, m.chrome, [0, h + 0.037, cap[2]], [0.107, 0.009, 0.012], 0.004).rotation.y = 0.19;
}
