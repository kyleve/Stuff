import type { Framing } from '../rendering/paint.worker.ts';
import { raster, type RasterRequest } from '../rendering/painting.ts';
import { setupZoom, type FrameChange } from './zoom.ts';

// The editor can fit four or five rendered pixels across one phone pixel.
// A single bilinear sample then misses entire joints. Filter to two samples
// per display pixel on each axis and let the browser do the final blend.
// Keep the native painting and its pick map together for zoom and brush work.
export function mosaicDisplay(canvas: HTMLCanvasElement, wall: HTMLElement, paint: (x: number, y: number) => boolean) {
    let frame: { source: HTMLCanvasElement; tileMap: Framing['tileMap'] } | undefined;
    let pending: FrameChange | undefined;
    const zoom = setupZoom(canvas, wall, paint, () => fit());

    function draw(source: HTMLCanvasElement, width = source.width, height = source.height) {
        canvas.width = width;
        canvas.height = height;
        const context = canvas.getContext('2d')!;
        context.imageSmoothingQuality = 'high';
        context.drawImage(source, 0, 0, width, height);
    }

    function fit(replace = false) {
        if (!frame) return;
        const { source } = frame;
        const rect = wall.getBoundingClientRect();
        const width = 2 * Math.round(rect.width * devicePixelRatio);
        const height = 2 * Math.round(rect.height * devicePixelRatio);
        const reduce = !zoom.active && width > 0 && height > 0 && width < source.width && height < source.height;
        const w = reduce ? width : source.width;
        const h = reduce ? height : source.height;
        if (replace || canvas.width !== w || canvas.height !== h) draw(source, w, h);
    }

    function release() {
        if (frame) frame.source.width = 0;
        frame = undefined;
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
        async show(job: RasterRequest, obsolete: () => boolean) {
            // A Flat sign can overtake a mosaic. Keep each pending image
            // off screen until the current one is ready to replace it.
            const source = document.createElement('canvas');
            try {
                const image = await raster(source, job, obsolete);
                if (!image || obsolete()) return false;
                release();
                if (image.tileMap) frame = { source, tileMap: image.tileMap };
                zoom.reframe(image.tileMap, pending);
                pending = undefined;
                if (frame) fit(true);
                else draw(source);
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
