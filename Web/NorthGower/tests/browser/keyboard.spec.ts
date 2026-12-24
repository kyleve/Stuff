import { expect, test, type Page } from '@playwright/test';
import { waitForDrive } from './start.ts';

function trackErrors(page: Page) {
    const errors: string[] = [];
    page.on('pageerror', error => errors.push(error.message));
    page.on('console', entry => {
        if (entry.type() === 'error') errors.push(entry.text());
    });
    return errors;
}

test('the static build drives, releases held controls on pause and recovers from context loss', async ({ page }) => {
    const errors = trackErrors(page);
    // Keep the paint sample and the initial H switch in daylight year-round.
    await page.clock.setFixedTime(new Date('2026-03-30T14:41:00Z'));
    await page.goto('/');
    const speed = async () => Number(await page.locator('#speed').textContent());
    const menu = page.getByRole('dialog');
    await waitForDrive(page);
    await expect(page.locator('#street')).toHaveText('Michelangelo Court');

    // Sample what the driver actually sees. SwiftShader can discard
    // the drawing buffer before a second canvas copies the WebGL frame.
    const paint = await page.evaluate(async source => {
        const image = new Image();
        image.src = source;
        await image.decode();
        const ctx = document.createElement('canvas').getContext('2d')!;
        ctx.drawImage(image, 0, 0, 100, 100);
        const pixels = ctx.getImageData(34, 50, 36, 27).data;
        let blue = 0;
        for (let i = 0; i < pixels.length; i += 4) {
            if (pixels[i + 2] > 126 && pixels[i + 1] > pixels[i] * 1.6 && pixels[i + 2] > pixels[i] * 2) blue++;
        }
        return blue;
    }, 'data:image/png;base64,' + (await page.screenshot()).toString('base64'));
    expect(paint).toBeGreaterThan(50);
    await page.keyboard.down('w');
    await expect.poll(speed).toBeGreaterThan(10);
    await page.keyboard.press('Escape');
    await expect(menu).toBeVisible();
    const paused = await speed();
    await page.getByRole('button', { name: 'Resume drive' }).click();
    // A stuck throttle can also drop the speed to zero by hitting a wall later.
    // Inspect the first change after resuming, while the key is still down.
    const changed = await page.waitForFunction(before => {
        const value = document.querySelector('#speed')!.textContent;
        return Number(value) !== before && value;
    }, paused);
    expect(Number(await changed.jsonValue())).toBeLessThan(paused);
    await page.keyboard.up('w');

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

    await page.locator('#view').evaluate((canvas: HTMLCanvasElement) => {
        canvas.getContext('webgl2')!.getExtension('WEBGL_lose_context')!.loseContext();
    });
    const retry = page.getByRole('button', { name: 'Try again' });
    await expect(retry).toBeVisible();
    await page.keyboard.press('m');
    await expect(menu).not.toBeVisible();
    await retry.click();
    await waitForDrive(page);
    expect(errors).toEqual([]);
});

test('the destination picker updates the street and panorama links after a jump', async ({ page }) => {
    const errors = trackErrors(page);
    await page.goto('/');
    await waitForDrive(page);
    const menu = page.getByRole('dialog');
    await page.keyboard.press('m');
    const destinations = page.getByLabel('Choose a destination');
    // The menu shortcut must not intercept native type-ahead in the picker.
    await destinations.press('m');
    await expect(menu).not.toBeVisible();
    // WebKit can deliver a final pointerleave after the dialog closes.
    await page.locator('#map').dispatchEvent('pointerleave');
    await expect(page.locator('#street')).toHaveText('Mulligan’s Grocery');
    await page.keyboard.press('m');
    await destinations.selectOption('Roger Stevens & Fourth Line');
    await expect(page.locator('#street')).toHaveText('Fourth Line Road');
    await page.keyboard.press('m');
    const link = page.getByRole('link', { name: /Street View/ });
    const panorama = new URL((await link.getAttribute('href'))!);
    expect(panorama.origin + panorama.pathname).toBe('https://www.google.com/maps/@');
    expect(panorama.searchParams.get('map_action')).toBe('pano');
    // The lights are southwest of the court. The car faces southeast here.
    const [lat, lon] = panorama.searchParams.get('viewpoint')!.split(',').map(Number);
    expect(lat).toBeCloseTo(45.13167, 4);
    expect(lon).toBeCloseTo(-75.71639, 4);
    expect(Number(panorama.searchParams.get('heading'))).toBeCloseTo(139, 0);
    await expect(link).toHaveAttribute('target', '_blank');
    const apple = page.getByRole('link', { name: /Look Around/ });
    const lookAround = new URL((await apple.getAttribute('href'))!);
    expect(lookAround.origin + lookAround.pathname).toBe('https://maps.apple.com/look-around');
    expect(lookAround.searchParams.get('coordinate')).toBe(panorama.searchParams.get('viewpoint'));
    await expect(apple).toHaveAttribute('rel', 'noopener noreferrer');
    await destinations.selectOption('North Gower/Marlborough Public School');
    await expect(page.locator('#street')).toHaveText('North Gower P.S.');
    await page.keyboard.press('m');
    await expect(apple).not.toHaveAttribute('href', lookAround.href);
    await destinations.selectOption('Alfred Taylor Recreation Centre');
    await expect(page.locator('#street')).toHaveText('Alfred Taylor Recreation Centre');
    // The smallest desktop widths with the keys visible have the least room.
    await page.setViewportSize({ width: 1052, height: 660 });
    const place = (await page.locator('#street').boundingBox())!;
    const keys = (await page.locator('#hints').boundingBox())!;
    expect(place.x + place.width).toBeLessThan(keys.x);
    await page.keyboard.press('m');
    await destinations.selectOption('Stevens Creek');
    await expect(page.locator('#street')).toHaveText('Stevens Creek');
    await page.keyboard.press('m');
    await destinations.selectOption('Russvern Drive');
    await expect(menu).not.toBeVisible();
    await expect(page.locator('#street')).toHaveText('Russvern Drive');
    await page.keyboard.press('r');
    await expect(page.locator('#street')).toHaveText('Michelangelo Court');
    expect(errors).toEqual([]);
});

test('wet pavement and Stevens Creek render without floating-point colour attachments', async ({ page }) => {
    const errors = trackErrors(page);
    // Mobile WebGL 2 contexts can expose float textures for sampling but
    // reject them as render targets for the car or water reflections.
    await page.addInitScript(() => {
        const gl = WebGL2RenderingContext.prototype;
        const get: (this: WebGL2RenderingContext, name: string) => unknown = Reflect.get(gl, 'getExtension');
        Object.defineProperty(gl, 'getExtension', {
            value(this: WebGL2RenderingContext, name: string) {
                if (name === 'EXT_color_buffer_float' || name === 'EXT_color_buffer_half_float') return null;
                return get.call(this, name);
            },
        });
    });
    const view = page.locator('#view');
    const error = () => view.evaluate((canvas: HTMLCanvasElement) => canvas.getContext('webgl2')!.getError());
    await page.goto('/');
    await waitForDrive(page);
    expect(await error()).toBe(0);
    await page.keyboard.press('t');
    await page.getByRole('radio', { name: 'Night' }).check();
    await page.getByRole('radio', { name: 'Rain', exact: true }).check();
    await page.keyboard.press('m');
    await page.getByLabel('Choose a destination').selectOption('Stevens Creek');
    await expect(page.locator('#street')).toHaveText('Stevens Creek');
    expect(await error()).toBe(0);
    await page.keyboard.press('t');
    await expect(page.getByRole('radio', { name: 'Rain', exact: true })).toBeChecked();
    await page.getByRole('radio', { name: 'After rain' }).check();
    await page.getByRole('radio', { name: 'Clear' }).check();
    await page.keyboard.press('t');
    await expect(page.getByRole('dialog')).toBeHidden();
    expect(await error()).toBe(0);
    expect(errors).toEqual([]);
});
