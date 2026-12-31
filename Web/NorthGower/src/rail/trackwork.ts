import { Color, RepeatWrapping, Vector3 } from 'three';
import type { Elevation } from '../world/elevation.ts';
import type { Faces } from '../world/geometry.ts';
import { randomAt } from '../world/random.ts';
import { offset, type Pose } from '../world/roads.ts';
import { canvas, canvasMap } from '../world/textures.ts';
import { tiles } from '../world/tiles.ts';
import { at, rails, type Station } from './network.ts';

// A street rail has a dark flangeway to the inside of the running head.
// The scaled fleet differs by 4 cm per wheel. Both treads land on steel.
function groovedSteel() {
    const ctx = canvas(128, 1024);
    const random = randomAt({ x: 28, z: 1 });
    const section = ctx.createLinearGradient(0, 0, 128, 0);
    const bands: [number, string][] = [
        [0, '#56514b'], [9, '#343130'], [11, '#1c1919'], [18, '#584537'],
        [26, '#786656'], [28, '#beb9ae'], [32, '#82817e'], [34, '#372b25'],
        [36, '#111011'], [48, '#171819'], [51, '#52483f'], [53, '#898780'],
        [55, '#ebe9de'], [60, '#b6b9b8'], [72, '#e1e5e4'], [83, '#a6abb1'],
        [90, '#e1e0d9'], [93, '#6d6b65'], [99, '#624b3e'], [106, '#322420'],
        [114, '#1e1a18'], [117, '#4a413b'], [128, '#514d47'],
    ];
    for (const [x, color] of bands) section.addColorStop(x / 128, color);
    ctx.fillStyle = section;
    ctx.fillRect(0, 0, 128, 1024);
    for (let i = 0; i < 2300; i++) {
        const x = Math.floor(random() * 128);
        ctx.fillStyle = random() < 0.45 ? '#f6f0da18' : '#08050328';
        ctx.fillRect(x, Math.floor(random() * 1024), 1, x > 50 && x < 94 ? 80 * random() : 4);
    }
    ctx.fillStyle = '#262224';
    ctx.fillRect(2, 32, 124, 2);
    ctx.fillStyle = '#eae3dbaa';
    ctx.fillRect(54, 34, 36, 1);
    for (let y = 86; y < 1024; y += 256) {
        ctx.fillStyle = '#29211e';
        ctx.fillRect(0, y, 14, 22);
        ctx.fillRect(113, y, 15, 22);
        for (const x of [6, 121]) {
            ctx.fillStyle = '#938579';
            ctx.beginPath();
            ctx.arc(x, y + 10, 5, 0, Math.PI * 2);
            ctx.fill();
            ctx.fillStyle = '#2b2724';
            ctx.fillRect(x - 3, y + 9, 6, 2);
        }
    }
    const texture = canvasMap(ctx);
    texture.wrapS = texture.wrapT = RepeatWrapping;
    return texture;
}

function buffer(faces: Faces, p: Pose, direction: number, elevation: Elevation) {
    const height = elevation(p);
    const v = (x: number, y: number, z: number) => {
        const q = offset(p, p.heading, x, z * direction);
        return new Vector3(q.x, height + y, q.z);
    };
    const rust = new Color(0x473427), red = new Color(0xc53f20), white = new Color(0xe4dfc9);
    for (const side of [-0.56, 0.56]) {
        faces.beam(v(side, 0, 0.26), v(side, 0.83, 0.46), 0.085, 0.085, rust, 5);
        faces.beam(v(side, 0, 1.44), v(side, 0.79, 0.46), 0.075, 0.075, rust, 5);
    }
    for (let i = -4; i <= 4; i++) {
        faces.beam(v(i * 0.21 - 0.105, 0.82, 0.45), v(i * 0.21 + 0.105, 0.82, 0.45),
            0.132, 0.132, i % 2 ? white : red, 4);
    }
}

interface TrackPanel extends Station {
    next: Station;
    first: boolean;
    last: boolean;
}

export function trackwork(elevation: Elevation) {
    const metal = groovedSteel();
    const panels: TrackPanel[] = [];
    for (const { points, start, end } of rails) {
        let a = points[0];
        for (const b of points.slice(1)) {
            // Short sections keep the polished heads seated on crests and
            // bridge decks. Tile by panel so a long street never pops out.
            const count = Math.ceil((b.metres - a.metres) / 1.38);
            const from = a.metres;
            for (let step = 1; step <= count; step++) {
                const metres = from + (b.metres - from) * step / count;
                const next = step === count ? b : { ...at(points, metres), metres };
                panels.push({ ...a, next, first: !start.length && !a.metres, last: !end.length && next === points.at(-1) });
                a = next;
            }
        }
    }
    const white = new Color(0xffffff);
    return tiles(panels, 236, (p, batch) => {
        const faces = batch.surface(metal);
        const v = (pose: Pose, x: number) => {
            const q = offset(pose, pose.heading, x);
            return new Vector3(q.x, elevation(q) + 0.026, q.z);
        };
        const phase = (p.metres % 2.5) / 2.5;
        for (const side of [-1, 1]) {
            faces.quad(v(p, side * 0.404), v(p, side * 0.698), v(p.next, side * 0.698), v(p.next, side * 0.404),
                white, 1, [phase, phase + (p.next.metres - p.metres) / 2.5], 1, side < 0 ? 'reverse' : 'front');
        }
        if (p.first) buffer(batch.surface(), p, -1, elevation);
        if (p.last) buffer(batch.surface(), p.next, 1, elevation);
    }, material => {
        material.polygonOffset = true;
        material.polygonOffsetFactor = -1;
        material.polygonOffsetUnits = -1;
        return mesh => { mesh.castShadow = false; };
    });
}
