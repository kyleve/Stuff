import { readFile } from 'node:fs/promises';
import { expect, test, type Page } from '@playwright/test';
import { editableLink } from '../../src/links.ts';
import { initial } from '../../src/design.ts';

async function openExport(page: Page, hash = '') {
    await page.goto('./' + hash);
    await page.getByRole('button', { name: 'Export', exact: true }).click();
    const sheet = page.getByRole('dialog', { name: 'Export mosaic' });
    await expect(sheet.locator('#proof')).toBeVisible();
    return sheet;
}

async function downloadPng(page: Page) {
    const pending = page.waitForEvent('download');
    await page.getByRole('button', { name: 'Download PNG' }).click();
    return readFile(await (await pending).path());
}

test('wallpaper enforces a wall, validates the pixel budget and exports the displayed dimensions', async ({ page }) => {
    const sheet = await openExport(page);
    const wall = sheet.getByLabel('Include surrounding wall');
    const detail = sheet.locator('#file-detail');
    const download = sheet.getByRole('button', { name: 'Download PNG' });
    await expect(detail).toContainText('4,096 ×');
    await wall.uncheck();
    await sheet.getByLabel('Phone wallpaper').check();
    await expect(wall).toBeChecked();
    await expect(wall).toBeDisabled();
    await sheet.getByLabel('2,048').check();
    await expect(detail).toHaveText('945 × 2,048 px');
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
    await expect(detail).toHaveText('600 × 1,300 px');
    const bytes = await downloadPng(page);
    expect([bytes.readUInt32BE(16), bytes.readUInt32BE(20)]).toEqual([600, 1300]);
    await page.locator('#export-button').click();
    await sheet.getByLabel('Mosaic', { exact: true }).check();
    await expect(wall).not.toBeChecked();
    await expect(wall).toBeEnabled();
});

test('exact PNG dimensions reframe the proof and survive a switch back from SVG', async ({ page }) => {
    const sheet = await openExport(page);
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
    await expect(proof).toHaveAttribute('height', '1024');
    await sheet.getByLabel('SVG', { exact: true }).check();
    await expect(proof).toHaveAttribute('width', '1024');
    await sheet.getByLabel('PNG', { exact: true }).check();
    await sheet.getByLabel('Phone wallpaper').check();
    await expect(sheet.locator('#file-detail')).toHaveText('1,170 × 2,532 px');
    await expect(proof).toHaveAttribute('width', '473');
    await expect(proof).toHaveAttribute('height', '1024');
    const bytes = await downloadPng(page);
    expect([bytes.readUInt32BE(16), bytes.readUInt32BE(20)]).toEqual([1170, 2532]);
});

test('an exported sign retains transparent space beside a separate arrow', async ({ page }) => {
    const design = { ...initial, directions: [{ text: 'EXIT', arrow: 'left' as const }] };
    const hash = new URL(editableLink(design, 'https://example.org/')).hash;
    const sheet = await openExport(page, hash);
    await sheet.getByLabel('1,024').check();
    await sheet.getByLabel('Include surrounding wall').uncheck();
    const bytes = await downloadPng(page);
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
    await expect(share).toHaveText('Share now');
    await expect(page.locator('body')).not.toHaveAttribute('data-shared');
    await sheet.getByLabel('2,048').check();
    await expect(share).toHaveText('Share PNG');
    await share.click();
    await expect(share).toHaveText('Share now');
    await share.click();
    await expect(page.locator('body')).toHaveAttribute('data-shared', 'prince-st-dual.png/2048');
    await expect(sheet).toBeHidden();
});
