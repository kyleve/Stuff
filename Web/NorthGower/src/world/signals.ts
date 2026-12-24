import { Color, Mesh, MeshBasicMaterial } from 'three';
import type { Elevation } from './elevation.ts';
import { buildingFrame, Faces } from './geometry.ts';
import { keepRight, medianPost } from './refuges.ts';
import { bearing, distance, type Point } from './roads.ts';
import { blade } from './streets.ts';
import { canvas, canvasMap } from './textures.ts';
import { Batch } from './tiles.ts';
import { approaches, crossing, masts, signalPhase } from './traffic.ts';

const steel = new Color(0x869091), yellow = new Color(0xffb517);
const caseColour = new Color(0xd6920a), black = new Color(0x18191a);
const colours = { red: '#ff2617', amber: '#ffab09', green: '#00ff9e' };
type Aspect = keyof typeof colours;

function lens(colour: string) {
    const ctx = canvas(96, 96);
    const light = ctx.createRadialGradient(48, 48, 0, 48, 48, 48);
    light.addColorStop(0, '#fff7cd');
    light.addColorStop(0.19, colour);
    light.addColorStop(0.36, colour);
    light.addColorStop(0.39, colour + '83');
    light.addColorStop(1, colour + '00');
    ctx.fillStyle = light;
    ctx.fillRect(0, 0, 96, 96);
    return new MeshBasicMaterial({ map: canvasMap(ctx), transparent: true, depthWrite: false });
}

function medianSigns(batch: Batch, ground: Elevation) {
    const metal = batch.surface();
    const sign = canvas(240, 300);
    sign.fillStyle = '#fafaf7';
    sign.fillRect(0, 0, 240, 300);
    sign.fillStyle = sign.strokeStyle = '#181719';
    sign.beginPath();
    sign.moveTo(16, 38);
    sign.lineTo(89, 38);
    sign.lineTo(79, 131);
    sign.lineTo(31, 131);
    sign.fill();
    sign.beginPath();
    sign.moveTo(72, 272);
    sign.bezierCurveTo(72, 171, 165, 173, 165, 80);
    sign.lineWidth = 30;
    sign.stroke();
    sign.beginPath();
    sign.moveTo(163, 18);
    sign.lineTo(108, 97);
    sign.lineTo(220, 97);
    sign.fill();
    const panel = canvas(90, 300);
    panel.fillStyle = '#ffb600';
    panel.fillRect(0, 0, 90, 300);
    panel.strokeStyle = '#171716';
    panel.lineWidth = 35;
    for (let i = -1; i < 4; i++) {
        panel.beginPath();
        panel.moveTo(0, 93 * i);
        panel.lineTo(90, 93 * i + 90);
        panel.stroke();
    }
    const board = batch.surface(canvasMap(sign)), stripes = batch.surface(canvasMap(panel));
    for (const site of [keepRight, medianPost]) {
        const heading = site === keepRight ? site.heading : bearing(crossing, site);
        const { v, box } = buildingFrame({ ...site, yaw: -heading }, ground(site), metal);
        if (site === keepRight) metal.beam(v(0, -0.11, 0), v(0, 2.56, 0), 0.042, 0.032, steel);
        box(0, 0.86, 0.17, 0.31, 0.98, 0.046, steel);
        box(0, 1.91, 0.17, 0.63, 0.79, 0.046, steel);
        board.quad(v(-0.31, 1.92, 0.202), v(0.31, 1.92, 0.202),
            v(0.31, 2.69, 0.202), v(-0.31, 2.69, 0.202), new Color(0xffffff));
        stripes.quad(v(-0.15, 0.87, 0.202), v(0.15, 0.87, 0.202),
            v(0.15, 1.83, 0.202), v(-0.15, 1.83, 0.202), new Color(0xffffff));
    }
}

// Each pedestrian display follows the parallel set of vehicle signals.
// Paint the two states once and swap them on the same clock as the lamps.
function pedestrianLight(walk: boolean) {
    const ctx = canvas(128, 128);
    ctx.fillStyle = '#141719';
    ctx.fillRect(0, 0, 128, 128);
    ctx.fillStyle = ctx.strokeStyle = walk ? '#fffdeb' : '#ff4a17';
    ctx.lineCap = 'round';
    ctx.lineWidth = 13;
    if (walk) {
        ctx.beginPath();
        ctx.arc(69, 23, 12, 0, Math.PI * 2);
        ctx.fill();
        for (const path of [[44, 108, 59, 71, 65, 44, 85, 54, 91, 68], [36, 65, 65, 44], [59, 71, 82, 108]]) {
            ctx.beginPath();
            for (let i = 0; i < path.length; i += 2) ctx.lineTo(path[i], path[i + 1]);
            ctx.stroke();
        }
    } else {
        ctx.beginPath();
        ctx.arc(68, 78, 30, 0, Math.PI * 2);
        ctx.fill();
        for (const [x, y] of [[44, 35], [60, 22], [76, 27], [92, 39], [21, 62]]) {
            ctx.beginPath();
            ctx.moveTo(x, y);
            ctx.lineTo(Math.max(51, x), 83);
            ctx.stroke();
        }
    }
    return new MeshBasicMaterial({ map: canvasMap(ctx) });
}

const signalFaces = () => ({ red: new Faces(), amber: new Faces(), green: new Faces(), crossing: new Faces() });

type Frame = ReturnType<typeof buildingFrame>;

function supports(metal: Faces, frame: (p: Point) => Frame) {
    for (const p of masts) {
        const { v } = frame(p);
        metal.beam(v(0, -0.36, 0), v(0, 0.22, 0), 0.26, 0.24, steel, 10);
        metal.beam(v(0, 0, 0), v(0, 7.06, 0), 0.133, 0.073, steel, 10);
    }
    // The cables span the road from pole to pole, with a shallow sag.
    for (const [i, p] of masts.entries()) {
        const end = masts[(i + 1) % masts.length];
        const a = frame(p).v(0, 6.96, 0), b = frame(end).v(0, 6.96, 0);
        let last = a;
        for (let i = 1; i <= 10; i++) {
            const t = i / 10, point = a.clone().lerp(b, t);
            point.y -= 2.35 * t * (1 - t);
            metal.beam(last, point, 0.019, 0.019, black, 3);
            last = point;
        }
    }
}

function signalHead({ v, box }: Frame, lamps: ReturnType<typeof signalFaces>, y: number, metal: Faces) {
    const size = 0.91;
    const at = (u: number, h: number, d: number) => v(size * u, y + size * h, 0.22 + size * d);
    box(0, y - 0.795 * size, 0.22, 0.76 * size, 1.59 * size, 0.066, yellow);
    box(0, y - 0.643 * size, 0.186, 0.431 * size, 1.286 * size, 0.27, caseColour);
    for (const [aspect, centre] of [['red', 0.431], ['amber', 0], ['green', -0.431]] as const) {
        const arc = (i: number, z: number) => at(0.194 * Math.cos(i * Math.PI / 8),
            centre + 0.194 * Math.sin(i * Math.PI / 8), z);
        for (let i = 0; i < 16; i++) {
            metal.quad(arc(i, 0.156), arc(i + 1, 0.156), at(0, centre, 0.156), at(0, centre, 0.156), black);
            if (i < 8) metal.quad(arc(i, 0.156), arc(i, 0.42), arc(i + 1, 0.42), arc(i + 1, 0.156), black);
        }
        lamps[aspect].quad(at(-0.47, centre - 0.47, 0.17), at(0.47, centre - 0.47, 0.17),
            at(0.47, centre + 0.47, 0.17), at(-0.47, centre + 0.47, 0.17), new Color(0xffffff));
    }
}

export function signals(ground: Elevation) {
    const batch = new Batch();
    medianSigns(batch, ground);
    const metal = batch.surface();
    const fourthName = blade('Fourth Line Road');
    const rogerName = blade('Roger Stevens Drive');
    const fourth = signalFaces(), roger = signalFaces();
    const frame = (p: Point, outward = 0) =>
        buildingFrame({ ...p, yaw: Math.PI - outward }, ground(p), metal);

    supports(metal, frame);
    for (const approach of approaches) {
        const { heads, outward } = approach;
        const lamps = approach.fourth ? fourth : roger;
        for (const [index, lamp] of heads.entries()) {
            const { mast, height: y } = lamp;
            const arm = frame(lamp, outward);
            const post = frame(mast, outward);
            if (distance(lamp, mast) > 0.1) {
                const anchor = post.v(0, 5.02, 0), tip = arm.v(0, y, 0.11);
                const joint = anchor.clone().lerp(tip, 0.73);
                joint.y += 0.13;
                metal.beam(anchor, joint, 0.092, 0.043, steel, 8);
                metal.beam(joint, tip, 0.043, 0.04, steel);
            }
            if (index === 0) {
                const name = batch.surface(approach.fourth ? rogerName : fourthName);
                post.box(-0.76, 4.11, 0.13, 1.84, 0.308, 0.046, steel);
                name.quad(post.v(-1.66, 4.13, 0.162), post.v(0.14, 4.13, 0.162),
                    post.v(0.14, 4.4, 0.162), post.v(-1.66, 4.4, 0.162), new Color(0xffffff));
            }
            post.box(0, 3.18, 0.19, 0.069, 0.071, 0.24, steel);
            post.box(0, 2.98, 0.35, 0.49, 0.49, 0.2, black);
            post.box(0, 3.44, 0.53, 0.51, 0.04, 0.28, caseColour);
            lamps.crossing.quad(post.v(-0.216, 3, 0.458), post.v(0.216, 3, 0.458),
                post.v(0.216, 3.43, 0.458), post.v(-0.216, 3.43, 0.458), new Color(0xffffff));
            signalHead(arm, lamps, y, metal);
        }
    }
    const group = batch.group();
    const walk = pedestrianLight(true), wait = pedestrianLight(false);
    const fourthWalk = new Mesh(fourth.crossing.geometry(), wait);
    const rogerWalk = new Mesh(roger.crossing.geometry(), wait);
    group.add(fourthWalk, rogerWalk);
    const lenses = (Object.keys(colours) as Aspect[]).map(aspect => {
        const material = lens(colours[aspect]);
        const main = new Mesh(fourth[aspect].geometry(), material);
        const side = new Mesh(roger[aspect].geometry(), material);
        group.add(main, side);
        return { aspect, main, side };
    });
    return {
        group, lenses, fourthWalk, rogerWalk, walk, wait,
        update(p: Point, seconds: number, light: number) {
            group.visible = distance(p, crossing) < 250;
            if (!group.visible) return;
            const phase = signalPhase(seconds);
            walk.color.setScalar(1 + 0.42 * light);
            wait.color.copy(walk.color);
            fourthWalk.material = phase.fourth === 'green' ? walk : wait;
            rogerWalk.material = phase.roger === 'green' ? walk : wait;
            for (const { aspect, main, side } of lenses) {
                main.material.color.setScalar(1 + 5.3 * light);
                main.visible = phase.fourth === aspect;
                side.visible = phase.roger === aspect;
            }
            return phase;
        },
    };
}
