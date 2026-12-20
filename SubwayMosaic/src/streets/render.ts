import { exportFrame } from '../mosaic/layout.ts';
import { dimensions, validDimensions, validSize } from '../rendering/size.ts';
import type { PaintRequest, PaintResult } from '../rendering/paint.worker.ts';
import { drawSvg, fit } from '../signs/sign-render.ts';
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
    const view = preview ? fit(box, ratio) : exportFrame(box, false, { exact: frame.exact }, 2);
    const aspect = frame.exact ?? view;
    if (!validSize(aspect, job.width)) return;
    const size = dimensions(aspect, job.width);
    const face = plates.map(p => `<g transform="translate(${p.x} ${p.y})">${p.face}</g>`).join('');
    const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${size.width}" height="${size.height}" viewBox="${view.x} ${view.y} ${view.width} ${view.height}" preserveAspectRatio="none">${face}</svg>`;
    return { ...size, svg, aspect, view, plates };
}

export async function paintStreet(job: Request, obsolete?: () => boolean): Promise<PaintResult> {
    const image = streetImage(job);
    if (!image) return null;
    if (job.format === 'svg') return image.svg;
    const { width, height, aspect } = image;
    const canvas = document.createElement('canvas');
    canvas.width = width;
    canvas.height = height;
    const target = canvas.getContext('2d')!;
    try {
        await drawSvg(target, image.svg);
        if (obsolete?.()) return null;
        return { width, height, aspect, pixels: target.getImageData(0, 0, width, height).data };
    } finally {
        canvas.width = 0;
    }
}
