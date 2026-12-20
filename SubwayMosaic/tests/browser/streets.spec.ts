import { readFile } from 'node:fs/promises';
import { expect, test } from '@playwright/test';
import { waitForPreview } from './preview.ts';

test('Streets and Transit keep unfinished drafts and share the full-window selector', async ({ page }) => {
    await page.goto('./');
    await page.locator('[data-agency=muni]').click();
    await page.locator('#bay-name').fill('Civic Center');
    await page.getByRole('button', { name: 'Streets', exact: true }).click();
    await waitForPreview(page);
    await expect(page.locator('#street-name')).toHaveValue('Scott');
    await page.locator('#street-name').fill('');
    await expect(page.locator('#export-button')).toBeDisabled();
    await page.locator('#transit').click();
    await expect(page.locator('#bay-name')).toHaveValue('Civic Center');
    await page.locator('#streets').click();
    await expect(page.locator('#street-name')).toHaveValue('');
    await page.locator('#street-name').fill('Sutter');
    await page.locator('#street-block').clear();
    await expect(page.locator('#street-arrow')).toBeDisabled();
    await page.locator('#reset').click();
    await expect(page.locator('#street-name')).toHaveValue('Scott');
    await page.locator('#reset').click();
    await expect(page.locator('#street-name')).toHaveValue('Sutter');
    await page.locator('#fullscreen').click();
    await page.locator('#quick-family').selectOption('metro');
    await expect(page.locator('#bay-name')).toHaveValue('Civic Center');
    await page.locator('#quick-family').selectOption('street');
    await expect(page.locator('#street-name')).toHaveValue('Sutter');
    await expect(page.locator('#street-block')).toHaveValue('');
    await page.keyboard.press('Escape');
    await expect(page.locator('#streets')).toHaveAttribute('aria-pressed', 'true');
});

test('street library examples, editable links and vector exports use the same plates', async ({ page }) => {
    await page.goto('./');
    await page.locator('#streets').click();
    await page.getByRole('button', { name: 'Street library', exact: true }).click();
    await page.locator('#library-family').selectOption('sf');
    await expect(page.locator('#library-title')).toHaveText('Street library');
    await page.getByRole('button', { name: /^Use O’Farrell/ }).click();
    await page.locator('#street-arrow').selectOption('left');
    await page.evaluate(() => {
        Object.defineProperty(navigator, 'clipboard', {
            value: { writeText: (url: string) => { document.body.dataset.link = url; } },
        });
    });
    await page.locator('#copy-link').click();
    const link = (await page.locator('body').getAttribute('data-link'))!;
    await page.goto('about:blank');
    await page.goto(link);
    await waitForPreview(page);
    await expect(page.locator('#street-name')).toHaveValue('O’Farrell');
    await expect(page.locator('#street-block')).toHaveValue('2000');
    await expect(page.locator('#street-arrow')).toHaveValue('left');
    await page.locator('#export-button').click();
    await page.locator('input[value=svg]').check();
    const pending = page.waitForEvent('download');
    await page.locator('#download').click();
    const svg = await readFile(await (await pending).path(), 'utf8');
    expect(svg).toContain('<path');
    expect(svg).not.toMatch(/<image|<text/);
});

test('a failed street image can be retried with the next edit', async ({ page }) => {
    await page.goto('./');
    await waitForPreview(page);
    await page.evaluate(() => {
        const prototype = HTMLImageElement.prototype;
        const original = Object.getOwnPropertyDescriptor(prototype, 'decode')!;
        prototype.decode = () => {
            Object.defineProperty(prototype, 'decode', original);
            return Promise.reject(new Error('Simulated decode failure'));
        };
    });
    await page.locator('#streets').click();
    await expect(page.getByText('Could not render this design. Edit it to try again.')).toBeVisible();
    await page.locator('#street-name').fill('Pine');
    await expect(page.locator('#export-button')).toBeEnabled();
});
