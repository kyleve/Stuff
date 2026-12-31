import type { Group } from 'three';
import { block, disc, label, sides, surface, trim, type XYZ } from '../car/parts.ts';
import { nose } from './dimensions.ts';
import type { Finishes } from './finish.ts';

// Draw the instrument legends once. The left display shows the route,
// the middle unit is dark and the right monitor diagrams all five cars.
export function instruments() {
    const display = label(1400, 460, ctx => {
        ctx.fillStyle = '#1a222c';
        ctx.fillRect(0, 0, 1400, 460);
        for (const x of [46, 540, 1018]) {
            ctx.fillStyle = '#080b10';
            ctx.fillRect(x - 15, 31, 364, 271);
            const gradient = ctx.createLinearGradient(x, 45, x + 334, 290);
            gradient.addColorStop(0, '#111925');
            gradient.addColorStop(0.38, '#243443');
            gradient.addColorStop(1, '#0a101b');
            ctx.fillStyle = gradient;
            ctx.fillRect(x, 46, 334, 241);
        }
        ctx.fillStyle = '#0868af';
        ctx.fillRect(46, 46, 334, 68);
        ctx.fillStyle = '#dfeaf2';
        ctx.font = 'bold 41px Arial, sans-serif';
        ctx.fillText('5', 61, 95);
        ctx.font = 'bold 26px Arial, sans-serif';
        ctx.fillText('Westergasfabriek', 103, 92);
        ctx.font = '22px Arial, sans-serif';
        ctx.fillText('GVB     •     3048', 72, 257);
        ctx.strokeStyle = '#9fcfff';
        ctx.lineWidth = 5;
        ctx.beginPath();
        ctx.moveTo(83, 187);
        ctx.lineTo(336, 187);
        ctx.stroke();
        for (let i = 0; i < 6; i++) {
            ctx.beginPath();
            ctx.arc(83 + i * 50, 187, 8, 0, 2 * Math.PI);
            ctx.fill();
        }
        ctx.fillStyle = '#0b417f';
        ctx.fillRect(1018, 46, 334, 241);
        for (let i = 0; i < 5; i++) {
            const x = 1048 + 56 * i;
            ctx.fillStyle = '#8fadc5';
            ctx.fillRect(x, 137, 50, 63);
            ctx.fillStyle = '#13345b';
            ctx.fillRect(x + 3, 140, 44, 57);
            ctx.fillStyle = '#83e4ad';
            ctx.fillRect(x + 14, 138, 14, 9);
            ctx.fillRect(x + 14, 190, 14, 9);
            ctx.fillStyle = '#aacbee';
            ctx.fillRect(x, 236, 49, 22);
        }
        ctx.fillStyle = '#c5def4';
        ctx.fillRect(1034, 65, 192, 14);
        ctx.fillRect(1251, 65, 83, 14);
        ctx.fillStyle = '#101722';
        ctx.fillRect(412, 29, 97, 115);
        ctx.fillStyle = '#ddf5ff';
        for (let i = 0; i < 16; i++) {
            const a = i * 0.267 + 2.68;
            ctx.fillRect(458 + 38 * Math.cos(a), 87 + 38 * Math.sin(a), 3, 7);
        }
        ctx.strokeStyle = '#f31928';
        ctx.beginPath();
        ctx.moveTo(459, 88);
        ctx.lineTo(479, 69);
        ctx.stroke();
        ctx.font = 'bold 20px Arial, sans-serif';
        ctx.fillText('GVB', 905, 56);
    });
    display.emissiveMap = display.map;
    display.emissive.setRGB(0.78, 0.78, 0.78);
    return display;
}

export function desk(g: Group, m: Finishes) {
    const y = 1.318, z = -14.185;
    const point = (x: number, h: number, bias = 0): XYZ => [x, h, z - 0.339 * (h - y) + bias];
    const pitch = -Math.atan(0.339);
    block(g, m.metal, point(0, y, -0.066), [1.488, 0.543, 0.115], 0.047).rotation.x = pitch;
    block(g, m.black, point(0, y, -0.014), [1.445, 0.515, 0.046], 0.021).rotation.x = pitch;
    const edge = (h: number) => [point(-0.687, h, 0.015), point(0.687, h, 0.015)];
    surface(g, m.desk, [edge(y + 0.216), edge(y - 0.216)]);

    // The two groups above the key row and the master controller are
    // visible just below the glass from the centred driving position.
    const caps = [m.seal, m.amber, m.seat, m.green, m.stop];
    const key = (x: number, h: number, color: number) => {
        disc(g, m.metal, point(x, h, 0.019), 0.024, 0.014).rotation.x += pitch;
        disc(g, caps[color], point(x, h, 0.029), 0.017, 0.023).rotation.x += pitch;
    };
    for (let i = 0; i < 11; i++) key((i - 5) * 0.076, 1.171, [0, 4, 0, 0, 1, 2, 3, 1, 4, 2, 0][i]);
    for (const i of [-1, 0, 1]) {
        key(-0.235 + i * 0.051, 1.345, i < 0 ? 1 : 3);
        key(-0.235 + i * 0.051, 1.279, i < 0 ? 1 : i ? 4 : 3);
        key(0.243, 1.345 + i * 0.082, i > 0 ? 0 : i ? 4 : 3);
    }
    for (const s of sides) {
        block(g, m.metal, [s * 0.641, 1.298, -13.84], [0.411, 0.089, 0.498], 0.028).rotation.y = 0.22 * s;
        block(g, m.iron, [s * 0.641, 1.338, -13.84], [0.387, 0.026, 0.477], 0.012).rotation.y = 0.22 * s;
        // Pale inner pillar liners and the two thin blind guides.
        const pillar = (x: number, h: number): XYZ => [s * x, h, -nose(x, h) + 0.092];
        trim(g, m.liner, 0.051, [pillar(1.045, 1.287), pillar(1.045, 2.645)]);
        trim(g, m.seal, 0.004, [pillar(0.956, 1.287), pillar(0.956, 2.653)]);
    }
    block(g, m.black, [-0.614, 1.368, -13.902], [0.093, 0.038, 0.203], 0.014);
    trim(g, m.black, 0.018, [[-0.614, 1.372, -13.92], [-0.614, 1.466, -13.938]]);
    block(g, m.seal, [-0.614, 1.479, -13.938], [0.108, 0.065, 0.083], 0.026);
    for (let i = 0; i < 6; i++) {
        const p: XYZ = [0.498 + 0.071 * (i % 3), 1.358, -14.023 + Math.floor(i / 3) * 0.073];
        disc(g, i === 5 ? m.green : m.amber, p, 0.021, 0.039).rotation.x = 0;
    }
    disc(g, m.stop, [0.726, 1.384, -13.93], 0.048, 0.076).rotation.x = 0;

    // Reflect the same environment as the windscreen in the cab mirror.
    trim(g, m.black, 0.012, [[0.978, 2.237, -14.016], [0.852, 2.237, -14.146]]);
    block(g, m.black, [0.847, 2.126, -14.111], [0.236, 0.338, 0.063], 0.031).rotation.y = -0.615;
    block(g, m.mirror, [0.824, 2.126, -14.079], [0.204, 0.302, 0.019], 0.009).rotation.y = -0.615;
}
