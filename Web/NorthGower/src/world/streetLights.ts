import { Color, type Vector3 } from 'three';
import type { Faces } from './geometry.ts';
import { canvas, canvasMap } from './textures.ts';

const silver = new Color(0xa5aaa8), housing = new Color(0x565e60), diffuser = new Color(0xd9dcd4);
export interface Fixture {
    position: Vector3;
    spill: Vector3;
    porch: boolean;
}

type Frame = (right: number, up: number, forward: number) => Vector3;

// Put the light at the listed height, even where the wooden support
// continues several metres above the bracket to carry overhead wires.
export function bracket(faces: Faces, v: Frame, { arm, height }: { arm: number; height: number }) {
    const curve = (t: number) => v(0.066 + t * arm, height - Math.pow(1 - t, 3.3) * Math.min(0.86, arm * 0.32), 0);
    let a = curve(0);
    for (const t of [0.12, 0.28, 0.52, 1]) {
        const b = curve(t);
        faces.beam(a, b, 0.046 - 0.012 * t, 0.041 - 0.011 * t, silver);
        a = b;
    }
    const at = (x: number, y: number) => v(arm + x, height + y, 0);
    faces.beam(at(-0.08, 0.01), at(0.22, 0.01), 0.076, 0.134, housing, 8);
    faces.beam(at(0.22, 0.01), at(0.47, 0.01), 0.134, 0.057, housing, 8);
    faces.beam(at(0.26, -0.11), at(0.26, -0.048), 0.116, 0.145, diffuser, 10);
    return { position: at(0.26, -0.135), spill: at(0.26, -0.52), porch: false };
}

export function schoolPlaque(crossing: boolean, back = false) {
    const ctx = canvas(256, crossing ? 384 : 256);
    ctx.fillStyle = back ? '#929595' : '#dcf52a';
    ctx.strokeStyle = '#222923';
    ctx.lineWidth = 7;
    ctx.beginPath();
    if (crossing) {
        ctx.rect(7, 7, 242, 370);
    } else {
        ctx.moveTo(128, 6);
        ctx.lineTo(249, 96);
        ctx.lineTo(249, 249);
        ctx.lineTo(7, 249);
        ctx.lineTo(7, 96);
    }
    ctx.closePath();
    ctx.fill();
    if (back) return canvasMap(ctx);
    ctx.stroke();
    ctx.fillStyle = '#171912';
    if (crossing) {
        ctx.beginPath();
        ctx.moveTo(69, 78);
        ctx.lineTo(128, 26);
        ctx.lineTo(187, 78);
        ctx.closePath();
        ctx.fill();
        ctx.fillRect(108, 76, 40, 35);
        ctx.translate(-15, 79);
        ctx.scale(1.13, 1.16);
    }
    ctx.strokeStyle = ctx.fillStyle;
    ctx.lineCap = 'round';
    ctx.lineJoin = 'round';
    for (const [x, y, size] of [[90, 84, 1], [166, 113, 0.8]]) {
        ctx.save();
        ctx.translate(x, y);
        ctx.scale(size, size);
        ctx.beginPath();
        ctx.arc(-3, -6, 14, 0, Math.PI * 2);
        ctx.fill();
        ctx.lineWidth = 16;
        ctx.beginPath();
        ctx.moveTo(-35, 50);
        ctx.lineTo(-7, 22);
        ctx.lineTo(32, 55);
        ctx.moveTo(-33, 134);
        ctx.lineTo(-8, 78);
        ctx.lineTo(33, 134);
        ctx.stroke();
        ctx.lineWidth = 35;
        ctx.beginPath();
        ctx.moveTo(-4, 30);
        ctx.lineTo(-6, 77);
        ctx.stroke();
        ctx.restore();
    }
    return canvasMap(ctx);
}
