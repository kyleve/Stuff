import { bayStyle } from './agencies.ts';
import { rect, type BaySign } from './bay-art.ts';
import { validateBay } from './bay-links.ts';
import { paintBreda } from './breda-surface.ts';
import { finishPanel, surfaceFor } from './panel-finish.ts';
import { exportFrame, type View } from './layout.ts';
import type { FinishRequest, PaintRequest, PaintResult } from './paint.worker.ts';
import { fontFamily, panels, type Measure } from './sign-layout.ts';
import { validateSign } from './sign-links.ts';
import { plate, scuffs, setting } from './sign-surface.ts';
import type { TransitSign } from './signs.ts';
import { dimensions, validDimensions, validSize } from './size.ts';

type SignRequest = Omit<PaintRequest, 'design'> & { design: TransitSign | BaySign };

function fit(box: View, compact: boolean): View {
    const aspect = compact ? 1.8 : 2.9;
    const width = Math.max(box.width * 1.15, box.height * 1.32 * aspect);
    const height = width / aspect;
    return { x: box.x + (box.width - width) / 2, y: (box.height - height) / 2, width, height };
}

function scene(design: TransitSign | BaySign, measure: Measure, wall: boolean) {
    if (design.kind === 'bay') {
        if (validateBay(design)) return;
        const panel = bayStyle(design.style).render(design, measure);
        const { width, height } = panel;
        const finish = rect(0, 0, width, height, 'url(#sheen)') + scuffs(panel, design.wear, false);
        return {
            box: { x: 0, y: 0, width, height }, panel,
            draw: (view: View) => (wall ? panel.background(view) : '') + panel.face + finish,
        };
    }
    if (validateSign(design)) return;
    const boards = panels(design, measure);
    // The two rail boards share a center, but either one can be wider.
    const width = Math.max(...boards.map(board => board.width));
    const box = {
        x: (boards[0].width - width) / 2, y: 0, width,
        height: Math.max(...boards.map(board => board.y + board.height)),
    };
    return {
        box, boards, panel: undefined,
        draw: (view: View) => (wall ? setting(design, view, box) : '')
            + boards.map(board => plate(board, design, wall)).join(''),
    };
}

export function signImage(job: SignRequest, measure: Measure) {
    const { design, frame = {}, wall, preview } = job;
    if (frame.exact && !validDimensions(frame.exact)) return;
    const image = scene(design, measure, wall);
    if (!image) return;
    const { box, draw } = image;
    const crop = preview ? fit(box, preview === 'compact') : exportFrame(box, wall, frame, 40);
    const aspect = frame.exact ?? frame.wallpaper ?? crop;
    if (!validSize(aspect, job.width)) return;
    const size = dimensions(aspect, job.width);
    // Rounding the short edge can leave a sliver beyond the SVG viewBox.
    // Extend the background to those pixels without stretching the sign.
    const unit = Math.max(crop.width / size.width, crop.height / size.height);
    const view = {
        x: crop.x + (crop.width - size.width * unit) / 2,
        y: crop.y + (crop.height - size.height * unit) / 2,
        width: size.width * unit, height: size.height * unit,
    };
    const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${size.width}" height="${size.height}" viewBox="${view.x} ${view.y} ${view.width} ${view.height}" font-family="${fontFamily}" xml:space="preserve">
        <defs>
            <linearGradient id="sheen" x2=".12" y2="1">
                <stop stop-color="#fff" stop-opacity=".12"/>
                <stop offset=".32" stop-color="#fff" stop-opacity=".015"/>
                <stop offset=".65" stop-color="#000" stop-opacity=".025"/>
                <stop offset="1" stop-color="#000" stop-opacity=".085"/>
            </linearGradient>
        </defs>
        ${draw(view)}
    </svg>`;
    return { svg, aspect, ...size, box, view, boards: image.boards ?? [box], panel: image.panel };
}

async function drawSvg(context: CanvasRenderingContext2D, svg: string) {
    const image = new Image();
    const url = URL.createObjectURL(new Blob([svg], { type: 'image/svg+xml' }));
    try {
        image.src = url;
        await image.decode();
        context.drawImage(image, 0, 0);
    } finally {
        URL.revokeObjectURL(url);
    }
}

export async function paintSign(job: SignRequest): Promise<PaintResult | FinishRequest> {
    const canvas = document.createElement('canvas');
    const context = canvas.getContext('2d')!;
    const scene = signImage(job, (line, size, weight, family = fontFamily) => {
        context.font = weight + ' ' + size + 'px ' + family;
        return context.measureText(line).width;
    });
    if (!scene) return null;
    const { svg, aspect, width, height, box, view, panel } = scene;
    if (job.format === 'svg') return svg;
    canvas.width = width;
    canvas.height = height;
    const { design, vectorProof, wall } = job;
    const lighting = design.lighting ?? 'station';
    const surface = surfaceFor(design);
    const cab = !vectorProof && surface === 'breda';
    if (!cab) await drawSvg(context, svg);
    const scale = width / view.width;
    context.setTransform(scale, 0, 0, scale, -view.x * scale, -view.y * scale);
    if (cab && panel && design.kind === 'bay') {
        paintBreda(context, design, panel, view, wall, lighting);
    }
    if (!vectorProof) {
        // The rail name board and direction plate have an open gap between them.
        for (const board of scene.boards) finishPanel(context, design, surface, board, view, wall);
    }
    // Transfer the buffer to the same worker as the mosaic. Large wallpaper
    // textures should not block text entry or dismissing the export sheet.
    const pixels = context.getImageData(0, 0, width, height).data;
    canvas.width = 0;
    const image = { pixels, width, height, aspect };
    if (vectorProof) return image;
    return { image, view, box, surface, lighting, wear: design.wear };
}
