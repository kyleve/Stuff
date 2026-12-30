import { exportFrame } from '../mosaic/layout.ts';
import { dimensions, validDimensions, validSize } from '../rendering/size.ts';
import type { PaintRequest } from '../rendering/paint.worker.ts';
import { fit, paintProof } from '../signs/sign-render.ts';
import { coat } from './enamel.ts';
import { streetSky } from './sky.ts';
import type { PlateTexture } from './street-model.ts';
import { platesFor } from './plates.ts';
import { validateStreet, type StreetSign } from './street.ts';

type Request = Omit<PaintRequest, 'design'> & { design: StreetSign };

export function streetImage(job: Request) {
    const { design, preview, frame = {} } = job;
    if (validateStreet(design) || (frame.exact && !validDimensions(frame.exact))) return;
    const plates = platesFor(design);
    const main = plates[0];
    const box = { x: 0, y: 0, width: main.width, height: main.y + main.height };
    const ratio = frame.exact ? frame.exact.width / frame.exact.height : preview === 'compact' ? 1.8 : 2.9;
    const wall = job.wall && !design.flat;
    const crop = wall ? frame : { exact: frame.exact };
    // The old finial rises 2.62 inches. A single short blade gets less
    // padding from fit() than a pair. Tight crops still hug the plates.
    const finial = design.city === 'sf' && design.era !== 'modern' && design.era !== 'aluminum';
    const headroom = wall && finial ? (plates.length > 1 ? .96 : 1.8) : 0;
    // New York blades project to the right of the pole. Allow for the
    // strap and column on the left only in views that include hardware.
    const room = wall && design.city === 'nyc' ? 2.75 : 0;
    const stage = { x: box.x - room, width: box.width + room, y: box.y - headroom, height: box.height + headroom };
    const view = preview ? fit(stage, ratio) : exportFrame(crop.margin === 0 ? box : stage, wall, crop, 2);
    const aspect = frame.exact ?? view;
    // Only shade the screen preview at this cap. PNG proofs and
    // downloads still render at the requested resolution.
    const edge = preview && !design.flat ? Math.min(job.width, 1600) : job.width;
    if (!validSize(aspect, edge)) return;
    const size = dimensions(aspect, edge);
    // The 3D scene textures each plate separately and never needs a combined SVG.
    function toSvg() {
        const face = plates.map(p => `<g transform="translate(${p.x} ${p.y})">${p.face}</g>`).join('');
        return `<svg xmlns="http://www.w3.org/2000/svg" width="${size.width}" height="${size.height}" viewBox="${view.x} ${view.y} ${view.width} ${view.height}" preserveAspectRatio="none">${face}</svg>`;
    }
    return { ...size, aspect, view, plates, toSvg };
}

export async function paintStreet(canvas: HTMLCanvasElement, job: Request, textureLimit: number | undefined, obsolete?: () => boolean) {
    const image = streetImage(job);
    if (!image) return null;
    if (job.format === 'svg') return image.toSvg();
    const { design, wall } = job;
    if (design.flat || job.vectorProof) return paintProof(canvas, image, image.toSvg(), obsolete);
    if (!textureLimit) return null;
    const { width, height, aspect, plates, view } = image;
    const textures: PlateTexture[] = [];
    try {
        // Bound GPU textures independently from the tiled export size.
        const density = width / view.width;
        for (const plate of plates) {
            // Small cards can still resolve thin strokes with two texture
            // samples per output pixel. Larger views keep the die detail.
            const scale = Math.min(112, textureLimit / Math.max(plate.width, plate.height),
                Math.max(14, density, Math.min(36, 2 * density)));
            const texture = await coat(plate, design, scale, obsolete);
            if (!texture) return null;
            textures.push(texture);
        }
        const { photographStreet } = await import('./street-model.ts');
        if (obsolete?.()) return null;
        canvas.width = width;
        canvas.height = height;
        const target = canvas.getContext('2d')!;
        if (wall) streetSky(target, view, design);
        return photographStreet(target, design, textures, view, wall) ? { aspect } : null;
    } finally {
        for (const plate of textures) plate.color.width = plate.relief.width = 0;
    }
}
