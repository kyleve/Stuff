import { expect, test, type Page } from '@playwright/test';
import { interactionPreview, waitForPreview } from './preview.ts';
import { chooseDesign } from './navigation.ts';

async function framed(page: Page) {
    const sign = page.locator('#sign');
    await waitForPreview(page);
    await expect.poll(() => sign.evaluate((canvas: HTMLCanvasElement) => {
        const { width, height } = canvas.getBoundingClientRect();
        return Math.abs(canvas.width * height / (canvas.height * width) - 1);
    })).toBeLessThan(0.01);
    await expect(page.locator('#export-button')).toBeEnabled();
}

test.beforeEach(async ({ context }) => {
    // In landscape the floating controls leave a shallow strip for the
    // design. Keep the short side above the 128px minimum for exact crops.
    await interactionPreview(context, { width: 1024 });
});

test('full screen fills the tab and preserves the draft without changing browser mode', async ({ page }) => {
    await page.goto('./');
    await framed(page);
    // A browser can reject fullscreen requests. Catch the attempt even
    // when a headless browser would leave the viewport unchanged.
    const calls = await page.evaluateHandle(() => {
        const events: string[] = [];
        Object.defineProperty(document, 'fullscreenEnabled', { value: true });
        Element.prototype.requestFullscreen = () => {
            events.push('enter');
            return Promise.resolve();
        };
        document.exitFullscreen = () => {
            events.push('exit');
            return Promise.resolve();
        };
        return events;
    });
    const button = page.getByRole('button', { name: 'Full screen', exact: true });
    await button.click();
    await expect(page.locator('#exit-fullscreen')).toBeVisible();
    await framed(page);
    const panel = page.locator('#editor-panel');
    const initial = (await page.locator('#wall').boundingBox())!;
    const dock = (await panel.boundingBox())!;
    expect(initial.width).toBeCloseTo(page.viewportSize()!.width, 0);
    expect(initial.y + initial.height).toBeLessThan(dock.y);
    expect(dock.x).toBeGreaterThan(0);
    expect(dock.y + dock.height).toBeLessThan(page.viewportSize()!.height);
    await page.locator('#name').fill('FULTON ST');
    await framed(page);
    await page.locator('#materials-tab').click();
    await page.locator('#paint').check();
    await page.locator('#sign').click();
    await expect(page.locator('#undo')).toBeEnabled();
    await page.getByRole('radio', { name: 'Realistic' }).check();
    await framed(page);
    await expect(page.locator('#paint')).toBeChecked();
    await expect(page.locator('#undo')).toBeEnabled();
    await page.getByRole('button', { name: 'Hide controls' }).click();
    await expect(panel).toBeHidden();
    await expect(page.locator('#sign')).toHaveCSS('cursor', 'zoom-in');
    await framed(page);
    const wall = (await page.locator('#wall').boundingBox())!;
    expect(wall.height).toBeGreaterThan(initial.height);
    // Tapping the artwork keeps that point under the finger. Only the
    // toolbar button should jump to the primary name.
    const x = Math.round(wall.x + wall.width * .75);
    const y = Math.round(wall.y + wall.height * .4);
    await page.mouse.click(x, y);
    await expect(page.locator('#zoom')).toHaveAttribute('aria-pressed', 'true');
    const detail = (await page.locator('#sign').boundingBox())!;
    expect(Math.abs(detail.x + (x - wall.x) * detail.width / wall.width - x)).toBeLessThan(2);
    expect(Math.abs(detail.y + (y - wall.y) * detail.height / wall.height - y)).toBeLessThan(2);
    await page.locator('#zoom').click();
    await page.getByRole('button', { name: 'Show controls' }).click();
    await framed(page);
    await expect(page.locator('#paint')).toBeChecked();
    await page.locator('#exit-fullscreen').click();
    await framed(page);
    expect(await calls.jsonValue()).toEqual([]);
    await expect(button).toBeFocused();
    await expect(page.locator('#name')).toHaveValue('FULTON ST');
    await expect(page.getByRole('radio', { name: 'Realistic' })).toBeChecked();
    await expect(page.locator('#undo')).toBeEnabled();
});

test('the focused field stays visible when the software keyboard reduces the viewport', async ({ page }) => {
    await page.goto('./');
    await framed(page);
    await page.locator('#fullscreen').click();
    await page.locator('#walls-tab').click();
    const search = page.locator('#wall-search');
    await search.focus();
    // Desktop automation does not display a software keyboard. Reduce only
    // the visual viewport to exercise the same resize path as a phone.
    for (const height of [390, 180]) {
        await page.evaluate(size => {
            Object.defineProperty(window.visualViewport, 'height', { value: size, configurable: true });
            window.visualViewport!.dispatchEvent(new Event('resize'));
        }, height);
        await expect.poll(() => search.evaluate((field, limit) => {
            const bounds = field.getBoundingClientRect();
            const panel = document.getElementById('fields')!.getBoundingClientRect();
            return bounds.top >= panel.top && bounds.bottom <= panel.bottom && panel.bottom <= limit;
        }, height)).toBe(true);
        await expect(page.locator('#exit-fullscreen')).toBeInViewport();
    }
});

test('the expanded editor keeps dialogs, invalid edits and other agencies usable', async ({ page }) => {
    await page.goto('./');
    await framed(page);
    await page.setViewportSize({ width: 320, height: 568 });
    await page.locator('#name').fill('');
    await page.locator('#fullscreen').click();
    await expect(page.locator('#sign')).toBeHidden();
    await page.locator('#name').fill('14 ST');
    await framed(page);
    await page.locator('#library-button').click();
    await expect(page.getByRole('dialog')).toBeVisible();
    await page.keyboard.press('Escape');
    await expect(page.getByRole('dialog')).toHaveCount(0);
    await page.locator('#switch-design').click();
    await page.keyboard.press('Escape');
    await expect(page.locator('#design-menu')).toBeHidden();
    await expect(page.locator('#exit-fullscreen')).toBeVisible();
    await chooseDesign(page, 'metro');
    await expect(page.locator('#bay-name')).toHaveValue('14 ST');
    await page.locator('#bay-name').fill('Powell');
    await chooseDesign(page, 'mosaic');
    const stationName = page.getByRole('textbox', { name: 'Station name', exact: true });
    await expect(stationName).toHaveValue('14 ST');
    await chooseDesign(page, 'station');
    const strip = await page.locator('.view-bar').boundingBox();
    expect(strip!.x + strip!.width).toBeLessThan(320);
    await page.locator('#flat-mode').check();
    await framed(page);
    await page.locator('#export-button').click();
    await expect(page.getByRole('dialog')).toBeVisible();
    await page.keyboard.press('Escape');
    await chooseDesign(page, 'lrv');
    await expect(page.locator('#vehicles')).toBeVisible();
    await chooseDesign(page, 'bartArrivals');
    await page.setViewportSize({ width: 844, height: 390 });
    await framed(page);
    await page.keyboard.press('Escape');
    await framed(page);
    await expect(page.locator('#design-menu [data-family="bartArrivals"]')).toHaveAttribute('aria-pressed', 'true');
    await chooseDesign(page, 'mta');
    await chooseDesign(page, 'mosaic');
    await expect(stationName).toHaveValue('14 ST');
});
