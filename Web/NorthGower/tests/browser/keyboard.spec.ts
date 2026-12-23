import { expect, test } from '@playwright/test';

test('the static build drives, releases held controls on pause and recovers from context loss', async ({ page }) => {
    const errors: string[] = [];
    page.on('pageerror', error => errors.push(error.message));
    await page.goto('/');
    const dashboard = page.locator('#dashboard');
    const speed = async () => Number(await page.locator('#speed').textContent());
    const menu = page.getByRole('dialog');
    await expect(dashboard).toBeVisible();
    await expect(page.locator('#street')).toHaveText('Michelangelo Court');
    await page.keyboard.down('w');
    await expect.poll(speed).toBeGreaterThan(10);
    await page.keyboard.press('Escape');
    await expect(menu).toBeVisible();
    const paused = await speed();
    await page.keyboard.up('w');
    await page.getByRole('button', { name: 'Resume drive' }).click();
    await expect.poll(speed).toBeLessThan(paused);

    await page.keyboard.down('ArrowDown');
    await expect(page.locator('#gear')).toHaveText('R');
    await page.keyboard.up('ArrowDown');
    await page.keyboard.down('Space');
    await expect(page.locator('#gear')).toHaveText('N');
    await page.keyboard.up('Space');
    await page.keyboard.press('c');
    await expect(page.locator('#toast')).toHaveText('Hood view');
    await page.keyboard.press('h');
    await expect(page.locator('#beams')).toBeVisible();
    await page.keyboard.press('m');
    await page.getByLabel('Start on a street').selectOption('Russvern Drive');
    await expect(menu).not.toBeVisible();
    await expect(page.locator('#street')).toHaveText('Russvern Drive');
    await page.keyboard.press('r');
    await expect(page.locator('#street')).toHaveText('Michelangelo Court');

    await page.locator('#view').evaluate((canvas: HTMLCanvasElement) => {
        canvas.getContext('webgl2')!.getExtension('WEBGL_lose_context')!.loseContext();
    });
    const retry = page.getByRole('button', { name: 'Try again' });
    await expect(retry).toBeVisible();
    await page.keyboard.press('m');
    await expect(menu).not.toBeVisible();
    await retry.click();
    await expect(dashboard).toBeVisible();
    expect(errors).toEqual([]);
});
