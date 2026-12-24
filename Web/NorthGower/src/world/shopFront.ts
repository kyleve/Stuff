import { charcoal, trim, type Exterior } from './exterior.ts';
import { canvas, canvasMap } from './textures.ts';

// Painted local signboards have a narrow light edge and a matching
// painted border. The lettering and tenant colours are illustrative.
export function signboard(label: string, ink: string, paper: string, aspect = 5) {
    const ctx = canvas(Math.round(112 * aspect), 112);
    const width = ctx.canvas.width;
    ctx.fillStyle = paper;
    ctx.fillRect(0, 0, width, 112);
    ctx.strokeStyle = ctx.fillStyle = ink;
    ctx.lineWidth = 3;
    ctx.strokeRect(5, 5, width - 10, 102);
    ctx.font = '700 66px Arial, sans-serif';
    ctx.textAlign = 'center';
    ctx.fillText(label, width / 2, 79, width - 43);
    return canvasMap(ctx);
}

// A dark rebate, individual glass panels and a narrow transom catching
// daylight keep the mullions visible when the shop is in shade.
export function shopFront(b: Exterior, x: number, z: number, width: number, sill: number, top: number,
    panes: number, frame = trim, doors = false) {
    const { v, box, shop } = b;
    const left = x - width / 2, step = width / panes;
    box(x, sill - 0.05, z + 0.03, width + 0.13, top - sill + 0.12, 0.17, charcoal);
    const right = x + width / 2;
    shop.quad(v(left, sill, z + 0.13), v(right, sill, z + 0.13), v(right, top, z + 0.13), v(left, top, z + 0.13), trim);
    const bar = top - 0.46;
    for (const y of [sill, bar, top]) box(x, y - 0.034, z + 0.142, width + 0.085, 0.073, 0.083, frame);
    for (let i = 0; i <= panes; i++) {
        const a = left + i * step, end = a + step;
        box(a, sill, z + 0.14, 0.065, top - sill, 0.076, frame);
        if (i === panes) break;
        if (doors) {
            box(a + step / 2, sill, z + 0.162, step, 0.139, 0.064, frame);
            box(i % 2 ? a + 0.09 : end - 0.09, sill + 0.85, z + 0.212, 0.048, 0.39, 0.064, frame);
        }
    }
}
