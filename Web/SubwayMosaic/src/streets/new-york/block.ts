import type { View } from '../../mosaic/layout.ts';
import { random } from '../../rendering/geometry.ts';
import type { Lighting } from '../../rendering/lighting.ts';

// A defocused street behind the pole, drawn once for the whole photograph.
// The middle of the block stays behind the plate as a wallpaper grows taller.
export function village(ctx: CanvasRenderingContext2D, lighting: Lighting, view: View) {
    const roll = random(8814), windows = random(714);
    const night = lighting === 'night', warm = lighting === 'sunset';
    function rect(x: number, y: number, w: number, h: number, ink: string) {
        ctx.fillStyle = ink;
        ctx.fillRect(x, y, w, h);
    }
    function line(x: number, y: number, endX: number, endY: number, w: number, ink: string) {
        ctx.lineWidth = w;
        ctx.strokeStyle = ink;
        ctx.beginPath();
        ctx.moveTo(x, y);
        ctx.lineTo(endX, endY);
        ctx.stroke();
    }
    function building(x: number, y: number, width: number, pitch: number, color: string, floors: number) {
        ctx.save();
        ctx.translate(x, y);
        ctx.transform(1, pitch, 0, 1, 0, 0);
        rect(0, 0, width, 2500, color);
        rect(-4, -14, width + 8, 14, '#49352a');
        rect(-9, -18, width + 18, 6, '#d3af8f');
        for (let i = 0; i < width; i += 24) rect(i, -10, 10, 14, '#201c1e');
        for (let f = 0; f < floors; f++) {
            const top = f * 150;
            for (let row = 1; row < 22; row++) {
                rect(1, top + row * 6.9, width - 2, 1.9, roll() > .5 ? '#491b0f42' : '#ffb69052');
            }
            const pane = width / 6;
            for (let i = 0; i < 3; i++) {
                const left = width / 12 + i * width / 3, b = top + 23;
                const lit = night && windows() > .47;
                rect(left - 9, b - 7, pane + 20, 121, '#543a31');
                rect(left - 5, b - 4, pane + 10, 116, '#d9bc9d');
                rect(left, b, pane, 104, lit ? '#ffbf61' : '#242630');
                rect(left + 4, b + 3, pane - 8, 44, lit ? '#fff4ba' : '#8b9fae');
                rect(left, b + 51, pane, roll() * 48, lit ? '#b56c30' : '#706f72');
                rect(left + pane / 2, b, 5, 104, '#766965');
                rect(left, b + 47, pane, 6, '#cdb9a3');
                rect(left - 10, b + 104, pane + 22, 10, '#c7ab90');
                rect(left - 11, b - 10, pane + 22, 10, '#b18a69');
            }
            // Railings, landings, stringers and treads of the fire escape.
            const iron = '#22212a', start = width * .4;
            for (let j = 0; j < 14; j++) rect(start + j * width * .04, top + 80, 4, 50, iron);
            rect(start - 8, top + 127, width * .58, 12, iron);
            rect(start - 7, top + 79, width * .58, 6, iron);
            const run = width * .34;
            for (const offset of [0, 38]) line(start + offset, top + 127, start + offset + run, top + 277, 7, iron);
            for (let i = 0; i < 10; i++) rect(start + run * i / 10, top + 127 + i * 15, 43, 4, iron);
        }
        // Portrait wallpapers look below the last fire escape. The shop
        // windows catch the sky even when the street itself is in shade.
        const shop = floors * 150;
        rect(0, shop, width, 198, '#3b3430');
        for (let x = 14; x < width - 40; x += 58) {
            rect(x, shop + 51, 51, 122, night ? '#df9d60' : '#526273');
            rect(x, shop + 86, 51, 4, '#2e2826');
            rect(x, shop + 117, 51, 56, night ? '#975938' : '#272627');
        }
        rect(-3, shop, width + 6, 11, '#1e2022');
        rect(0, shop + 15, width, 31, x > 500 ? '#244142' : '#773f32');
        rect(0, shop + 198, width, 83, '#98938b');
        rect(0, shop + 281, width, 1250, '#5b5654');
        ctx.restore();
    }
    function leaves(x: number, y: number, radius: number, n: number) {
        for (let j = 0; j < n; j++) {
            const dx = x + (roll() - .5) * radius, dy = y + (roll() - .5) * radius * .78;
            for (let k = 0; k < 16; k++) {
                ctx.fillStyle = ['#2c411ede', '#5e7833d6', '#889849d9', '#c2bf6edc'][Math.floor(roll() * 4)];
                ctx.beginPath();
                ctx.ellipse(dx + roll() * 103, dy + roll() * 91, 5 + roll() * 19, 6 + roll() * 14, 0, 0, 2 * Math.PI);
                ctx.fill();
            }
        }
    }

    ctx.save();
    // Keep the frame inside the painted block in extreme portrait and
    // ultrawide exports. Otherwise the sky shows below a cut-off facade.
    const scale = Math.max(.04, view.width / 1900, view.height / 2080);
    ctx.scale(scale, scale);
    ctx.translate(-550, -225);
    building(125, 328, 312, .18, '#9f806e', 4);
    building(383, 204, 290, -.38, '#b17a57', 6);
    building(-492, -225, 485, .41, '#865845', 7);
    building(-159, -118, 379, .4, '#a67956', 5);
    building(590, 89, 321, -.43, '#ae6541', 5);
    building(837, -8, 421, -.5, '#9a4f31', 6);
    building(1240, -231, 500, -.5, '#904833', 7);
    line(-104, 539, 228, -49, 55, '#463c31');
    line(15, 336, 389, 16, 16, '#514331');
    leaves(87, 8, 436, 77);
    leaves(267, 356, 290, 41);
    leaves(918, 493, 420, 45);
    const haze = ctx.createLinearGradient(80, 0, 999, 277);
    haze.addColorStop(0, night ? '#05132fbd' : warm ? '#6b374057' : '#eff7dd48');
    haze.addColorStop(.57, night ? '#182d4777' : warm ? '#ffd0897b' : '#fcf4e433');
    haze.addColorStop(1, night ? '#111932aa' : warm ? '#fa944343' : '#5a381a18');
    ctx.fillStyle = haze;
    ctx.fillRect(-6000, -2800, 12000, 6000);
    ctx.restore();

    // Small, out-of-focus highlights sit on leaves and glass. A few
    // points of light remain visible through the window grilles at night.
    const seed = random(14);
    for (let i = 0; i < 90; i++) {
        const x = seed() * 43 - 21.5, y = seed() * 22 - 11;
        if (x > -7 && x < -2 && y < 0) continue;
        ctx.beginPath();
        ctx.arc(x, y, .13 + seed() * .48, 0, Math.PI * 2);
        ctx.fillStyle = night ? '#ffb9543a' : x < -6 ? '#fffcd14c' : '#f7d9c327';
        ctx.fill();
    }
}
