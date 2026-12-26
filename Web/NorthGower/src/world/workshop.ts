import { Color, Vector3 } from 'three';
import type { Elevation } from './elevation.ts';
import { trim, type Exterior } from './exterior.ts';
import { workshopPlan } from './floorPlans.ts';
import { buildingFrame, type Faces } from './geometry.ts';
import { offset } from './roads.ts';
import { shopFront, signboard } from './shopFront.ts';
import { canvas, canvasMap } from './textures.ts';
import type { Batch } from './tiles.ts';
import { aerial, pumpSign, rails } from './workshopSite.ts';

const enamel = new Color(0x1d4137), gold = new Color(0xdcb571);
const green = new Color(0x243b32), pipe = new Color(0x4c514d);

export function serviceSigns() {
    const ctx = canvas(352, 242);
    ctx.fillStyle = '#f5f3e9';
    ctx.fillRect(0, 0, 352, 242);
    ctx.strokeStyle = ctx.fillStyle = '#172b24';
    ctx.lineWidth = 5;
    ctx.strokeRect(7, 7, 338, 228);
    ctx.font = '900 88px Arial, sans-serif';
    ctx.textAlign = 'center';
    ctx.fillText('MYERS', 176, 109, 289);
    ctx.fillText('PUMPS', 176, 200, 289);
    return { hanging: canvasMap(ctx), fascia: signboard('H. O. WRIGHT & SONS LTD.', '#123128', '#edede6', 11) };
}

function fence(solid: Faces, elevation: Elevation) {
    for (const run of rails) {
        const n = Math.ceil(run.width / 3.26);
        const foot = (i: number) => offset(run, -run.yaw, run.width * (i / n - 0.5));
        const point = (i: number, y: number) => {
            const p = foot(i);
            return new Vector3(p.x, elevation(p) + y, p.z);
        };
        for (let i = 0; i <= n; i++) {
            solid.beam(point(i, -0.18), point(i, 1.52), 0.117, 0.096, green, 6);
            solid.beam(point(i, 1.5), point(i, 1.56), 0.099, 0.081, gold);
            if (!i) continue;
            for (const y of [0.41, 0.85, 1.29]) {
                solid.beam(point(i - 1, y), point(i, y), 0.074, 0.074, enamel, 4);
            }
        }
    }
}

// The open three-legged mast is visible between the house and the
// workshop from Lenida Drive. Keep its feet beside the driveway.
function mast(solid: Faces, elevation: Elevation) {
    const { v } = buildingFrame(aerial, elevation(aerial), solid);
    const point = (i: number, y: number) => v(0.31 * Math.sin(i * 2.0944), y, 0.31 * Math.cos(i * 2.0944));
    const cap = aerial.height - 1.39;
    for (let i = 0; i < 3; i++) {
        solid.beam(point(i, -0.12), point(i, cap), 0.046, 0.024, pipe, 4);
        for (let j = 0; j < 18; j++) {
            const y = j * cap / 18;
            const a = point(i, y), b = point(i + 1, y);
            solid.beam(a, b, 0.024, 0.024, pipe, 3);
            solid.beam(j % 2 ? a : b, point(j % 2 ? i + 1 : i, (j + 1) * cap / 18), 0.02, 0.019, pipe, 3);
        }
        solid.beam(point(i, cap), v(0, cap + 0.34, 0), 0.036, 0.019, pipe, 4);
    }
    solid.beam(v(0, cap, 0), v(0, aerial.height, 0), 0.049, 0.034, pipe);
    solid.beam(v(-0.38, aerial.height, 0), v(0.38, aerial.height, 0), 0.042, 0.042, pipe);
}

export function workshop(b: Exterior, batch: Batch, signs: ReturnType<typeof serviceSigns>, elevation: Elevation) {
    const { box, solid, v } = b;
    for (const wing of Object.values(workshopPlan)) {
        b.walls({ ...wing, eave: wing.height, tint: new Color(0xe6e5df), base: { foundation: 0.12 } });
        box(wing.x, wing.height - 0.05, wing.z, wing.width + 0.22, 0.17, wing.depth + 0.21, green);
    }
    const z = 6.63;
    for (const x of [-6.76, -3.12]) {
        box(x, -0.01, z + 0.035, 3.47, 2.94, 0.14, trim);
        box(x, 0, z + 0.125, 3.23, 2.74, 0.061, enamel);
        for (let i = 1; i < 6; i++) box(x, i * 0.45, z + 0.16, 3.22, 0.023, 0.029, green);
        shopFront(b, x, z + 0.09, 2.89, 1.71, 2.19, 5, green);
    }
    shopFront(b, 1.44, z, 4.95, 0.39, 2.41, 4, green);
    b.entrance(4.89, 0.06, z, green);
    shopFront(b, 6.63, z, 1.34, 0.4, 2.36, 1, green);
    for (const side of [-1, 1]) {
        for (const centre of [-1.5, 2.56, 5.06]) {
            b.sash(side < 0 ? -8.72 : 7.85, 1, centre, 1.49, 1.08, side * Math.PI / 2, trim);
        }
    }
    const face = z + 0.19;
    batch.surface(signs.fascia).quad(v(-4, 2.55, face), v(3.81, 2.55, face),
        v(3.81, 3.26, face), v(-4, 3.26, face), trim);

    fence(solid, elevation);
    mast(solid, elevation);
    const post = buildingFrame(pumpSign, elevation(pumpSign), solid);
    post.box(0, -0.26, 0, 0.146, 5.13, 0.146, green);
    post.box(-0.21, 4.64, 0, 3.65, 0.13, 0.157, green);
    for (const s of [-1, 1]) {
        const x = -0.86, w = 0.644 * s, z = s * 0.041;
        post.box(x + 0.47 * s, 4.48, 0, 0.027, 0.177, 0.027, pipe);
        batch.surface(signs.hanging).quad(post.v(x - w, 3.63, z), post.v(x + w, 3.63, z),
            post.v(x + w, 4.51, z), post.v(x - w, 4.51, z), trim);
    }
}
