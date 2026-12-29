import { byId, drawSample, raster } from '../rendering/painting.ts';
import type { Artwork } from '../signs/signs.ts';

// Limit the editor and library independently of export proofs and files.
const sign = byId('sign');
export const previewLimit = Number(sign.dataset.previewLimit) || 2880;
export const draftPreview = sign.hasAttribute('data-draft');

export function previews(root: HTMLElement | null, busy?: () => boolean) {
    const jobs = new WeakMap<Element, Artwork>();
    const queue = new Set<HTMLCanvasElement>();
    let loading = false;
    const observer = new IntersectionObserver(entries => {
        for (const entry of entries) {
            const canvas = entry.target as HTMLCanvasElement;
            if (entry.isIntersecting && canvas.isConnected) queue.add(canvas);
            else queue.delete(canvas);
        }
        void thumbnails();
    }, { root, rootMargin: '160px 0px' });

    function unwatch(canvas: HTMLCanvasElement) {
        queue.delete(canvas);
        observer.unobserve(canvas);
    }

    async function thumbnails() {
        if (loading) return;
        loading = true;
        try {
            // A scroll or a search can replace the queue while a card is in
            // flight. Only that one job can hold up the next visible card.
            for (const canvas of queue) {
                const design = jobs.get(canvas)!;
                if (root && design.view) {
                    // A warm capture may finish entirely in microtasks, but
                    // the first sign shader can block for a full second in
                    // software. Let scrolling cancel jobs and delay starting
                    // new ones until the map finishes moving.
                    do {
                        await new Promise(resolve => requestAnimationFrame(resolve));
                    } while (queue.has(canvas) && busy?.());
                    if (!queue.has(canvas)) continue;
                }
                unwatch(canvas);
                if (!root) {
                    // Unlike the library cards, picker canvases persist across
                    // visits. Register them for retry if the worker restarts.
                    const { width, height } = canvas;
                    await drawSample(canvas, { design, width, wall: true, frame: { exact: { width, height } } });
                    continue;
                }
                const obsolete = () => !canvas.isConnected;
                const image = await raster(canvas, {
                    design, width: design.view ? 400 : 620, wall: true,
                    preview: 'wide', vectorProof: draftPreview,
                }, obsolete);
                if (obsolete()) continue;
                if (image) {
                    canvas.dataset.loaded = '';
                } else {
                    const empty = document.createElement('small');
                    empty.textContent = 'Preview unavailable';
                    canvas.replaceWith(empty);
                }
            }
        } finally {
            loading = false;
        }
    }

    return {
        watch(canvas: HTMLCanvasElement, design: Artwork) {
            jobs.set(canvas, design);
            observer.observe(canvas);
        },
        unwatch,
        clear() {
            queue.clear();
            observer.disconnect();
        },
    };
}
