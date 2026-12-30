import { paintSign } from '../signs/sign-render.ts';
import { modelSurface } from './context.ts';
import { isFlat, type Artwork } from '../signs/signs.ts';
import type { Framing, PaintRequest, Photograph, WorkerRequest, WorkerResult } from './paint.worker.ts';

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

// Replies arrive in posting order. A lost reply invalidates that worker's
// queue. Resolve its callers together and start fresh on the next request.
function startArtist(index: number) {
    const worker = new Worker(new URL('./paint.worker.ts', import.meta.url), { type: 'module' });
    const replies: { receive: (result: WorkerResult) => void; lost: () => void }[] = [];
    worker.onmessage = ({ data }: MessageEvent<WorkerResult>) => replies.shift()?.receive(data);
    function fail() {
        worker.terminate();
        if (artists[index]?.worker === worker) artists[index] = undefined;
        for (const reply of replies.splice(0)) reply.lost();
    }
    // Some Chromium builds dispatch messageerror without exposing an
    // onmessageerror property. A missed event would leave the frame pending.
    worker.addEventListener('error', fail);
    worker.addEventListener('messageerror', fail);
    return { worker, replies };
}

const artists: (ReturnType<typeof startArtist> | undefined)[] = [];
export type StudioRequest = Omit<PaintRequest, 'design'> & { design: Artwork };

function submit(job: WorkerRequest, index = 0, obsolete?: () => boolean): Promise<WorkerResult> {
    return new Promise(resolve => {
        // A browser can start the first worker but refuse a second.
        // Only retry a column the editor still needs. A late failure
        // must not hold the next edit behind a second pass at the old one.
        function lost() {
            resolve(index && artists[0] && !obsolete?.() ? submit(job) : null);
        }
        try {
            const { worker, replies } = artists[index] ??= startArtist(index);
            worker.postMessage(job);
            replies.push({ receive: resolve, lost });
        } catch (error) {
            console.error(error);
            lost();
        }
    });
}

function isPhotograph(result: WorkerResult): result is Photograph {
    return !!result && typeof result !== 'string' && 'parts' in result;
}

function columnCount(longEdge: number) {
    // On thumbnails and small proofs, repeating the layout and sending
    // more textures to the camera costs more than sharing the pixel work saves.
    if (longEdge < 1600) return 1;
    // Leave at least half the cores free. More than three columns adds
    // camera work with little change in paint time, even on large PNGs.
    const cores = navigator.hardwareConcurrency;
    return cores >= 6 ? 3 : cores >= 4 ? 2 : 1;
}

async function photograph(canvas: HTMLCanvasElement, job: PaintRequest, textureLimit: number, obsolete?: () => boolean) {
    const count = columnCount(job.width);
    const painting = Promise.all(Array.from({ length: count }, (_, index) => submit({
        ...job, format: 'raster', textureLimit, column: { index, count },
    }, index, obsolete)));
    // Start both requests together. Always drain every worker, even if
    // another column or the camera fails, so edits cannot pile up.
    const camera = import('../mosaic/mosaic-scene.ts').catch((error: unknown) => {
        console.error(error);
        return null;
    });
    const result = await painting;
    // A switch to Flat can supersede this job while the camera is
    // still loading. Only a current photograph needs to wait for it.
    if (obsolete?.() || !result.every(isPhotograph)) return null;
    const scene = await camera;
    if (!scene || obsolete?.()) return null;
    return scene.photographTiles(canvas, result);
}

// The caller owns the destination and decides when to release it. Keep the
// photographed tiles on this canvas through resizing, zoom and PNG encoding.
export async function request(canvas: HTMLCanvasElement, job: StudioRequest, obsolete?: () => boolean): Promise<Framing | string | null> {
    try {
        // Flat artwork, SVG proofs and picker samples never need a GPU.
        const { vectorProof, ...settings } = job;
        const needsModel = job.format === 'raster' && !vectorProof && !isFlat(job.design);
        const surface = needsModel ? modelSurface() : undefined;
        if (surface === null) return null;
        if ('kind' in job.design) {
            if (job.design.kind === 'street') {
                const { paintStreet } = await import('../streets/render.ts');
                if (obsolete?.()) return null;
                return await paintStreet(canvas, { ...job, design: job.design }, surface?.textureLimit, obsolete);
            }
            return await paintSign(canvas, { ...job, design: job.design, obsolete });
        }
        const fields = { ...settings, design: job.design };
        if (surface) return await photograph(canvas, fields, surface.textureLimit, obsolete);

        const image = await submit({ ...fields, format: job.format === 'svg' ? 'svg' : 'proof' });
        if (obsolete?.() || isPhotograph(image)) return null;
        if (!image || typeof image === 'string') return image;
        canvas.width = image.width;
        canvas.height = image.height;
        const context = canvas.getContext('2d');
        if (!context) return null;
        context.putImageData(new ImageData(image.pixels, image.width, image.height), 0, 0);
        return { aspect: image.aspect, tileMap: image.tileMap };
    } catch (error) {
        console.error(error);
        return null;
    }
}

export type RasterRequest = Omit<StudioRequest, 'format'>;
export async function raster(canvas: HTMLCanvasElement, job: RasterRequest, obsolete?: () => boolean) {
    const image = await request(canvas, { ...job, format: 'raster' }, obsolete);
    return image && typeof image !== 'string' ? image : null;
}

// The wall and vehicle buttons normally paint only once. A worker failure
// can lose the whole batch. Retry just the missing samples after the editor
// next renders successfully, so persistent failures cannot start a retry loop.
const missingSamples = new Map<HTMLCanvasElement, RasterRequest>();

export async function drawSample(canvas: HTMLCanvasElement, job: RasterRequest) {
    if (!await raster(canvas, { ...job, vectorProof: true })) missingSamples.set(canvas, job);
}

export function retrySamples() {
    for (const [canvas, job] of missingSamples) void drawSample(canvas, job);
    missingSamples.clear();
}
