import { readFile } from 'node:fs/promises';
import { expect, test, type Page } from '@playwright/test';
import { webGLTimeout, prepareWebGL, requireWebGL } from './webgl.ts';
import { AxeBuilder } from '@axe-core/playwright';
import { draftExportProof, holdPreviewReply, interactionPreview, waitForPreview } from './preview.ts';
import { chooseDesign } from './navigation.ts';

async function ready(page: Page, timeout?: number) {
    await waitForPreview(page, timeout);
    await expect(page.getByRole('button', { name: 'Export', exact: true })).toBeEnabled();
}

test.beforeEach(async ({ page }, { tags }) => {
    if (tags.includes('@png')) await requireWebGL(page, 3);
    if (tags.includes('@finish')) {
        await prepareWebGL(page, 1);
    } else await interactionPreview(page);
    await page.goto('./');
    await ready(page, tags.includes('@finish') ? webGLTimeout() : undefined);
});

test('the icon and painting worker load under the editor path', async ({ page }) => {
    const directory = new URL('./', page.url());
    const icon = new URL('tile.svg', directory);
    await expect(page.locator('link[rel="icon"]')).toHaveJSProperty('href', icon.href);
    expect((await page.request.get(icon.href)).ok()).toBe(true);
    expect(page.workers()[0].url().startsWith(directory.href)).toBe(true);
    await expect(page.locator('#sign')).toHaveAttribute('width', '522');
});

test('quick edits, style, palette, weathering, zoom and reset', async ({ page }) => {
    const name = page.getByLabel('Station name');
    const sign = page.locator('#sign');
    const bounds = await sign.boundingBox();
    await name.fill('Astor');
    await name.fill('X');
    await name.fill('Washington Heights');
    await page.getByLabel('Early IRT', { exact: true }).check();
    await page.getByLabel('Russet').check();
    await page.getByLabel('Weathering', { exact: true }).fill('98');
    await ready(page);
    await expect(sign).toHaveAttribute('aria-label', '3D scene, WASHINGTON HEIGHTS in the Early IRT style');
    // WebKit scrolls to reach Weathering below the IRT frame menu.
    // Compare the preview at the same scroll position as the initial view.
    await page.evaluate(() => window.scrollTo(0, 0));
    expect(await sign.boundingBox()).toEqual(bounds);
    await expect(page.locator('#palette-name')).toHaveText('Russet');
    await expect(page.locator('#wear-value')).toHaveText('98%');
    const zoom = page.locator('#zoom');
    const icon = await zoom.boundingBox();
    expect(icon!.y).toBeGreaterThan(bounds!.y + bounds!.height * 0.66);
    await zoom.click();
    await expect(zoom).toHaveAttribute('aria-pressed', 'true');
    const before = await sign.boundingBox();
    await zoom.press('ArrowRight');
    expect((await sign.boundingBox())!.x).toBeLessThan(before!.x);
    await zoom.press('Escape');
    await page.getByLabel('IND', { exact: true }).check();
    await ready(page);
    await expect(sign).toHaveAttribute('aria-label', '3D scene, WASHINGTON HEIGHTS, IND · Name tablet');
    await page.getByRole('button', { name: 'Try another station' }).click();
    await expect(name).not.toHaveValue('Washington Heights');
    await page.getByRole('button', { name: 'Reset', exact: true }).click();
    await ready(page);
    await expect(sign).toHaveAttribute('aria-label', '3D scene, PRINCE ST in the Dual Contracts style');
    await expect(page.locator('#palette-name')).toHaveText('Cobalt');
    await expect(page.locator('#wear-value')).toHaveText('40%');
});

test('reset restores an unfinished mosaic, its panel and look until the next edit', async ({ page }) => {
    const reset = page.locator('#reset');
    const name = page.locator('#name');
    await page.getByRole('radio', { name: 'Realistic' }).check();
    await name.fill('MUSEUM 🗽');
    await page.locator('#materials-tab').click();
    await reset.click();
    await ready(page);
    await expect(reset).toHaveAccessibleName('Undo reset');
    await expect(page.getByRole('radio', { name: 'Illustration' })).toBeChecked();
    await reset.click();
    await expect(page.locator('#materials')).toBeVisible();
    await expect(page.getByRole('radio', { name: 'Realistic' })).toBeChecked();
    await expect(name).toHaveValue('MUSEUM 🗽');
    await expect(page.locator('#sign')).toBeHidden();
    await reset.click();
    await name.fill('Spring St');
    await expect(reset).toHaveAccessibleName('Reset');
    await ready(page);
});

test('resizing during the first render after blank input updates the crop', async ({ page }) => {
    await page.setViewportSize({ width: 1152, height: 750 });
    await page.locator('#name').fill('');
    await page.locator('#name').fill('TESTING');
    await page.setViewportSize({ width: 320, height: 640 });
    await expect.poll(() => page.locator('#sign').evaluate((canvas: HTMLCanvasElement) =>
        canvas.width / canvas.height)).toBeCloseTo(1.8, 2);
    await ready(page);
});

test('preview tools leave the artwork clear and follow the current draft', async ({ page }) => {
    await page.setViewportSize({ width: 320, height: 640 });
    await ready(page);
    const light = page.locator('#sign-lighting');
    await chooseDesign(page, 'station');
    await light.selectOption('sunset');
    await ready(page);
    const sign = await page.locator('#sign').boundingBox();
    const zoom = await page.locator('#zoom').boundingBox();
    expect(zoom!.y).toBeGreaterThanOrEqual(sign!.y + sign!.height - 1);
    expect(zoom!.x + zoom!.width).toBeLessThanOrEqual(320);
    await expect(page.locator('#mosaic-look')).toBeHidden();
    await page.locator('#flat-mode').check();
    await expect(light).toBeHidden();
    await page.locator('#reset').click();
    await page.getByRole('button', { name: 'Undo reset' }).click();
    await expect(page.locator('#flat-mode')).toBeChecked();
    await page.locator('#mode-3d').check();
    await expect(light).toHaveValue('sunset');
    await page.locator('#reset').click();
    await chooseDesign(page, 'bart');
    await expect(page.locator('#reset')).toHaveAccessibleName('Reset');
    await expect(light).toBeVisible();
    await ready(page);
});

test('invalid and blank input never exports an older design', async ({ page }) => {
    const name = page.getByLabel('Station name');
    for (const text of ['MUSEUM 🗽', ' ']) {
        await name.fill(text);
        await expect(page.locator('#sign')).toBeHidden();
        await expect(page.locator('#export-button')).toBeDisabled();
    }
    await name.fill('Grand St');
    await ready(page);
    await expect(page.locator('#sign')).toHaveAttribute('aria-label', '3D scene, GRAND ST in the Dual Contracts style');
});

// Hold the next request on the worker so the test controls the edit or
// cancellation that overtakes it, independent of rendering speed.
async function holdRender(page: Page) {
    return page.workers()[0].evaluateHandle(() => {
        let held: MessageEvent;
        const paint = self.onmessage;
        const started = new Promise<void>(resolve => {
            self.onmessage = event => {
                held = event;
                resolve();
            };
        });
        return {
            started,
            release() {
                self.onmessage = paint;
                self.dispatchEvent(held);
            },
        };
    });
}

test('Flat finishes before a pending mosaic and skips its superseded GPU capture', { tag: '@finish' }, async ({ page }) => {
    // Use one small, fully lit preview so its reply is the last one.
    expect(page.workers()).toHaveLength(1);
    const render = await holdRender(page);
    await page.evaluate(() => {
        // Releasing the worker only posts its reply. Observe delivery on
        // the page before checking that the old edit skipped the GPU.
        const send = Object.getOwnPropertyDescriptor(Worker.prototype, 'postMessage')!.value as typeof Worker.prototype.postMessage;
        Worker.prototype.postMessage = function (message: unknown, options) {
            Worker.prototype.postMessage = send;
            this.addEventListener('message', () => { document.body.dataset.replied = 'yes'; }, { once: true });
            send.call(this, message, Array.isArray(options) ? { transfer: options } : options);
        };
        const gl = WebGL2RenderingContext.prototype;
        const original = Object.getOwnPropertyDescriptor(gl, 'drawElements')!.value as typeof gl.drawElements;
        gl.drawElements = function (...args) {
            document.body.dataset.captured = 'yes';
            original.apply(this, args);
        };
    });
    await page.locator('#name').fill('Bowery');
    await render.evaluate(r => r.started);
    await chooseDesign(page, 'station');
    // The previous mosaic stays zoomable while the replacement is pending.
    // Its wall coordinates have no meaning on the station sign.
    await page.locator('#sign').click();
    await expect(page.locator('#zoom')).toHaveAttribute('aria-pressed', 'true');
    await page.locator('#flat-mode').check();
    await ready(page);
    await expect(page.locator('#zoom')).toHaveAttribute('aria-pressed', 'false');
    await render.evaluate(r => r.release());
    await expect(page.locator('body')).toHaveAttribute('data-replied', 'yes');
    await expect(page.locator('body')).not.toHaveAttribute('data-captured', 'yes');
    await expect(page.locator('#sign')).toHaveAttribute('aria-label', /^Entrance, /);
    await expect(page.locator('#flat-mode')).toBeChecked();
    await expect(page.locator('#notice')).toBeEmpty();
});

test('a failed first worker leaves the editor recoverable on the next edit', async ({ page }) => {
    const url = page.workers()[0].url();
    await page.route(url, route => route.fulfill({
        contentType: 'text/javascript',
        body: 'self.onmessage = () => { throw new Error("Simulated startup failure"); };',
    }), { times: 1 });
    await page.reload();
    await expect(page.locator('#message')).toContainText('Could not render');
    await expect(page.locator('#export-button')).toBeDisabled();
    await page.locator('#name').fill('Grand St');
    await ready(page);
    await expect(page.locator('#sign')).toHaveAttribute('aria-label', '3D scene, GRAND ST in the Dual Contracts style');
});

test('a failed draw clears zoom and lets the next edit replace the empty preview', async ({ page }) => {
    const sign = page.locator('#sign');
    const zoom = page.locator('#zoom');
    await zoom.click();
    await sign.evaluate((canvas: HTMLCanvasElement) => {
        const context = canvas.getContext('2d')!;
        const draw = context.drawImage.bind(context);
        context.drawImage = () => {
            context.drawImage = draw;
            throw new DOMException('Lost preview', 'InvalidStateError');
        };
    });
    await page.locator('#wear').fill('32');
    await expect(page.locator('#preview')).toHaveAttribute('aria-busy', 'false');
    await expect(sign).toBeHidden();
    await expect(zoom).toHaveAttribute('aria-pressed', 'false');
    await expect(page.locator('#message')).toContainText('Could not render');
    await page.locator('#name').fill('Grand St');
    await ready(page);
    await expect(sign).toHaveAttribute('aria-label', /^3D scene, GRAND ST /);
});

test('an unreadable reply clears the busy state and the next edit restores the missed wall sample', async ({ page }) => {
    const wall = await holdRender(page);
    const lose = await holdPreviewReply(page, 0);
    await page.locator('#name').fill('Grand St');
    // Keep just one thumbnail in the queue behind the held preview.
    // Both callers will lose their reply when this worker stops.
    await page.locator('#wall-search').evaluate((field: HTMLInputElement) => { field.value = 'Plain tile'; });
    await page.locator('#walls-tab').click();
    const sample = page.locator('canvas[data-wall=plain]');
    await sample.scrollIntoViewIfNeeded();
    await wall.evaluate(w => w.started);
    const opacity = () => sample.evaluate((canvas: HTMLCanvasElement) =>
        canvas.getContext('2d')!.getImageData(canvas.width / 2, canvas.height / 2, 1, 1).data[3]);
    expect(await lose()).toBe(1);
    await expect(page.locator('#message')).toContainText('Could not render');
    await expect(page.locator('#preview')).toHaveAttribute('aria-busy', 'false');
    expect(await opacity()).toBe(0);
    await page.locator('#design-tab').click();
    await page.locator('#name').fill('Bowery');
    await ready(page);
    await expect(page.locator('#sign')).toHaveAttribute('aria-label', /^3D scene, BOWERY /);
    await expect.poll(opacity).toBe(255);
});

test('closing Export before the worker responds skips PNG encoding', { tag: '@png' }, async ({ page }) => {
    await page.locator('#export-button').click();
    await expect(page.locator('#download')).toBeEnabled({ timeout: webGLTimeout() });
    const render = await holdRender(page);
    await page.evaluate(() => {
        HTMLCanvasElement.prototype.toBlob = callback => {
            document.body.dataset.encoded = 'yes';
            callback(null);
        };
    });
    await page.locator('#download').click();
    await render.evaluate(r => r.started);
    await page.getByRole('button', { name: 'Close export' }).click();
    await render.evaluate(r => r.release());
    // The same worker must return the export before it can finish this edit.
    await page.locator('#name').fill('Bowery');
    await ready(page);
    await expect(page.locator('body')).not.toHaveAttribute('data-encoded', 'yes');
});

test('a pending render preserves the last sign and clears on invalid input or completion', async ({ page }) => {
    // Even the 522px draft needs filtering in this narrow split view.
    await page.setViewportSize({ width: 280, height: 844 });
    const sign = page.locator('#sign');
    await expect.poll(() => sign.evaluate((canvas: HTMLCanvasElement) => canvas.width)).toBeLessThan(522);
    const pending = await holdRender(page);
    const name = page.getByLabel('Station name');
    const status = page.locator('#progress');
    const bounds = await sign.boundingBox();
    await page.emulateMedia({ reducedMotion: 'no-preference' });
    await name.fill('Broadway');
    await pending.evaluate(r => r.started);
    await expect(status).toHaveText('Updating mosaic…');
    await expect(status).toBeVisible();
    await sign.click();
    await expect(sign).toHaveAttribute('width', '522');
    await expect(page.locator('#export-button')).toBeDisabled();
    await expect(sign).toHaveAttribute('aria-label', '3D scene, PRINCE ST in the Dual Contracts style');
    expect(await status.evaluate((node) => getComputedStyle(node, '::before').animationName)).toBe('spin');
    await page.emulateMedia({ reducedMotion: 'reduce' });
    expect(await status.evaluate((node) => getComputedStyle(node, '::before').animationName)).toBe('none');
    // The old PRINCE ST tile is visible but cannot be painted onto BROADWAY.
    await page.locator('#materials-tab').click();
    await page.locator('#paint').check();
    await sign.click();
    await expect(page.locator('#undo')).toBeDisabled();
    await page.locator('#design-tab').click();
    await name.fill('Bowery');
    await expect(status).toBeVisible();
    await name.clear();
    await expect(status).toBeEmpty();
    await expect(page.locator('#message')).toHaveText('Type a name to begin');
    await name.fill('Prince');
    await expect(status).toBeVisible();
    await pending.evaluate(r => r.release());
    await ready(page);
    await expect(status).toBeEmpty();
    await expect(sign).toHaveAttribute('aria-label', '3D scene, PRINCE in the Dual Contracts style');
    expect(await sign.boundingBox()).toEqual(bounds);
});

test('PNG and SVG downloads reflect the current design and crop', { tag: '@png' }, async ({ page }) => {
    await page.getByLabel('Station name').fill('23rd St.');
    await page.getByLabel('IND', { exact: true }).check();
    await page.getByLabel('Marigold').check();
    await ready(page);
    for (const type of ['PNG', 'SVG']) {
        await page.locator('#export-button').click();
        await page.getByLabel(type, { exact: true }).check();
        await page.getByLabel('Include surrounding wall').setChecked(type === 'PNG');
        const pending = page.waitForEvent('download');
        await page.getByRole('button', { name: 'Download ' + type }).click();
        const download = await pending;
        expect(download.suggestedFilename()).toBe('23rd-st-ind.' + type.toLowerCase());
        const bytes = await readFile(await download.path());
        if (type === 'PNG') {
            expect(bytes.toString('ascii', 1, 4)).toBe('PNG');
            expect(bytes.readUInt32BE(16)).toBe(4096);
            expect(bytes.readUInt32BE(20)).toBeGreaterThan(1000);
        } else {
            const xml = bytes.toString();
            expect(xml).toContain('<title>23RD ST.</title>');
            expect(xml).toContain('<polygon');
            expect(xml).not.toContain('<image');
        }
    }
});

test('a canceled PNG cannot close a reopened export sheet', { tag: '@png' }, async ({ page }) => {
    // Control when encoding completes. A fast encoder could finish before
    // we reopen the dialog, or a slow one after the assertions have run.
    const encoder = await page.evaluateHandle(() => {
        let finish: BlobCallback;
        const ready = new Promise<void>((resolve) => {
            HTMLCanvasElement.prototype.toBlob = (callback) => {
                finish = callback;
                resolve();
            };
        });
        return { ready, release: () => finish(new Blob(['canceled'], { type: 'image/png' })) };
    });
    await page.locator('#export-button').click();
    await page.getByRole('button', { name: 'Download PNG' }).click();
    await encoder.evaluate((pending) => pending.ready);
    await expect(page.getByRole('button', { name: 'Preparing file…' })).toBeDisabled();
    await page.getByRole('button', { name: 'Close export' }).click();
    await page.locator('#export-button').click();
    await page.getByLabel('SVG', { exact: true }).check();
    await encoder.evaluate((pending) => pending.release());
    await expect(page.locator('#proof')).toBeVisible({ timeout: webGLTimeout() });
    await expect(page.getByRole('button', { name: 'Download SVG' })).toBeEnabled();
});

test('layout and accessible controls at narrow and wide sizes', async ({ page, browserName }) => {
    await draftExportProof(page);
    for (const width of [320, 371, 390, 451, 701, 768, 1024, 1280]) {
        await page.setViewportSize({ width, height: 800 });
        await ready(page);
        expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBeLessThanOrEqual(width);
        await expect.poll(() => page.locator('#sign').evaluate((canvas: HTMLCanvasElement) => {
            const box = canvas.getBoundingClientRect();
            return Math.abs(canvas.width / canvas.height - box.width / box.height);
        })).toBeLessThan(.015);
        await expect(page.locator('#switch-design')).toHaveAccessibleName('MTA Mosaic, change design');
        const title = page.getByRole('heading', { name: 'Station Type', exact: true });
        const discs = title.locator('.routes');
        expect((await title.boundingBox())!.height).toBeCloseTo((await discs.boundingBox())!.height, 0);
        if (width !== 390 && width !== 1280) continue;
        const shortcut = page.getByRole('navigation', { name: 'Design type' }).getByRole('button', { name: 'Mosaic', pressed: true });
        await expect(shortcut).toBeVisible({ visible: width === 1280 });
        await page.locator('#switch-design').press('Enter');
        await page.locator('#streets').press(browserName === 'webkit' ? 'Alt+Tab' : 'Tab');
        await expect(page.locator('#design-menu')).toBeHidden();
        await expect(width === 1280 ? shortcut : page.locator('#library-button')).toBeFocused();
        await page.locator('#switch-design').press('Enter');
        await page.locator('#name').focus();
        await expect(page.locator('#design-menu')).toBeHidden();
        await expect(page.locator('#name')).toBeFocused();
        // The last controls should be reachable without scrolling past the preview.
        await expect(page.locator('#wear')).toBeInViewport({ ratio: 1 });
        await page.locator('#materials-tab').click();
        await expect(page.locator('#clear-paint')).toBeInViewport({ ratio: 1 });
        await page.locator('#design-tab').click();
        for (const id of ['', 'switch-design', 'guide-button', 'export-button']) {
            if (id) await page.locator('#' + id).click();
            if (id === 'export-button') await expect(page.locator('#proof')).toBeVisible();
            const result = await new AxeBuilder({ page }).withTags(['wcag2a', 'wcag2aa', 'wcag21a', 'wcag21aa']).analyze();
            expect(result.violations.map((v) => [v.id, v.nodes.map((n) => n.target)])).toEqual([]);
            if (id) await page.keyboard.press('Escape');
        }
    }
});
