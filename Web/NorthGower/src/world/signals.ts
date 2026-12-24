import { Color, Mesh, MeshBasicMaterial } from 'three';
import type { Elevation } from './elevation.ts';
import { buildingFrame, Faces } from './geometry.ts';
import { keepRight } from './refuges.ts';
import { distance, type Point } from './roads.ts';
import { blade } from './streets.ts';
import { canvas, canvasMap } from './textures.ts';
import { Batch } from './tiles.ts';
import { approaches, crossing, signalPhase } from './traffic.ts';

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

function medianSign(batch: Batch, ground: Elevation) {
    const metal = batch.surface();
    const { v, box } = buildingFrame({ ...keepRight, yaw: -keepRight.heading }, ground(keepRight), metal);
    metal.beam(v(0, -0.11, 0), v(0, 2.56, 0), 0.042, 0.032, steel);
    box(0, 0.86, 0.05, 0.31, 0.98, 0.046, steel);
    box(0, 1.91, 0.05, 0.63, 0.79, 0.046, steel);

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
    batch.surface(canvasMap(sign)).quad(v(-0.31, 1.92, 0.083), v(0.31, 1.92, 0.083),
        v(0.31, 2.69, 0.083), v(-0.31, 2.69, 0.083), new Color(0xffffff));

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
    batch.surface(canvasMap(panel)).quad(v(-0.15, 0.87, 0.083), v(0.15, 0.87, 0.083),
        v(0.15, 1.83, 0.083), v(-0.15, 1.83, 0.083), new Color(0xffffff));
}

export function signals(ground: Elevation) {
    const batch = new Batch();
    medianSign(batch, ground);
    const metal = batch.surface();
    const fourthName = blade('Fourth Line Road');
    const rogerName = blade('Roger Stevens Drive');
    const faces = () => ({ red: new Faces(), amber: new Faces(), green: new Faces() });
    const fourth = faces(), roger = faces();

    for (const approach of approaches) {
        const { pole, secondary, outward } = approach;
        const lamps = approach.fourth ? fourth : roger;
        // Local +z faces the approaching driver, so +x is their right.
        const frame = (p: Point) => buildingFrame({ ...p, yaw: Math.PI - outward }, ground(p), metal);
        const { v } = frame(pole);
        const across = (crossing.x - pole.x) * Math.cos(outward) + (crossing.z - pole.z) * Math.sin(outward);
        const reach = Math.min(8.9, across - 1.5);
        metal.beam(v(0, -0.36, 0), v(0, 0.22, 0), 0.29, 0.28, steel, 10);
        metal.beam(v(0, 0, 0), v(0, 7.41, 0), 0.153, 0.087, steel, 10);
        metal.beam(v(0, 5.82, 0), v(-reach, 6.25, 0), 0.113, 0.069, steel, 8);
        metal.beam(v(0, 5.18, 0), v(-1.8, 5.82 + 0.78 / reach, 0), 0.065, 0.047, steel);
        const x = -reach / 2;
        const w = Math.min(1.87, -x - 0.64);
        batch.surface(approach.fourth ? rogerName : fourthName).quad(
            v(x - w, 5.64, 0.14), v(x + w, 5.64, 0.14), v(x + w, 6.22, 0.14), v(x - w, 6.22, 0.14),
            new Color(0xffffff));

        metal.quad(v(x + w, 5.64, 0.123), v(x - w, 5.64, 0.123),
            v(x - w, 6.22, 0.123), v(x + w, 6.22, 0.123), steel);

        function head(p: Point, x: number, y: number, size: number) {
            const { v, box } = frame(p);
            const at = (u: number, h: number, d: number) => v(x + size * u, y + size * h, 0.22 + size * d);
            box(x, y - 0.795 * size, 0.22, 0.76 * size, 1.59 * size, 0.066, yellow);
            box(x, y - 0.643 * size, 0.186, 0.431 * size, 1.286 * size, 0.27, caseColour);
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
        head(pole, -reach, 6.25, 1);
        head(secondary, 0, 3.86, 0.83);
    }
    const group = batch.group();
    const lenses = (Object.keys(colours) as Aspect[]).map(aspect => {
        const material = lens(colours[aspect]);
        const main = new Mesh(fourth[aspect].geometry(), material);
        const side = new Mesh(roger[aspect].geometry(), material);
        group.add(main, side);
        return { aspect, main, side };
    });
    return {
        group,
        update(p: Point, seconds: number) {
            group.visible = distance(p, crossing) < 250;
            if (!group.visible) return;
            const phase = signalPhase(seconds);
            for (const { aspect, main, side } of lenses) {
                main.visible = phase.fourth === aspect;
                side.visible = phase.roger === aspect;
            }
            return phase.remaining;
        },
    };
}
