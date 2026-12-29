import { bayStyle } from './agencies.ts';
import { rect, type BaySign } from './bay/bay-art.ts';
import { validateBay } from './bay/bay-links.ts';
import { exportFrame, type View } from '../mosaic/layout.ts';
import { framedPanel } from './muni/lrv-front.ts';
import type { PaintRequest } from '../rendering/paint.worker.ts';
import { fontFamily, panels, type Measure } from './sign-layout.ts';
import { validateSign } from './sign-links.ts';
import { plate, scuffs, setting } from './sign-surface.ts';
import { isFlat, type TransitSign } from './signs.ts';
import { dimensions, validDimensions, validSize, type Size } from '../rendering/size.ts';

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

async function decodeSvg(svg: string) {
    const image = new Image();
    const url = URL.createObjectURL(new Blob([svg], { type: 'image/svg+xml' }));
    try {
        image.src = url;
        await image.decode();
        return image;
    } finally {
        URL.revokeObjectURL(url);
    }
}

export async function drawSvg(context: CanvasRenderingContext2D, svg: string) {
    context.drawImage(await decodeSvg(svg), 0, 0);
}

export async function paintProof(canvas: HTMLCanvasElement, image: Size & { aspect: Size }, svg: string, obsolete?: () => boolean) {
    // Leave the current proof visible until its replacement has decoded.
    const face = await decodeSvg(svg);
    if (obsolete?.()) return null;
    canvas.width = image.width;
    canvas.height = image.height;
    canvas.getContext('2d')!.drawImage(face, 0, 0);
    return { aspect: image.aspect };
}

async function photographSign(canvas: HTMLCanvasElement, job: SignRequest, measure: Measure) {
    const { design, frame = {}, preview, wall } = job;
    if (frame.exact && !validDimensions(frame.exact)) return null;
    if (design.kind !== 'bay' || validateBay(design)) return null;
    const isolated = design.view === 'led' ? 2.65 : 3.8;
    const ratio = preview === 'compact' ? 1.8 : wall ? 2.9 : isolated;
    const aspect = frame.exact ?? frame.wallpaper ?? { width: ratio, height: 1 };
    if (!validSize(aspect, job.width)) return null;
    // The lightbox uses the editable plate. The arrival board builds its
    // lamps directly from the same letter layout as the editable SVG.
    const face = design.view === 'led' ? undefined : document.createElement('canvas');
    try {
        if (face) {
            const plate = signImage({ design, width: 2624, wall: false, format: 'svg' }, measure);
            if (!plate) return null;
            face.width = plate.width;
            face.height = plate.height;
            await drawSvg(face.getContext('2d')!, plate.svg);
            if (job.obsolete?.()) return null;
        }
        const { photograph } = await import('./bart/lightbox-camera.ts');
        if (job.obsolete?.()) return null;
        Object.assign(canvas, dimensions(aspect, preview ? Math.min(1600, job.width) : job.width));
        const target = canvas.getContext('2d')!;
        // A nearly square portrait can round to a square at proof resolution.
        const reserveClock = !!frame.wallpaper && aspect.width < aspect.height;
        return photograph(target, face, design, wall, frame.margin ?? 1, reserveClock) ? { aspect } : null;
    } finally {
        if (face) face.width = 0;
    }
}

export async function paintSign(canvas: HTMLCanvasElement, job: SignRequest) {
    const context = canvas.getContext('2d')!;
    const measure: Measure = (line, size, weight, family = fontFamily) => {
        context.font = weight + ' ' + size + 'px ' + family;
        return context.measureText(line).width;
    };
    if (!isFlat(job.design) && job.format === 'raster' && !job.vectorProof) {
        if (!job.design.view) return null;
        if (job.design.view !== 'model') return photographSign(canvas, job, measure);
        const { renderModel } = await import('./sign-model.ts');
        return job.obsolete?.() ? null : renderModel(canvas, job, measure);
    }
    const scene = signImage(job, measure);
    if (!scene) return null;
    return job.format === 'svg' ? scene.svg : paintProof(canvas, scene, scene.svg, job.obsolete);
}
