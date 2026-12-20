import { expect, test, type Page } from '@playwright/test';
import { interactionPreview, waitForPreview } from './preview.ts';

function pixels(page: Page, selector = '#sign') {
    return page.locator(selector).evaluate((canvas: HTMLCanvasElement) => {
        const data = canvas.getContext('2d')!.getImageData(0, 0, canvas.width, canvas.height).data;
        let total = 0;
        for (let i = 0; i < data.length; i += 32) total += data[i] + data[i + 1] + data[i + 2];
        return total;
    });
}

test.beforeEach(async ({ context }) => {
    await interactionPreview(context, { finish: true });
});

test('the selected environment follows each draft and SVG previews omit photographic effects', async ({ page }) => {
    await page.goto('./');
    const light = page.locator('#sign-lighting');
    await waitForPreview(page);
    await page.locator('#materials-tab').click();
    const station = await pixels(page);
    await page.locator('#tile-lighting').selectOption('night');
    await waitForPreview(page);
    expect(await pixels(page)).toBeLessThan(station);
    await page.locator('[data-agency=muni]').click();
    await page.locator('[data-family=lrv]').click();
    await page.locator('[data-vehicle=breda]').click();
    await waitForPreview(page);
    const results = new Set<number>();
    for (const id of ['station', 'sunset', 'night', 'studio', 'daylight']) {
        await light.selectOption(id);
        await waitForPreview(page);
        results.add(await pixels(page));
    }
    expect(results.size).toBe(5);
    await page.locator('#bay-name').fill('Sunset');
    await page.locator('[data-agency=mta]').click();
    await waitForPreview(page);
    await expect(page.locator('#tile-lighting')).toHaveValue('night');
    await page.locator('[data-agency=muni]').click();
    await waitForPreview(page);
    await expect(light).toHaveValue('daylight');
    await page.locator('#export-button').click();
    const proof = async () => {
        await expect(page.locator('#download')).toBeEnabled();
        return pixels(page, '#proof');
    };
    const png = await proof();
    await page.locator('input[value=svg]').check();
    expect(await proof()).not.toBe(png);
    await page.locator('#png').check();
    expect(await proof()).toBe(png);
});
