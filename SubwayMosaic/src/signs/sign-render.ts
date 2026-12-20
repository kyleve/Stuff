import { bayStyle } from './agencies.ts';
import { rect, type BayPanel, type BaySign } from './bay/bay-art.ts';
import { validateBay } from './bay/bay-links.ts';
import { paintBartDisplay } from './bart/bart-display-surface.ts';
import { paintBreda } from './muni/breda-surface.ts';
import { finishPanel, surfaceFor } from './panel-finish.ts';
import { exportFrame, type View } from '../mosaic/layout.ts';
import { framedPanel } from './muni/lrv-front.ts';
import { paintElectronic } from './muni/muni-electronic.ts';
import type { FinishRequest, PaintRequest, PaintResult } from '../rendering/paint.worker.ts';
import { paintRollsign } from './muni/rollsign-surface.ts';
import { fontFamily, panels, type Measure } from './sign-layout.ts';
import { validateSign } from './sign-links.ts';
import { plate, scuffs, setting } from './sign-surface.ts';
import { isFlat, type TransitSign } from './signs.ts';
import { dimensions, validDimensions, validSize } from '../rendering/size.ts';

export type SignRequest = Omit<PaintRequest, 'design'> & {
    design: TransitSign | BaySign;
    obsolete?: () => boolean;
};

export function fit(box: View, aspect: number): View {
    const width = Math.max(box.width * 1.15, box.height * 1.32 * aspect);
    const height = width / aspect;
    return { x: box.x + (box.width - width) / 2, y: box.y + (box.height - height) / 2, width, height };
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
    const { design, preview } = job;
    const flat = isFlat(design);
    const wall = job.wall && !flat;
    const frame = flat ? { exact: job.frame?.exact } : job.frame ?? {};
    if (frame.exact && !validDimensions(frame.exact)) return;
    const image = scene(design, measure, wall);
    if (!image) return;
    const { box, draw } = image;
    const bounds = wall && design.kind === 'bay' ? framedPanel(design, box) : box;
    const ratio = frame.exact ? frame.exact.width / frame.exact.height : preview === 'compact' ? 1.8 : 2.9;
    const crop = preview ? fit(bounds, ratio) : exportFrame(bounds, wall, frame, 40);
    const aspect = frame.exact ?? frame.wallpaper ?? crop;
    if (!validSize(aspect, job.width)) return;
    const size = dimensions(aspect, job.width);
    // Rounding the short edge can leave a sliver beyond the SVG viewBox.
    // Extend the background to those pixels without stretching the sign.
    const unit = Math.max(crop.width / size.width, crop.height / size.height);
    // A print cut runs right to the edges. Fit its exact viewBox to the
    // rounded pixel size so a half-pixel of transparency can't frame the PNG.
    const tight = flat && !preview && !frame.exact;
    const view = tight ? box : {
        x: crop.x + (crop.width - size.width * unit) / 2,
        y: crop.y + (crop.height - size.height * unit) / 2,
        width: size.width * unit, height: size.height * unit,
    };
    const finish = flat ? '' : `<defs>
            <linearGradient id="sheen" x2=".12" y2="1">
                <stop stop-color="#fff" stop-opacity=".12"/>
                <stop offset=".32" stop-color="#fff" stop-opacity=".015"/>
                <stop offset=".65" stop-color="#000" stop-opacity=".025"/>
                <stop offset="1" stop-color="#000" stop-opacity=".085"/>
            </linearGradient>
        </defs>`;
    const fitPixels = tight && job.format === 'raster' ? ' preserveAspectRatio="none"' : '';
    const svgHeight = tight && job.format === 'svg' ? size.width * box.height / box.width : size.height;
    const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${size.width}" height="${svgHeight}" viewBox="${view.x} ${view.y} ${view.width} ${view.height}"${fitPixels} font-family="${fontFamily}" xml:space="preserve">
        ${finish}${draw(view)}
    </svg>`;
    return { svg, aspect, ...size, box, view, boards: image.boards ?? [box], panel: image.panel };
}

export function display(
    context: CanvasRenderingContext2D, design: BaySign, panel: BayPanel, view: View, wall: boolean,
) {
    const box = { x: 0, y: 0, width: panel.width, height: panel.height };
    switch (design.style) {
        case 'breda':
            if (surfaceFor(design) === 'breda') paintBreda(context, design, panel, design.lighting ?? 'station');
            break;
        case 'breda-color':
        case 'siemens':
            paintElectronic(context, design, box, view, wall);
            break;
        case 'pcc':
        case 'boeing':
            paintRollsign(context, design, panel, view, wall);
            break;
        case 'bart-vehicle':
        case 'bart-arrival':
            paintBartDisplay(context, design, box, view, wall);
            break;
    }
}

export async function drawSvg(context: CanvasRenderingContext2D, svg: string) {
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

async function photographSign(job: SignRequest, measure: Measure) {
    const { design, frame = {}, preview, wall } = job;
    if (frame.exact && !validDimensions(frame.exact)) return null;
    if (design.kind !== 'bay' || validateBay(design)) return null;
    const isolated = design.view === 'led' ? 2.65 : 3.8;
    const ratio = preview === 'compact' ? 1.8 : wall ? 2.9 : isolated;
    const aspect = frame.exact ?? frame.wallpaper ?? { width: ratio, height: 1 };
    if (!validSize(aspect, job.width)) return null;
    // The lightbox uses the editable plate. The arrival board builds its
    // lamps directly from the same letter layout as the 2D version.
    let face: HTMLCanvasElement | undefined;
    if (design.view !== 'led') {
        const plate = signImage({ design, width: 2624, wall: false, format: 'svg' }, measure);
        if (!plate) return null;
        face = document.createElement('canvas');
        face.width = plate.width;
        face.height = plate.height;
        await drawSvg(face.getContext('2d')!, plate.svg);
    }
    const { photograph } = await import('./bart/lightbox-camera.ts');
    const { width, height } = dimensions(aspect, preview ? Math.min(1600, job.width) : job.width);
    const canvas = document.createElement('canvas');
    canvas.width = width;
    canvas.height = height;
    const target = canvas.getContext('2d')!;
    // A nearly square portrait can round to a square at proof resolution.
    const reserveClock = !!frame.wallpaper && aspect.width < aspect.height;
    try {
        if (job.obsolete?.() || !photograph(target, face, design, wall, frame.margin ?? 1, reserveClock)) return null;
        const pixels = target.getImageData(0, 0, width, height).data;
        return { pixels, width, height, aspect };
    } finally {
        if (face) face.width = 0;
        canvas.width = 0;
    }
}

export async function paintSign(job: SignRequest): Promise<PaintResult | FinishRequest> {
    const canvas = document.createElement('canvas');
    const context = canvas.getContext('2d')!;
    const measure: Measure = (line, size, weight, family = fontFamily) => {
        context.font = weight + ' ' + size + 'px ' + family;
        return context.measureText(line).width;
    };
    if (job.design.view && job.format === 'raster' && !job.vectorProof) {
        if (job.design.view !== 'model') return photographSign(job, measure);
        const { renderModel } = await import('./sign-model.ts');
        return job.obsolete?.() ? null : renderModel(job, measure);
    }
    const scene = signImage(job, measure);
    if (!scene) return null;
    const { svg, aspect, width, height, box, view, panel } = scene;
    if (job.format === 'svg') return svg;
    canvas.width = width;
    canvas.height = height;
    const { design, wall } = job;
    const vectorProof = job.vectorProof || isFlat(design);
    const lighting = design.lighting ?? 'station';
    const surface = surfaceFor(design);
    if (vectorProof || wall || surface !== 'breda') await drawSvg(context, svg);
    const scale = width / view.width;
    if (job.obsolete?.()) {
        canvas.width = 0;
        return null;
    }
    context.setTransform(scale, 0, 0, scale, -view.x * scale, -view.y * scale);
    if (!vectorProof && panel && design.kind === 'bay') {
        display(context, design, panel, view, wall);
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
