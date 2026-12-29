import type { Framing } from '../rendering/paint.worker.ts';
import { raster, type RasterRequest } from '../rendering/painting.ts';
import { setupZoom, type FrameChange } from './zoom.ts';

// The editor can fit four or five rendered pixels across one phone pixel.
// A single bilinear sample then misses entire joints. Filter to two samples
// per display pixel on each axis and let the browser do the final blend.
// Keep the native painting and its pick map together for zoom and brush work.
export function mosaicDisplay(
    canvas: HTMLCanvasElement, wall: HTMLElement, paint: (x: number, y: number) => boolean, unavailable: () => void,
) {
    let frame: { source: HTMLCanvasElement; tileMap: Framing['tileMap'] } | undefined;
    let pending: FrameChange | undefined;
    const zoom = setupZoom(canvas, wall, paint, refit);

    function draw(source: HTMLCanvasElement, width = source.width, height = source.height) {
        try {
            canvas.width = width;
            canvas.height = height;
            const context = canvas.getContext('2d');
            if (!context) return false;
            context.imageSmoothingQuality = 'high';
            context.drawImage(source, 0, 0, width, height);
            return true;
        } catch (error) {
            console.error(error);
            return false;
        }
    }

    function fit(source: HTMLCanvasElement, replace = false) {
        const rect = wall.getBoundingClientRect();
        const width = 2 * Math.round(rect.width * devicePixelRatio);
        const height = 2 * Math.round(rect.height * devicePixelRatio);
        const reduce = !zoom.active && width > 0 && height > 0 && width < source.width && height < source.height;
        const w = reduce ? width : source.width;
        const h = reduce ? height : source.height;
        if (!replace && canvas.width === w && canvas.height === h) return true;
        return draw(source, w, h);
    }

    function refit() {
        if (frame && !fit(frame.source)) unavailable();
    }

    function release() {
        if (frame) frame.source.width = 0;
        frame = undefined;
    }

    // Moving a window between displays can change its pixel density
    // without changing its CSS size. Reuse the accepted frame for both.
    function trackDensity() {
        matchMedia(`(resolution: ${devicePixelRatio}dppx)`).addEventListener('change', () => {
            refit();
            trackDensity();
        }, { once: true });
    }
    trackDensity();
    new ResizeObserver(refit).observe(wall);

    return {
        async show(job: RasterRequest, obsolete: () => boolean) {
            // A Flat sign can overtake a mosaic. Keep each pending image
            // off screen until the current one is ready to replace it.
            const source = document.createElement('canvas');
            try {
                const image = await raster(source, job, obsolete);
                if (!image || obsolete()) return false;
                release();
                zoom.reframe(image.tileMap, pending);
                pending = undefined;
                if (!image.tileMap) return draw(source);
                // A visible canvas can fail even after the offscreen render
                // succeeded. Only accept brush targets for a displayed image.
                if (!fit(source, true)) return false;
                frame = { source, tileMap: image.tileMap };
                return true;
            } finally {
                if (frame?.source !== source) source.width = 0;
            }
        },
        // Keep the old image zoomable, but drop its native pick buffer.
        // A resize while a new layout renders must still reset the old focus.
        invalidate(change: FrameChange) {
            if (frame) frame.tileMap = undefined;
            if (pending !== 'layout') pending = change;
        },
        clear() {
            release();
            pending = undefined;
            zoom.reframe(undefined, 'layout');
        },
        tileAt(x: number, y: number) {
            if (!frame?.tileMap || x < 0 || x >= 1 || y < 0 || y >= 1) return;
            let col = Math.floor(x * frame.source.width);
            const row = Math.floor(y * frame.source.height);
            // Use the same integer widths as the camera. The last
            // column can have an extra pixel on an odd-sized canvas.
            for (const { width, ids } of frame.tileMap.columns) {
                if (col < width) return { id: ids[row * width + col], paintRanges: frame.tileMap.paintRanges };
                col -= width;
            }
        },
    };
}
