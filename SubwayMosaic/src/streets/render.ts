import { exportFrame } from '../mosaic/layout.ts';
import { dimensions, validDimensions, validSize } from '../rendering/size.ts';
import type { PaintRequest, PaintResult } from '../rendering/paint.worker.ts';
import { drawSvg, fit } from '../signs/sign-render.ts';
import { coat } from './enamel.ts';
import { drawPost, drawScrews } from './hardware.ts';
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
    const finial = design.era !== 'modern' && design.era !== 'aluminum';
    const headroom = wall && finial ? (plates.length > 1 ? .96 : 1.8) : 0;
    const stage = { ...box, y: box.y - headroom, height: box.height + headroom };
    const view = preview ? fit(stage, ratio) : exportFrame(crop.margin === 0 ? box : stage, wall, crop, 2);
    const aspect = frame.exact ?? view;
    // Only shade the screen preview at this cap. PNG proofs and
    // downloads still render at the requested resolution.
    const edge = preview && !design.flat ? Math.min(job.width, design.view ? 1600 : 2048) : job.width;
    if (!validSize(aspect, edge)) return;
    const size = dimensions(aspect, edge);
    const face = plates.map(p => `<g transform="translate(${p.x} ${p.y})">${p.face}</g>`).join('');
    const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${size.width}" height="${size.height}" viewBox="${view.x} ${view.y} ${view.width} ${view.height}" preserveAspectRatio="none">${face}</svg>`;
    return { ...size, svg, aspect, view, plates };
}

export async function paintStreet(job: Request, obsolete?: () => boolean): Promise<PaintResult> {
    const image = streetImage(job);
    if (!image) return null;
    if (job.format === 'svg') return image.svg;
    const { width, height, aspect, plates, view } = image;
    const { design, wall } = job;
    const textures: PlateTexture[] = [];
    const canvas = document.createElement('canvas');
    canvas.width = width;
    canvas.height = height;
    const target = canvas.getContext('2d')!;
    try {
        if (design.flat || job.vectorProof) {
            await drawSvg(target, image.svg);
        } else {
            const sx = width / view.width, sy = height / view.height;
            // Bound GPU textures independently from the tiled export size.
            const scale = design.view ? Math.min(112, Math.max(sx, 36)) : sx;
            for (const plate of plates) {
                const texture = await coat(plate, design, scale, obsolete);
                if (!texture) return null;
                textures.push(texture);
            }
            if (wall) streetSky(target, view, design.lighting);
            if (design.view) {
                const { photographStreet } = await import('./street-model.ts');
                if (obsolete?.() || !photographStreet(target, design, textures, view, wall)) return null;
            } else {
                target.setTransform(sx, 0, 0, sy, -view.x * sx, -view.y * sy);
                if (wall) drawPost(target, plates, view, design);
                for (const [i, plate] of plates.entries()) {
                    target.save();
                    target.beginPath();
                    target.roundRect(plate.x, plate.y, plate.width, plate.height, plate.radius);
                    target.clip();
                    target.drawImage(textures[i].color, plate.x, plate.y, plate.width, plate.height);
                    drawScrews(target, plate, i === 0, design);
                    target.restore();
                }
            }
        }
        if (obsolete?.()) return null;
        return { width, height, aspect, pixels: target.getImageData(0, 0, width, height).data };
    } finally {
        for (const plate of textures) plate.color.width = plate.relief.width = 0;
        canvas.width = 0;
    }
}
