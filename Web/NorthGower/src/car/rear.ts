import { Group, MeshStandardMaterial, PlaneGeometry } from 'three';
import { deck, lampHeight, tail, tailAngle } from './body.ts';
import { exhaust } from './dimensions.ts';
import { block, disc, label, oval, part, ring, sides, trim, turn, type Finishes, type XYZ } from './parts.ts';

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
    block(g, m.black, [0, 0.542, 0.013], [0.331, 0.181, 0.024], 0.012);
    block(g, m.chrome, [0, 0.542, 0.025], [0.319, 0.168, 0.01], 0.005);
    part(g, plate, new PlaneGeometry(0.305, 0.153), [0, 0.542, 0.032]);
    for (const x of [-0.088, 0.088]) {
        for (const y of [0.482, 0.602]) disc(g, m.alloy, [x, y, 0.033], 0.0045, 0.004);
    }
    const badge = label(512, 176, ctx => {
        ctx.fillStyle = '#e6e6e1';
        ctx.textAlign = 'center';
        ctx.font = 'bold 79px Arial';
        ctx.fillText('O P E L', 256, 67);
        ctx.font = 'bold 81px Arial';
        ctx.fillText('GT', 256, 161);
    });
    badge.metalness = 0.65;
    badge.emissive.setHex(0x454340);
    part(g, badge, new PlaneGeometry(0.237, 0.084), [0, 0.703, 0.005]);
}

function reflector(g: Group, m: Finishes, x: number, lens: MeshStandardMaterial) {
    const y = lampHeight;
    disc(g, m.black, [x, y, 0.003], 0.084, 0.01);
    ring(g, m.polished, [x, y, 0.009], 0.079, 0.0046);
    ring(g, m.chrome, [x, y, 0.006], 0.083, 0.0024);
    oval(g, lens, [x, y, 0.008], [0.074, 0.074, 0.019]);
    for (let i = 1; i < 10; i++) {
        const r = i * 0.007;
        ring(g, lens, [x, y, 0.008 + Math.sqrt(1 - (r / 0.074) ** 2) * 0.019], r, 0.0016);
    }
    ring(g, lens, [x, y, 0.028], 0.04, 0.003);
    for (const side of sides) disc(g, m.alloy, [x + 0.064 * side, y, 0.018], 0.0034, 0.004);
}

function bumper(g: Group, m: Finishes, side: number) {
    const edge: XYZ[] = [
        [0.243 * side, 0.9, 1.887], [0.265 * side, 0.899, 1.931],
        [0.379 * side, 0.89, 1.954], [0.537 * side, 0.889, 1.944],
        [0.63 * side, 0.89, 1.913], [0.677 * side, 0.898, 1.847],
    ];
    trim(g, m.chrome, 0.032, edge).scale.y = 0.5;
    oval(g, m.polished, [side * 0.265, 0.451, 1.905], [0.035, 0.026, 0.058]);
    oval(g, m.chrome, [side * 0.265, 0.451, 1.857], [0.035, 0.028, 0.023]);
    const x = 0.315 * side;
    const guard: XYZ[] = [[x, 0.442, 1.947], [x, 0.428, 1.962], [x, 0.34, 1.936],
        [x, 0.309, 1.906], [x, 0.302, 1.821]];
    trim(g, m.chrome, 0.019, guard);
    block(g, m.black, [x, 0.379, 1.968], [0.028, 0.089, 0.012], 0.005).rotation.x = 0.275;
}

function fillerCap(g: Group, m: Finishes) {
    const [, h, z] = deck(0, 1.783, 0.012);
    oval(g, m.black, [0, h - 0.017, z], [0.054, 0.032, 0.055]);
    disc(g, m.alloy, [0, h + 0.01, z], 0.046, 0.034).rotation.x = 0;
    disc(g, m.chrome, [0, h + 0.036, z], 0.058, 0.019).rotation.x = 0;
    oval(g, m.polished, [0, h + 0.045, z], [0.056, 0.008, 0.056]);
    for (let i = 0; i < 28; i++) {
        const a = i * Math.PI / 14;
        block(g, m.chrome, [0.058 * Math.sin(a), h + 0.036, z + 0.058 * Math.cos(a)],
            [0.007, 0.016, 0.004], 0.0019).rotation.y = a;
    }
}

function pipes(g: Group, m: Finishes) {
    const { offset, height, radius } = exhaust;
    for (const side of sides) {
        const x = side * offset;
        trim(g, m.alloy, radius, [[x, 0.209, 1.356], [x, 0.244, 1.536], [x, height, 1.753]]);
        const tip: XYZ = [x, height, 1.861];
        const bore = radius - 0.0016;
        turn(g, m.polished, [[radius, -0.112], [radius, -0.001], [bore, 0]], tip);
        turn(g, m.black, [[bore, 0], [bore, -0.082], [0, -0.082]], tip);
    }
    block(g, m.black, [0, 0.289, 1.511], [0.638, 0.072, 0.131], 0.032);
}

export function rearDetails(g: Group, m: Finishes) {
    fillerCap(g, m);
    pipes(g, m);
    // Mount the four reflectors and the plate in the same raked plane.
    const panel = new Group();
    registration(panel, m);
    for (const side of sides) {
        reflector(panel, m, side * 0.36, m.amber);
        reflector(panel, m, side * 0.546, m.red);
        bumper(g, m, side);
    }
    block(panel, m.chrome, [0, 0.389, 0.009], [0.128, 0.049, 0.028], 0.013);
    block(panel, m.white, [0, 0.389, 0.024], [0.112, 0.039, 0.009], 0.004);
    for (let i = -2; i <= 2; i++) {
        block(panel, m.alloy, [0, 0.389 + 0.006 * i, 0.029], [0.104, 0.001, 0.001]);
    }
    for (const side of sides) disc(panel, m.seam, [side * 0.049, 0.389, 0.03], 0.0036, 0.002);
    oval(panel, m.black, [0, 0.325, 0.004], [0.01, 0.007, 0.004]);
    panel.rotation.x = tailAngle;
    panel.position.set(0, lampHeight * (1 - Math.cos(tailAngle)), tail + 0.018 - lampHeight * Math.sin(tailAngle));
    // Bake the single panel transform before welding the rigid shell.
    panel.updateMatrix();
    for (const part of [...panel.children]) {
        part.applyMatrix4(panel.matrix);
        g.add(part);
    }
}
