import { paintSign } from './sign-render.ts';
import type { Artwork } from './signs.ts';
import type { ExportFrame, Preview } from './layout.ts';
import type { FinishRequest, Painting, PaintRequest, PaintResult } from './paint.worker.ts';

export function byId<T extends HTMLElement = HTMLElement>(id: string) {
    const node = document.getElementById(id);
    if (!node) throw new Error('Missing ' + id);
    return node as T;
}

// Keep one delay across consecutive edits so the indicator stays up until
// the newest result arrives, even while the user drags the weathering slider.
export function progressIndicator(status: HTMLElement, label: string | (() => string)) {
    let timer: number | undefined;
    return (busy: boolean) => {
        if (!busy) {
            window.clearTimeout(timer);
            timer = undefined;
            status.textContent = '';
        } else if (timer === undefined && !status.textContent) {
            timer = window.setTimeout(() => {
                status.textContent = typeof label === 'string' ? label : label();
            }, 150);
        }
    };
}

// A worker keeps typing and scrolling responsive while shading millions of
// pixels. It returns exactly one result per request, in posting order.
const artist = new Worker(new URL('./paint.worker.ts', import.meta.url), { type: 'module' });
const replies: ((result: PaintResult) => void)[] = [];
let unavailable = false;
artist.onmessage = ({ data }: MessageEvent<PaintResult>) => replies.shift()?.(data);
artist.onerror = () => {
    unavailable = true;
    for (const reply of replies.splice(0)) reply(null);
};

export type StudioRequest = Omit<PaintRequest, 'design'> & { design: Artwork };

function submit(job: PaintRequest | FinishRequest) {
    return new Promise<PaintResult>((resolve) => {
        if (unavailable) return resolve(null);
        artist.postMessage(job, 'image' in job ? [job.image.pixels.buffer] : []);
        replies.push(resolve);
    });
}

export async function request(job: StudioRequest) {
    if ('kind' in job.design) {
        try {
            const result = await paintSign({ ...job, design: job.design });
            return result && typeof result !== 'string' && 'image' in result ? submit(result) : result;
        } catch (error) {
            console.error(error);
            return null;
        }
    }
    const result = await submit({ ...job, design: job.design });
    if (!result || typeof result === 'string' || !result.relief) return result;
    try {
        const { photographTiles } = await import('./mosaic-scene.ts');
        return photographTiles(result, result.relief, job.design);
    } catch (error) {
        console.error(error);
        return null;
    }
}

export async function raster(design: Artwork, width: number, wall: boolean, preview?: Preview, frame?: ExportFrame, vectorProof = false) {
    const image = await request({ design, width, wall, preview, frame, format: 'raster', vectorProof });
    return image && typeof image !== 'string' ? image : null;
}

export function draw(canvas: HTMLCanvasElement, image: Painting) {
    canvas.width = image.width;
    canvas.height = image.height;
    canvas.getContext('2d')!.putImageData(new ImageData(image.pixels, image.width, image.height), 0, 0);
}
