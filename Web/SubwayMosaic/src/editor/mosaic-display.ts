import type { Painting } from '../rendering/paint.worker.ts';
import { draw } from '../rendering/painting.ts';

// The editor can fit four or five rendered pixels across one phone pixel.
// A single bilinear sample then misses entire joints. Filter to two samples
// per display pixel on each axis and let the browser do the final blend.
// Keep the native painting and its pick map together for zoom and brush work.
export function mosaicDisplay(canvas: HTMLCanvasElement, wall: HTMLElement, zoomed: () => boolean) {
    let frame: Painting | undefined;

    function fit(replace = false) {
        if (!frame) return;
        const rect = wall.getBoundingClientRect();
        const width = 2 * Math.round(rect.width * devicePixelRatio);
        const height = 2 * Math.round(rect.height * devicePixelRatio);
        const reduce = !zoomed() && width > 0 && height > 0 && width < frame.width && height < frame.height;
        if (!reduce) {
            if (replace || canvas.width !== frame.width || canvas.height !== frame.height) draw(canvas, frame);
            return;
        }
        if (!replace && canvas.width === width && canvas.height === height) return;

        const source = document.createElement('canvas');
        draw(source, frame);
        canvas.width = width;
        canvas.height = height;
        const context = canvas.getContext('2d')!;
        context.imageSmoothingQuality = 'high';
        context.drawImage(source, 0, 0, width, height);
        source.width = 0;
    }

    // Moving a window between displays can change its pixel density
    // without changing its CSS size. Reuse the accepted frame for both.
    function trackDensity() {
        matchMedia(`(resolution: ${devicePixelRatio}dppx)`).addEventListener('change', () => {
            fit();
            trackDensity();
        }, { once: true });
    }
    trackDensity();
    new ResizeObserver(() => fit()).observe(wall);

    return {
        show(image: Painting) {
            frame = image.pieces ? image : undefined;
            if (frame) fit(true);
            else draw(canvas, image);
        },
        // While a new layout renders, the previous image stays visible
        // and zoomable, but its cut numbers belong to the old design.
        discardPicks() {
            if (frame?.pieces) frame = { ...frame, pieces: undefined };
        },
        clear() { frame = undefined; },
        get current() { return frame; },
        fit: () => fit(),
    };
}
