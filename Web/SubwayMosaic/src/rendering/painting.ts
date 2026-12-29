import { paintSign } from '../signs/sign-render.ts';
import { modelSurface } from './context.ts';
import { isFlat, type Artwork } from '../signs/signs.ts';
import type { Painting, PaintRequest, WorkerRequest, WorkerResult } from './paint.worker.ts';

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
function startArtist() {
    const worker = new Worker(new URL('./paint.worker.ts', import.meta.url), { type: 'module' });
    const replies: ((result: WorkerResult) => void)[] = [];
    worker.onmessage = ({ data }: MessageEvent<WorkerResult>) => replies.shift()?.(data);
    worker.onerror = worker.onmessageerror = () => {
        worker.terminate();
        if (artist?.worker === worker) artist = undefined;
        for (const reply of replies.splice(0)) reply(null);
    };
    return { worker, replies };
}

let artist: ReturnType<typeof startArtist> | undefined;
export type StudioRequest = Omit<PaintRequest, 'design'> & { design: Artwork };

function submit(job: WorkerRequest) {
    return new Promise<WorkerResult>(resolve => {
        try {
            const { worker, replies } = artist ??= startArtist();
            worker.postMessage(job);
            replies.push(resolve);
        } catch (error) {
            console.error(error);
            resolve(null);
        }
    });
}

export async function request(job: StudioRequest, obsolete?: () => boolean) {
    // Flat artwork, SVG proofs and picker samples never need a GPU.
    const { vectorProof, ...settings } = job;
    const needsModel = job.format === 'raster' && !vectorProof && !isFlat(job.design);
    const surface = needsModel ? modelSurface() : undefined;
    if (surface === null) return null;
    if ('kind' in job.design) {
        try {
            if (job.design.kind === 'street') {
                const { paintStreet } = await import('../streets/render.ts');
                if (obsolete?.()) return null;
                return await paintStreet({ ...job, design: job.design }, obsolete);
            }
            return await paintSign({ ...job, design: job.design, obsolete });
        } catch (error) {
            console.error(error);
            return null;
        }
    }
    const fields = { ...settings, design: job.design };
    const painting = submit(surface
        ? { ...fields, format: 'raster', textureLimit: surface.textureLimit }
        : { ...fields, format: job.format === 'svg' ? 'svg' : 'proof' });
    // Start both requests together. Always drain the worker, even if the
    // camera download fails, so edits cannot pile up in its queue.
    const camera = surface && import('../mosaic/mosaic-scene.ts').catch((error: unknown) => {
        console.error(error);
        return null;
    });
    const result = await painting;
    // A switch to Flat can supersede this job while the camera is
    // still loading. Only a current photograph needs to wait for it.
    if (obsolete?.()) return null;
    if (!result || typeof result === 'string' || !('parts' in result)) return result;
    const scene = await camera;
    if (!scene || obsolete?.()) return null;
    try {
        return scene.photographTiles(result);
    } catch (error) {
        console.error(error);
        return null;
    }
}

export async function raster(job: Omit<StudioRequest, 'format'>, obsolete?: () => boolean) {
    const image = await request({ ...job, format: 'raster' }, obsolete);
    return image && typeof image !== 'string' ? image : null;
}

export function draw(canvas: HTMLCanvasElement, image: Painting) {
    canvas.width = image.width;
    canvas.height = image.height;
    canvas.getContext('2d')!.putImageData(new ImageData(image.pixels, image.width, image.height), 0, 0);
}

// The style and vehicle buttons normally paint only once. A worker failure
// can lose the whole batch. Retry just the missing samples after the editor
// next renders successfully, so persistent failures cannot start a retry loop.
type Sample = Omit<StudioRequest, 'format'>;
const missingSamples = new Map<HTMLCanvasElement, Sample>();

export async function drawSample(canvas: HTMLCanvasElement, job: Sample) {
    const image = await raster({ ...job, vectorProof: true });
    if (image) draw(canvas, image);
    else missingSamples.set(canvas, job);
}

export function retrySamples() {
    for (const [canvas, job] of missingSamples) void drawSample(canvas, job);
    missingSamples.clear();
}
