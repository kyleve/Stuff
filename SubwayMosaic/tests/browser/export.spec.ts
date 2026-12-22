import { readFile } from 'node:fs/promises';
import { expect, test, type Page } from '@playwright/test';
import { requireWebGL, webGLTimeout } from './webgl.ts';
import { interactionPreview } from './preview.ts';
import { editableLink } from '../../src/mosaic/links.ts';
import { initial } from '../../src/mosaic/design.ts';
import type { PaintRequest } from '../../src/rendering/paint.worker.ts';

async function openExport(page: Page, { hash = '', draft = false } = {}) {
    await page.goto('./' + hash);
    // Crop controls use the same tile cuts without the WebGL lighting pass.
    if (draft) await page.locator('#proof').evaluate(canvas => canvas.setAttribute('data-draft', ''));
    await page.getByRole('button', { name: 'Export', exact: true }).click();
    const sheet = page.getByRole('dialog', { name: 'Export mosaic' });
    await expect(sheet.locator('#proof')).toBeVisible({ timeout: webGLTimeout() });
    return sheet;
}

async function downloadFile(page: Page, format: 'PNG' | 'SVG' = 'PNG') {
    const pending = page.waitForEvent('download');
    await page.getByRole('button', { name: 'Download ' + format }).click();
    return readFile(await (await pending).path());
}

function recordPaints(page: Page) {
    return page.workers()[0].evaluateHandle(() => {
        const jobs: { width: number; draft: boolean }[] = [];
        self.addEventListener('message', ({ data }: MessageEvent<PaintRequest>) => {
            jobs.push({ width: data.width, draft: !!data.vectorProof });
        });
        return jobs;
    });
}

test.beforeEach(async ({ page }) => {
    await requireWebGL(page, 6);
    await interactionPreview(page);
});

test('changing the wall margin reframes the mosaic equally in the proof, PNG and SVG', async ({ page }) => {
    const sheet = await openExport(page, { draft: true });
    await sheet.getByLabel('1,024').check();
    const margin = sheet.getByRole('slider', { name: 'Wall margin' });
    const proof = sheet.locator('#proof');
    const paints = await recordPaints(page);
    await expect(margin).toHaveValue('1');
    await margin.fill('0');
    await expect(sheet.locator('#download')).toBeEnabled({ timeout: webGLTimeout() });
    expect(await paints.jsonValue()).toEqual([{ width: 1024, draft: true }]);
    const tight = Number(await proof.getAttribute('height'));
    await margin.fill('2.5');
    await margin.fill('6');
    await expect(sheet.locator('#download')).toBeEnabled({ timeout: webGLTimeout() });
    const loose = Number(await proof.getAttribute('height'));
    expect(loose).toBeGreaterThan(tight);
    // Turning off drafts doesn't change the pixels already on the canvas.
    await proof.evaluate(canvas => canvas.removeAttribute('data-draft'));
    const png = await downloadFile(page);
    expect([png.readUInt32BE(16), png.readUInt32BE(20)]).toEqual([1024, loose]);
    expect((await paints.jsonValue()).at(-1)).toEqual({ width: 1024, draft: false });

    await page.locator('#export-button').click();
    await sheet.getByLabel('SVG', { exact: true }).check();
    await expect(margin).toHaveValue('6');
    const svg = (await downloadFile(page, 'SVG')).toString();
    const [, , width, height] = svg.match(/viewBox="([^"]+)"/)![1].split(' ').map(Number);
    expect(height * 1024 / width).toBeCloseTo(loose, 0);
});

test('a 1024px PNG reuses the current proof and a larger PNG gets its own render', async ({ page }) => {
    const sheet = await openExport(page);
    await sheet.getByLabel('1,024').check();
    await sheet.getByLabel('Include surrounding wall').uncheck();
    await expect(sheet.locator('#download')).toBeEnabled({ timeout: webGLTimeout() });
    const paints = await recordPaints(page);
    const png = await downloadFile(page);
    expect(png.readUInt32BE(16)).toBe(1024);
    expect(await paints.jsonValue()).toEqual([]);

    await page.locator('#export-button').click();
    await sheet.getByLabel('2,048').check();
    const larger = await downloadFile(page);
    expect(larger.readUInt32BE(16)).toBe(2048);
    expect(await paints.jsonValue()).toEqual([{ width: 1024, draft: false }, { width: 2048, draft: false }]);
});

test('wallpaper enforces a wall, validates the pixel budget and exports the displayed dimensions', async ({ page }) => {
    const sheet = await openExport(page, { draft: true });
    const wall = sheet.getByLabel('Include surrounding wall');
    const detail = sheet.locator('#file-detail');
    const download = sheet.getByRole('button', { name: 'Download PNG' });
    await expect(detail).toContainText('4,096 ×');
    await wall.uncheck();
    await expect(sheet.getByRole('slider', { name: 'Wall margin', disabled: false })).toHaveCount(0);
    await sheet.getByLabel('Wallpaper', { exact: true }).check();
    await expect(wall).toBeChecked();
    await expect(wall).toBeDisabled();
    await sheet.getByLabel('2,048').check();
    await expect(detail).toHaveText('945 × 2,048 px', { timeout: webGLTimeout() });
    await sheet.locator('#expand-proof').click();
    const enlarged = page.getByRole('dialog', { name: 'Export preview' });
    await expect(enlarged).toBeVisible();
    expect(await enlarged.evaluate(el => el.scrollHeight - el.clientHeight)).toBe(0);
    await page.keyboard.press('Escape');
    await expect(enlarged).toBeHidden();
    await sheet.getByLabel('Custom', { exact: true }).check();
    const edge = sheet.getByLabel('Long edge in pixels');
    for (const bad of ['', '127', '256.5', '8192', '8193']) {
        await edge.fill(bad);
        await expect(download).toBeDisabled();
        await expect(sheet.locator('#size-error')).not.toBeEmpty();
    }
    await sheet.getByLabel('SVG', { exact: true }).check();
    await expect(edge).toBeHidden();
    await expect(sheet.getByRole('button', { name: 'Download SVG' })).toBeEnabled();
    await sheet.getByLabel('PNG', { exact: true }).check();
    await edge.fill('1300');
    await expect(detail).toHaveText('600 × 1,300 px', { timeout: webGLTimeout() });
    const bytes = await downloadFile(page);
    expect([bytes.readUInt32BE(16), bytes.readUInt32BE(20)]).toEqual([600, 1300]);
    await page.locator('#export-button').click();
    await sheet.getByLabel('Mosaic', { exact: true }).check();
    await expect(wall).not.toBeChecked();
    await expect(wall).toBeEnabled();
});

test('exact PNG dimensions reframe the proof and survive a switch back from SVG', async ({ page }) => {
    const sheet = await openExport(page, { draft: true });
    const proof = sheet.locator('#proof');
    const download = sheet.getByRole('button', { name: 'Download PNG' });
    await sheet.getByLabel('Custom', { exact: true }).check();
    await sheet.getByLabel('Exact dimensions').check();
    await expect(sheet.getByLabel('Long edge in pixels')).toBeHidden();
    const width = sheet.getByLabel('Width (px)');
    const height = sheet.getByLabel('Height (px)');
    for (const [w, h] of [['127', '128'], ['500', ''], ['8000', '4000'], ['128', '513'], ['1537', '128']]) {
        await width.fill(w);
        await height.fill(h);
        await expect(download).toBeDisabled();
        await expect(sheet.locator('#size-error')).not.toBeEmpty();
    }
    await width.fill('1170');
    await height.fill('2532');
    await expect(proof).toHaveAttribute('height', '1024', { timeout: webGLTimeout() });
    await sheet.getByLabel('SVG', { exact: true }).check();
    await expect(proof).toHaveAttribute('width', '1024', { timeout: webGLTimeout() });
    await sheet.getByLabel('PNG', { exact: true }).check();
    await sheet.getByLabel('Wallpaper', { exact: true }).check();
    await expect(sheet.locator('#file-detail')).toHaveText('1,170 × 2,532 px', { timeout: webGLTimeout() });
    await expect(proof).toHaveAttribute('width', '473', { timeout: webGLTimeout() });
    await expect(proof).toHaveAttribute('height', '1024', { timeout: webGLTimeout() });
    const bytes = await downloadFile(page);
    expect([bytes.readUInt32BE(16), bytes.readUInt32BE(20)]).toEqual([1170, 2532]);
});

test('wallpaper presets replace an exact crop and keep the rotated screen size when adding wall', async ({ page }) => {
    const sheet = await openExport(page, { draft: true });
    const proof = sheet.locator('#proof');
    const detail = sheet.locator('#file-detail');
    await sheet.getByLabel('Wallpaper', { exact: true }).check();
    await sheet.getByLabel('Custom', { exact: true }).check();
    await sheet.getByLabel('Long edge in pixels').fill('1024');
    await sheet.getByLabel('Exact dimensions').check();
    await sheet.getByLabel('Width (px)').fill('800');
    await sheet.getByLabel('Height (px)').fill('800');
    await expect(detail).toHaveText('800 × 800 px', { timeout: webGLTimeout() });
    await expect(sheet.locator('input[name=device]:checked')).toHaveCount(0);
    for (const [device, width, height] of [
        ['desktop', '1024', '576'], ['laptop', '1024', '640'], ['wide', '1024', '439'], ['ipad', '768', '1024'],
    ]) {
        await sheet.locator('input[name=device][value=' + device + ']').check();
        await expect(proof).toHaveAttribute('width', width, { timeout: webGLTimeout() });
        await expect(proof).toHaveAttribute('height', height, { timeout: webGLTimeout() });
    }
    // Render both sides of the margin comparison with the finished 3D scene.
    await proof.evaluate(canvas => canvas.removeAttribute('data-draft'));
    await sheet.locator('#rotate').click();
    await expect(detail).toHaveText('1,024 × 768 px', { timeout: webGLTimeout() });
    const expand = sheet.getByRole('button', { name: 'Enlarge preview' });
    await expand.hover();
    await expect(expand).toHaveCSS('background-color', 'rgba(0, 0, 0, 0)');
    await expand.click();
    const large = page.getByRole('dialog', { name: 'Export preview' });
    await expect(large.locator('canvas')).toHaveAttribute('width', '1024');
    await expect(large.locator('canvas')).toHaveAttribute('height', '768');
    expect((await large.locator('canvas').boundingBox())!.width).toBeGreaterThan((await proof.boundingBox())!.width);
    await large.getByRole('button', { name: 'Close preview' }).click();
    await expect(large).toBeHidden();
    await expect(sheet).toBeVisible();
    // Only the blue sign shrinks as the cream wall expands inside a fixed screen.
    const bluePixels = () => proof.evaluate((canvas: HTMLCanvasElement) => {
        const pixels = canvas.getContext('2d')!.getImageData(0, 0, canvas.width, canvas.height).data;
        let count = 0;
        for (let i = 0; i < pixels.length; i += 4) if (pixels[i + 2] - pixels[i] > 40) count++;
        return count;
    });
    const before = await bluePixels();
    await sheet.getByRole('slider', { name: 'Wall margin' }).fill('6');
    await expect(detail).toHaveText('1,024 × 768 px', { timeout: webGLTimeout() });
    await expect(sheet.locator('#download')).toBeEnabled({ timeout: webGLTimeout() });
    const after = await bluePixels();
    expect(after).toBeGreaterThan(0);
    expect(after).toBeLessThan(before);
    const png = await downloadFile(page);
    expect([png.readUInt32BE(16), png.readUInt32BE(20)]).toEqual([1024, 768]);
});

test('exact size starts from the chosen screen even before the preview has finished', async ({ page }) => {
    const sheet = await openExport(page, { draft: true });
    await sheet.getByLabel('Wallpaper', { exact: true }).check();
    await sheet.getByLabel('Custom', { exact: true }).check();
    await sheet.getByLabel('Long edge in pixels').fill('128');
    // A 128 × 72 desktop preset has a shorter side than exact sizes allow.
    // Make both changes in one event loop turn to keep the new proof pending.
    await sheet.evaluate((dialog) => {
        dialog.querySelector<HTMLInputElement>('input[value=desktop]')!.click();
        dialog.querySelector<HTMLInputElement>('#exact-size')!.click();
    });
    await expect(sheet.locator('#file-detail')).toHaveText('4,096 × 2,304 px', { timeout: webGLTimeout() });
    await sheet.locator('#rotate').click();
    await expect(sheet.locator('#file-detail')).toHaveText('2,304 × 4,096 px', { timeout: webGLTimeout() });
    await expect(sheet.getByLabel('Long edge in pixels')).toBeHidden();
    await sheet.locator('input[value=ipad]').check();
    await sheet.getByLabel('Long edge in pixels').fill('2048');
    await sheet.getByLabel('Exact dimensions').check();
    await expect(sheet.locator('#file-detail')).toHaveText('1,536 × 2,048 px', { timeout: webGLTimeout() });
});

test('a half-pixel wallpaper edge rounds consistently across margins', async ({ page }) => {
    const sheet = await openExport(page, { draft: true });
    await sheet.getByLabel('Wallpaper', { exact: true }).check();
    await sheet.locator('input[value=laptop]').check();
    await sheet.getByLabel('Custom', { exact: true }).check();
    await sheet.getByLabel('Long edge in pixels').fill('1028');
    await expect(sheet.locator('#file-detail')).toHaveText('1,028 × 643 px', { timeout: webGLTimeout() });
    await sheet.locator('#wall-margin').fill('0');
    await expect(sheet.locator('#file-detail')).toHaveText('1,028 × 643 px', { timeout: webGLTimeout() });
    const png = await downloadFile(page);
    expect([png.readUInt32BE(16), png.readUInt32BE(20)]).toEqual([1028, 643]);
});

test('an exported sign retains transparent space beside a separate arrow', async ({ page }) => {
    const design = { ...initial, directions: [{ text: 'EXIT', arrow: 'left' as const }] };
    const hash = new URL(editableLink(design, 'https://example.org/')).hash;
    const sheet = await openExport(page, { hash });
    await sheet.getByLabel('1,024').check();
    await sheet.getByLabel('Include surrounding wall').uncheck();
    const bytes = await downloadFile(page);
    const alpha = await page.evaluate(async (data) => {
        const image = new Image();
        image.src = 'data:image/png;base64,' + data;
        await image.decode();
        const canvas = document.createElement('canvas');
        canvas.width = image.width;
        canvas.height = image.height;
        const ctx = canvas.getContext('2d')!;
        ctx.drawImage(image, 0, 0);
        return [20, 512].map(x => ctx.getImageData(x, canvas.height - 30, 1, 1).data[3]);
    }, bytes.toString('base64'));
    expect(alpha).toEqual([0, 255]);
});

test('a slow native share needs a new tap and discards a prepared file when the size changes', async ({ page }) => {
    await page.addInitScript(() => {
        Object.defineProperties(navigator, {
            userActivation: { value: { isActive: false } },
            canShare: { value: (data: ShareData) => data.files?.[0].type === 'image/png' },
            share: { value: async (data: ShareData) => {
                const file = data.files![0];
                const width = new DataView(await file.arrayBuffer()).getUint32(16);
                document.body.dataset.shared = file.name + '/' + width;
            } },
        });
    });
    const sheet = await openExport(page);
    await sheet.getByLabel('1,024').check();
    const share = sheet.locator('#share-image');
    await share.click();
    await expect(share).toHaveText('Share now', { timeout: webGLTimeout() });
    await expect(page.locator('body')).not.toHaveAttribute('data-shared');
    await sheet.getByLabel('2,048').check();
    await expect(share).toHaveText('Share PNG', { timeout: webGLTimeout() });
    await share.click();
    await expect(share).toHaveText('Share now', { timeout: webGLTimeout() });
    await share.click();
    await expect(page.locator('body')).toHaveAttribute('data-shared', 'prince-st-dual.png/2048');
    await expect(sheet).toBeHidden();
});
