import { bayStyle } from './agencies.ts';
import type { BayPanel, BaySign, View } from './bay/bay-art.ts';
import { validateBay } from './bay/bay-links.ts';
import { capture } from '../rendering/capture.ts';
import { framedPanel, frontProfile, frontSkin, hasFrontSkin } from './muni/lrv-front.ts';
import { panelCamera } from '../rendering/scene-camera.ts';
import type { ScenePlate } from '../rendering/scene-parts.ts';
import { fontFamily, panels, rect, type Measure, type Panel } from './sign-layout.ts';
import { validateSign } from './sign-links.ts';
import { trainFace } from './bart/bart-display-surface.ts';
import { paintBreda } from './muni/breda-surface.ts';
import { bredaLayout, type BredaLayout } from './muni/muni-displays.ts';
import { paintElectronic } from './muni/muni-electronic.ts';
import { paintRollsign } from './muni/rollsign-surface.ts';
import { drawSvg, type SignRequest } from './sign-render.ts';
import { scuffs } from './sign-surface.ts';
import { dimensions, validDimensions, validSize } from '../rendering/size.ts';
import { buildMta } from './mta/mta-scene.ts';
import { buildBayStation } from './bay/bay-station-scene.ts';
import { buildVehicle } from './bay/vehicle-scene.ts';

function bayBoard(design: BaySign, measure: Measure) {
    // The monochrome Breda paints an opaque face from its LCD cells.
    // Only the SVG preview and export need the vector drawing.
    return design.style === 'breda' ? bredaLayout(design) : bayStyle(design.style).render(design, measure);
}

function display(ctx: CanvasRenderingContext2D, design: BaySign, panel: BayPanel) {
    switch (design.style) {
        case 'breda-color':
        case 'siemens': return paintElectronic(ctx, design, panel);
        case 'pcc':
        case 'boeing': return paintRollsign(ctx, design, panel);
        case 'bart-vehicle': trainFace(ctx, design); break;
    }
}

type ModelPanel = Panel | (View & (BayPanel | BredaLayout));

// Keep the lettering in panel coordinates. The renderer supplies the
// housing, highlights, shadows and background separately in world space.
async function face(panel: ModelPanel, { design, obsolete }: SignRequest, resolution: number): Promise<ScenePlate> {
    const { x, y, width, height } = panel;
    const canvas = document.createElement('canvas');
    Object.assign(canvas, dimensions(panel, resolution));
    const ctx = canvas.getContext('2d')!;
    if ('cells' in panel) {
        ctx.setTransform(canvas.width / width, 0, 0, canvas.height / height, 0, 0);
        const emission = paintBreda(ctx, panel, design.lighting);
        return { canvas, x, y, width, height, emission };
    }
    const pale = design.kind === 'north' || design.kind === 'lirr';
    const base = design.kind === 'bay' ? '' : rect(0, 0, width, height, pale ? '#f8f8f5' : '#0b0c0e');
    // Color LCDs use the same SVG text and badge twice. Decode them once
    // on clear glass so the backlight excludes the housing and scuffs.
    const illuminated = 'illuminated' in panel && panel.illuminated;
    const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${canvas.width}" height="${canvas.height}"
        viewBox="0 0 ${width} ${height}" preserveAspectRatio="none" font-family="${fontFamily}" color="#f9f9f7" xml:space="preserve">
        ${base}${illuminated || panel.face + scuffs(panel, design.wear, pale)}
    </svg>`;
    await drawSvg(ctx, svg);
    // The destination can change while the SVG decodes. Skip the display
    // texture and its light map if a newer edit is waiting.
    if (design.kind === 'bay' && 'background' in panel && !obsolete?.()) {
        ctx.setTransform(canvas.width / width, 0, 0, canvas.height / height, 0, 0);
        const emission = display(ctx, design, panel);
        return { canvas, x, y, width, height, emission };
    }
    return { canvas, x, y, width, height };
}

async function cabFinish(plate: ScenePlate, boeing: boolean, resolution: number) {
    const { width, height } = plate;
    const { roof, shoulder, floor } = frontProfile(width, boeing);
    const span = width + 2 * shoulder;
    const canvas = document.createElement('canvas');
    // The cab extends well below the sign. Bound the longer texture
    // dimension even on a narrow Boeing with a tall windshield.
    const ratio = (floor - roof) / span;
    canvas.width = Math.min(resolution, 3072, Math.floor(4096 / ratio));
    canvas.height = Math.round(canvas.width * ratio);
    await drawSvg(canvas.getContext('2d')!, `<svg xmlns="http://www.w3.org/2000/svg" width="${canvas.width}" height="${canvas.height}"
        viewBox="${-shoulder} ${roof} ${span} ${floor - roof}" preserveAspectRatio="none">${frontSkin(width, height, boeing)}</svg>`);
    return canvas;
}

export async function renderModel(canvas: HTMLCanvasElement, job: SignRequest, measure: Measure) {
    const { design, wall, preview, frame = {} } = job;
    if (frame.exact && !validDimensions(frame.exact)) return null;
    if (design.kind === 'bay' ? validateBay(design) : validateSign(design)) return null;
    const boards = design.kind === 'bay'
        ? [{ x: 0, y: 0, ...bayBoard(design, measure) }]
        : panels(design, measure);
    const span = Math.max(...boards.map(b => b.width)) / 100;
    const rise = Math.max(...boards.map(b => b.height + b.y)) / 100;
    const aspect = frame.exact ?? frame.wallpaper ?? { width: preview === 'compact' ? 1.8 : wall ? 2.9 : span / rise, height: 1 };
    if (!validSize(aspect, job.width)) return null;
    const size = dimensions(aspect, preview ? Math.min(job.width, 1600) : job.width);
    const thumbnail = !!preview && job.width <= 480;
    const resolution = thumbnail ? 1024 : Math.min(4096, Math.max(2048, job.width));
    const ratio = size.width / size.height;
    const reserveClock = !!frame.wallpaper && aspect.width < aspect.height;
    const bounds = wall && design.kind === 'bay' ? framedPanel(design, boards[0]) : undefined;
    const camera = panelCamera(bounds ? { width: bounds.width / 100, height: bounds.height / 100 }
        : { width: span, height: rise }, ratio, wall, frame.margin ?? 1, reserveClock);
    const plates = await Promise.all(boards.map(board => face(board, job, resolution)));
    let skin: HTMLCanvasElement | undefined;
    try {
        if (job.obsolete?.()) return null;
        if (wall && design.kind === 'bay' && hasFrontSkin(design)) {
            skin = await cabFinish(plates[0], design.style === 'boeing', resolution);
            if (job.obsolete?.()) return null;
        }
        Object.assign(canvas, size);
        const rendered = capture(canvas.getContext('2d')!, camera, reserveClock, scene => {
            if (design.kind !== 'bay') return buildMta(scene, design, plates, wall, thumbnail);
            const family = bayStyle(design.style).family;
            if (family === 'lrv' || family === 'streetcar' || design.style === 'bart-vehicle') {
                buildVehicle(scene, design, plates[0], wall, thumbnail, skin);
            } else buildBayStation(scene, design, plates[0], wall);
        });
        return rendered ? { aspect } : null;
    } finally {
        if (skin) skin.width = 0;
        for (const plate of plates) {
            plate.canvas.width = 0;
            if (plate.emission) plate.emission.width = 0;
        }
    }
}
