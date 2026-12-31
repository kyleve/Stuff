import { expect, type Page } from '@playwright/test';

// Software renderers compile street and car lighting on the CPU. Give that
// first WebGL frame its own budget and keep interaction timeouts short.
export async function waitForDrive(page: Page) {
    await expect(page.locator('#dashboard')).toBeVisible({ timeout: 45000 });
}

// Count actual one-shot starts. A successful decode or a lit speaker icon
// alone can't tell us if the first requested strike reached the audio graph.
export async function countBells(page: Page) {
    await page.addInitScript(() => {
        let bells = 0;
        const start: AudioBufferSourceNode['start'] = Reflect.get(AudioBufferSourceNode.prototype, 'start');
        AudioBufferSourceNode.prototype.start = function (this: AudioBufferSourceNode, ...args: Parameters<typeof start>) {
            if (!this.loop) document.body.dataset.bells = String(++bells);
            start.apply(this, args);
        };
    });
}

export function trackErrors(page: Page) {
    const errors: string[] = [];
    page.on('pageerror', error => errors.push(error.message));
    page.on('console', entry => {
        // Three only warns when the ground material runs out of texture
        // units. Some drivers can still draw that frame without a GL error.
        if (entry.type() === 'error' || entry.text().includes('WebGLTextures: Trying to use')) errors.push(entry.text());
    });
    return errors;
}

// Inspect the composited view. The browser can discard the WebGL buffer
// as soon as the driver sees it, before a second canvas can copy it.
export async function viewPixels(page: Page, [x, y, w, h] = [0, 0, 100, 100]) {
    const png = await page.locator('#view').screenshot();
    const source = 'data:image/png;base64,' + png.toString('base64');
    return page.evaluate(async ({ source, x, y, w, h }) => {
        const image = new Image();
        image.src = source;
        await image.decode();
        const ctx = document.createElement('canvas').getContext('2d')!;
        ctx.drawImage(image, 0, 0, 100, 100);
        return Array.from(ctx.getImageData(x, y, w, h).data);
    }, { source, x, y, w, h });
}
