import { exportFrame, type View } from '../mosaic/layout.ts';
import { dimensions, validDimensions, validSize } from '../rendering/size.ts';
import type { PaintRequest } from '../rendering/paint.worker.ts';
import { fit, paintProof } from '../signs/sign-render.ts';
import { intersectionFaces, streetLayout, validateStreets, type StreetArtwork } from './corner.ts';
import { coat } from './enamel.ts';
import { streetSky } from './sky.ts';
import type { PlateTexture } from './street-model.ts';
import { platesFor, type Plate } from './plates.ts';
import { projection } from './projection.ts';
import type { StreetSign } from './street.ts';

type Request = Omit<PaintRequest, 'design'> & { design: StreetArtwork };

function single(sign: StreetSign, wall: boolean) {
    const plates = platesFor(sign);
    const main = plates[0];
    const box = { x: 0, y: 0, width: main.width, height: main.y + main.height };
    // The old finial rises 2.62 inches. A single short blade gets less
    // padding from fit() than a pair. Tight crops still hug the plates.
    const finial = sign.city === 'sf' && sign.era !== 'modern' && sign.era !== 'aluminum';
    const headroom = wall && finial ? (plates.length > 1 ? .96 : 1.8) : 0;
    const room = wall && sign.city === 'nyc' ? 2.75 : 0;
    const stage = { x: box.x - room, width: box.width + room, y: box.y - headroom, height: box.height + headroom };
    return { groups: [{ sign, plates }], box, stage, corner: undefined };
}

// Print each face at the same physical scale. A block stays above its
// own street and a short name stays centered over a longer blade.
function sheet(first: Plate[], second: Plate[]) {
    const width = Math.max(first[0].width, second[0].width);
    let height = 0;
    for (const plates of [first, second]) {
        const x = (width - plates[0].width) / 2;
        for (const plate of plates) {
            plate.x += x;
            plate.y += height;
        }
        height = plates[0].y + plates[0].height + 1;
    }
    return { x: 0, y: 0, width, height: height - 1 };
}

function layout(design: StreetArtwork, wall: boolean, vector: boolean) {
    if (!('second' in design)) return single(design, wall);
    const [a, b] = intersectionFaces(design);
    const first = platesFor(a), second = platesFor(b, true);
    const groups = [{ sign: a, plates: first }, { sign: b, plates: second }];
    if (vector) {
        const box = sheet(first, second);
        return { groups, box, stage: box, corner: undefined };
    }
    const corner = projection(design, first, second);
    return { groups, box: corner.box, stage: wall ? corner.stage : corner.box, corner };
}

function cornerPreview(stage: View, ratio: number) {
    const width = Math.max(stage.width, stage.height * ratio) * 1.1;
    const height = width / ratio;
    return { x: stage.x + (stage.width - width) / 2, y: stage.y + (stage.height - height) / 2, width, height };
}

export function streetImage(job: Request) {
    const { design, preview, frame = {} } = job;
    if (validateStreets(design) || (frame.exact && !validDimensions(frame.exact))) return;
    const wall = job.wall && !design.flat;
    const vector = job.format === 'svg' || !!job.vectorProof || !!design.flat;
    const { groups, corner, stage, box } = layout(design, wall, vector);
    const arrangement = streetLayout(design);
    const stacked = arrangement === 'stacked' || arrangement === 'sheet';
    const ratio = frame.exact ? frame.exact.width / frame.exact.height
        : preview === 'compact' ? stacked ? 1.25 : 1.8
        : preview === 'studio' ? stacked ? 1.55 : 2.1 : 2.9;
    const crop = wall ? frame : { exact: frame.exact };
    const view = preview ? 'second' in design ? cornerPreview(stage, ratio) : fit(stage, ratio)
        : exportFrame(crop.margin === 0 && !corner ? box : stage, wall, crop, 2);
    const aspect = frame.exact ?? view;
    const edge = preview && !design.flat ? Math.min(job.width, 1600) : job.width;
    if (!validSize(aspect, edge)) return;
    const size = dimensions(aspect, edge);
    const plates = groups.flatMap(group => group.plates);
    function toSvg() {
        const face = plates.map(p => `<g transform="translate(${p.x} ${p.y})">${p.face}</g>`).join('');
        return `<svg xmlns="http://www.w3.org/2000/svg" width="${size.width}" height="${size.height}" viewBox="${view.x} ${view.y} ${view.width} ${view.height}" preserveAspectRatio="none">${face}</svg>`;
    }
    return { ...size, aspect, view, plates, svg: vector ? toSvg() : undefined, groups, corner };
}

export async function paintStreet(canvas: HTMLCanvasElement, job: Request, textureLimit: number | undefined, obsolete?: () => boolean) {
    const image = streetImage(job);
    if (!image) return null;
    if (image.svg) return job.format === 'svg' ? image.svg : paintProof(canvas, image, image.svg, obsolete);
    const { wall } = job;
    if (!textureLimit) return null;
    const { width, height, aspect, groups, view, corner } = image;
    const coated = groups.map(({ sign }) => ({ sign, plates: [] as PlateTexture[] }));
    try {
        // Resolve fine letters on a card without using export-size
        // textures there. A tiled file can exceed the device's map limit.
        const density = width / view.width;
        for (const [i, group] of groups.entries()) {
            for (const plate of group.plates) {
                const scale = Math.min(112, textureLimit / Math.max(plate.width, plate.height),
                    Math.max(14, density, Math.min(36, 2 * density)));
                const texture = await coat(plate, group.sign, scale, obsolete);
                if (!texture) return null;
                coated[i].plates.push(texture);
            }
        }
        const { photographStreet } = await import('./street-model.ts');
        if (obsolete?.()) return null;
        canvas.width = width;
        canvas.height = height;
        const target = canvas.getContext('2d')!;
        if (wall) streetSky(target, view, groups[0].sign, corner);
        return photographStreet(target, coated, view, wall, corner) ? { aspect } : null;
    } finally {
        for (const group of coated) for (const plate of group.plates) plate.color.width = plate.relief.width = 0;
    }
}
