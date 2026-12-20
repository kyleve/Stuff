import type { BayPanel, BaySign, View } from './bay-art.ts';
import { brushes, reflectGlass, softLayer } from './cab-glass.ts';
import { random } from './geometry.ts';
import type { Lighting } from './lighting.ts';
import { scatter } from './panel-finish.ts';

function outline(ctx: CanvasRenderingContext2D, shape: Path2D, weight: number, color: CanvasGradient | string) {
    ctx.lineWidth = weight;
    ctx.strokeStyle = color;
    ctx.stroke(shape);
}

// The Boeing has two recessed marker lenses on either side of the blind.
function markers(ctx: CanvasRenderingContext2D, x: number) {
    const { box, disk, halo, vertical, screw, line } = brushes(ctx);
    box(x - 16, 21, 32, 88, vertical(21, 88, '#080908', '#3a3936', '#131719'), 15);
    for (const y of [38, 92]) {
        disk(x, y, 15, vertical(y - 15, 30, '#898478', '#16181b', '#090b0d', '#4f5050'));
        disk(x, y, 14, '#080a0b');
        halo(x, y, 12, y === 38 ? '#693434' : '#415654', '#101a20', '#404747');
        for (let i = -10; i <= 10; i += 2) {
            const h = Math.sqrt(121 - i * i);
            line(x + i, y - h, x + i, y + h, '#d6e1f32e', .75);
        }
        disk(x - 2, y - 4, 3.5, '#c0c9bc77');
        disk(x - 3, y - 5, 1.2, '#ffffffd7');
    }
    for (const dx of [-11, 11]) screw(x + dx, 65, 1.35);
}

function windshield(ctx: CanvasRenderingContext2D, width: number, pcc: boolean, light: Lighting, depth: number) {
    const { box, horizontal, vertical, line } = brushes(ctx);
    const frame = pcc ? '#164832' : '#191b1a';
    const glass = new Path2D();
    if (pcc) {
        glass.roundRect(-41, 162, width / 2 + 26, depth, 36);
        glass.roundRect(width / 2 + 15, 162, width / 2 + 26, depth, 36);
    } else glass.roundRect(-29, 154, width + 58, depth, 18);
    outline(ctx, glass, 25, frame);
    outline(ctx, glass, 17, vertical(143, 30, '#0c0c0c', '#454443', '#111314', '#111416'));
    outline(ctx, glass, 8, '#070909');
    ctx.save();
    ctx.clip(glass);
    box(-48, 148, width + 96, depth, horizontal(0, width, '#162024', '#36443e', '#172322', '#415150', '#151d20'));
    ctx.translate(-48, 152);
    ctx.scale((width + 96) / 720, 1);
    // The passenger compartment stays visible through the top of the windscreen.
    softLayer(ctx, 720, 420, 3, .75, layer => {
        const { box, vertical } = brushes(layer);
        box(0, 0, 720, 390, vertical(0, 340, '#191914', '#c8bf99', '#787464', '#191a19'));
        for (const x of [18, 155, 305, 477, 613]) {
            box(x, 0, 110, 222, '#111613', 8);
            box(x + 7, 6, 96, 205, '#435453', 4);
            box(x - 12, 0, 7, 375, '#ded5af');
        }
        layer.fillStyle = '#fff9ca';
        layer.fill(new Path2D('M61 0L174 0 254 52H207Z M582 0H695L498 52H461Z'));
        box(72, 47, 270, 71, '#161e1b', 7);
        box(449, 60, 230, 50, '#161e1b', 4);
        box(73, 46, 268, 4, '#837b5e');
        box(0, 242, 720, 160, '#121515');
    });
    for (const x of [144, 532]) {
        line(x, 0, x, 48, '#131514', 7);
        line(x - 1.4, 0, x - 1.4, 48, '#898777', 1.6);
    }
    box(0, 184, 720, 236, vertical(184, 236, '#11181d00', '#11181d'));
    box(0, 420, 720, depth, '#11181d');
    ctx.scale(720 / 648, 3.25);
    reflectGlass(ctx, 648, light);
    ctx.restore();
    if (pcc) box(width / 2 - 3, 164, 6, depth, horizontal(width / 2 - 3, 6, '#072516', '#457952', '#0c2519'));
}

function body(ctx: CanvasRenderingContext2D, width: number, view: View, pcc: boolean, light: Lighting) {
    const { box, vertical, horizontal, screw } = brushes(ctx);
    const { x, y, width: span, height } = view;
    const bottom = y + height;
    box(x, y, span, height, pcc
        ? vertical(-135, 295, '#08271f', '#36705c', '#1b573d', '#10462f', '#06281d')
        : vertical(-125, 144, '#746e67', '#c9c0a8', '#eee9db', '#c9c5b7'));
    box(x, y, span, height, horizontal(-85, width + 170,
        '#00040b99', '#a2bace33', '#fff9cb11', '#16151a35', '#00040b95'));
    if (pcc) {
        // Enamel follows the curve of car 1051's roof above the plated surround.
        ctx.save();
        ctx.translate(width / 2, 0);
        ctx.scale(width / 674, 1);
        const seam = new Path2D('M-490 24Q-350 -122 0 -120Q350 -122 490 24');
        outline(ctx, seam, 4, '#00000070');
        outline(ctx, seam, 1.5, '#bac2ad90');
        if (light !== 'studio') {
            ctx.fillStyle = vertical(-85, 80, '#ecf6ec45', '#e7edd500');
            ctx.fill(new Path2D('M-379 7Q-291 -78 -118 -83L-160 -37Q-320 -29 -379 7Z'));
            ctx.fillStyle = '#fffcd847';
            ctx.fill(new Path2D('M-290 -29Q-226 -45 -81 -45L-91 -41Q-235 -39 -290 -29Z'));
        }
        ctx.restore();
        ctx.save();
        ctx.textAlign = 'center';
        ctx.translate(width / 2, -13);
        ctx.scale(1.42, 1);
        ctx.font = 'bold 34px "Times New Roman", serif';
        ctx.fillStyle = '#f6e3b8';
        ctx.fillText('1051', 0, 0);
        ctx.restore();
        box(-8, -6, width + 16, 143, vertical(-6, 143, '#527663', '#0b2418', '#062417', '#01140d'), 44);
        box(-6, -4, width + 12, 138, '#061711', 42);
    } else {
        for (const [inset, paint] of [
            [0, '#96978e'], [1, '#141513'], [4, '#474741'], [6, '#16161a'], [11, '#08090b'], [13, '#313330'],
        ] as const) {
            box(-51 + inset, -27 + inset, width + 102 - 2 * inset, Math.max(400, bottom + 86), paint, 51 - inset);
        }
        box(-37, -13, width + 74, 170, vertical(-13, 171, '#101213', '#292b29', '#151616', '#0a0c0d'), 36);
        for (const x of [-18, width + 18]) markers(ctx, x);
    }
    const gutter = pcc ? 140 : 135;
    if (bottom > gutter) {
        windshield(ctx, width, pcc, light, Math.max(450, bottom));
        box(-35, gutter, width + 70, 11, vertical(gutter, 11, '#060707', '#a7a699', '#2b2d2d', '#050708', '#0004'), 4);
        const bolts = Math.round(width / 102);
        for (let i = 0; i <= bolts; i++) screw(i * width / bolts, gutter + 5, 1.25);
    }
}

// The web curves away over a pair of rollers. The weave and creases stay
// fixed to the lettering even in a crop showing just a sliver of the cab.
function cloth(ctx: CanvasRenderingContext2D, { x, y, width, height }: View, wear: number) {
    const { box, vertical, horizontal } = brushes(ctx);
    const rand = random(117 + Math.round(x));
    ctx.save();
    ctx.translate(x, y);
    ctx.beginPath();
    ctx.rect(0, 0, width, height);
    ctx.clip();
    box(0, 0, width, height, horizontal(0, width, '#08070735', '#fbdfac0f', '#40393306', '#110f1461'));
    box(0, 0, width, 17, vertical(0, 17, '#050506ed', '#090a09a3', '#16181455', '#dfd09f14', '#ffeacd00'));
    box(0, height - 15, width, 15, vertical(height - 15, 15, '#f9daa800', '#eed9ac0c', '#372a214d', '#050406c7'));
    for (const side of [0, width]) {
        box(side, 0, side ? -14 : 14, height, horizontal(side, side ? -14 : 14, '#000000d0', '#00000044', '#00000000'));
    }
    ctx.globalAlpha = .39;
    for (let x = 1; x < width; x += 1.14) {
        box(x, 0, .32, height, rand() < .75 ? '#0000001f' : '#fffdd62b');
    }
    for (let y = .4; y < height; y += .97) {
        box(0, y, width, .3, rand() < .55 ? '#00000021' : '#fffcd620');
    }
    ctx.globalAlpha = .155 + .45 * wear;
    for (let i = 0; i < width / 32; i++) {
        const x = rand() * width;
        const w = 2 + rand() * 12;
        ctx.save();
        ctx.translate(x, 0);
        ctx.transform(1, 0, rand() * .17 - .08, 1, 0, 0);
        box(0, 0, w, height, horizontal(0, w, '#0000', '#05061045', '#fff6cf43', '#fff6cf00'));
        ctx.restore();
    }
    ctx.restore();
}

export function rollsignWindows(panel: BayPanel, pcc: boolean): View[] {
    const { width, height, blindSplit = width / 2 } = panel;
    if (!pcc) return [{ x: 9, y: 9, width: width - 18, height: height - 18 }];
    // The destination or route can widen its own roller independently.
    // Leave five units of the center bar on either side of the split.
    return [
        { x: 16, y: 16, width: blindSplit - 21, height: height - 32 },
        { x: blindSplit + 5, y: 16, width: width - blindSplit - 21, height: height - 32 },
    ];
}

export function paintRollsign(ctx: CanvasRenderingContext2D, sign: BaySign, panel: BayPanel, view: View, wall: boolean) {
    const { width, height } = panel;
    const light = sign.lighting ?? 'station';
    const pcc = sign.style === 'pcc';
    const { box, horizontal, vertical, screw } = brushes(ctx);
    const shell = new Path2D();
    shell.roundRect(0, 0, width, height, pcc ? 40 : 7);
    const openings = new Path2D();
    const windows = rollsignWindows(panel, pcc);
    for (const { x, y, width, height } of windows) openings.roundRect(x, y, width, height, pcc ? 24 : 4);

    // Retain the SVG's fitted text. Only the bodywork and rim outside its
    // viewing apertures are replaced, including the curved corners on a PCC.
    ctx.save();
    const outside = new Path2D(shell);
    outside.rect(view.x, view.y, view.width, view.height);
    ctx.clip(outside, 'evenodd');
    if (wall) body(ctx, width, view, pcc, light);
    else ctx.clearRect(view.x, view.y, view.width, view.height);
    ctx.restore();

    ctx.save();
    ctx.clip(shell);
    ctx.save();
    const surround = new Path2D(shell);
    surround.addPath(openings);
    ctx.clip(surround, 'evenodd');
    box(0, 0, width, height, vertical(0, height, '#272724', '#161613', '#191819', '#0a0a09'));
    const trim = new Path2D();
    const gap = pcc ? 7 : 4;
    trim.roundRect(gap, gap, width - gap * 2, height - gap * 2, pcc ? 33 : 5);
    outline(ctx, trim, gap * 2, vertical(0, height, '#72726c', '#373832', '#121412', '#08090a'));
    outline(ctx, trim, gap * 1.6, '#0a0c0d');
    outline(ctx, trim, gap, pcc
        ? horizontal(0, width, '#746e62', '#fff2cf', '#6f6d66', '#cec8b0', '#777369', '#ded7ba', '#4b4b46')
        : vertical(0, height, '#645f57', '#393a39', '#575452'));
    outline(ctx, trim, gap * .6, vertical(gap, height - 2 * gap, '#0a091065', '#1b1c22aa', '#0c0b0d76'));
    outline(ctx, openings, 7, vertical(16, 98, '#161412', '#3b3a36', '#8a887a'));
    outline(ctx, openings, 4, '#070709');
    if (pcc) {
        const bar = windows[1].x - 7;
        box(bar, 12, 4, 106, horizontal(bar, 4, '#55534d', '#1a1917', '#121010', '#44413e'));
    }
    const screws = Math.round(width / 132);
    for (let i = 0; i <= screws; i++) {
        for (const y of [gap, height - gap]) screw(42 + i * (width - 84) / screws, y, pcc ? 1.7 : 1.25);
    }
    ctx.restore();
    ctx.clip(openings);
    for (const pane of windows) cloth(ctx, pane, sign.wear);
    const strength = light === 'night' ? .33 : light === 'daylight' ? .035 : .17;
    scatter(ctx, { x: 0, y: 0, width, height }, view, strength);
    ctx.scale(1, height / 150);
    ctx.globalAlpha = .66;
    reflectGlass(ctx, width, light);
    ctx.restore();
}
