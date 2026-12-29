import { readFile } from 'node:fs/promises';
import { expect, test, type Page } from '@playwright/test';
import { disableWebGL, holdPreviewReply, waitForPreview } from './preview.ts';
import { webGLTimeout, prepareWebGL } from './webgl.ts';

const link = './#v=3&style=bart-lightbox&name=Powell&line=&detail=&option=Elevator+left&wear=0.1';

test.beforeEach(async ({ page }, { tags }) => {
    if (tags.includes('@fallback')) return disableWebGL(page);
    test.slow();
    // The LED test alone needs two previews, two proofs with the
    // surrounding canopy and a third proof of the isolated display.
    await prepareWebGL(page, tags.includes('@draft') ? 1 : 5);
});

async function ready(page: Page) {
    const timeout = test.info().tags.includes('@fallback') ? 20_000 : webGLTimeout(20_000);
    await waitForPreview(page, timeout);
    await expect(page.locator('#export-button')).toBeEnabled({ timeout });
}

async function download(page: Page) {
    const pending = page.waitForEvent('download');
    await page.locator('#download').click();
    return readFile(await (await pending).path());
}

test('a legacy lightbox opens in 3D and exports as a flat SVG or transparent scene', async ({ page }) => {
    const files: string[] = [];
    page.on('request', request => {
        if (/lightbox-camera|\/three[._/]/.test(request.url())) files.push(request.url());
    });
    await page.goto(link);
    await ready(page);
    const model = page.locator('#mode-3d');
    await expect(page.locator('#sign-mode')).toBeHidden();
    expect(files.length).toBeGreaterThan(0);
    await expect(page.locator('#sign')).toHaveAttribute('aria-label', /3D close-up.*Powell/);
    await expect(model).toBeChecked();
    const name = page.locator('#bay-name');
    await name.clear();
    await page.locator('#sign-lighting').selectOption('night');
    await name.fill('Rockridge');
    await ready(page);
    await expect(page.locator('#sign')).toHaveAttribute('aria-label', /3D close-up.*Rockridge/);
    await expect(model).toBeChecked();
    await page.locator('#export-button').click();
    await page.locator('#include-wall').uncheck();
    await expect(page.locator('#download')).toBeEnabled({ timeout: webGLTimeout(15_000) });
    const alpha = await page.locator('#proof').evaluate((c: HTMLCanvasElement) => {
        const context = c.getContext('2d')!;
        return [0, c.height / 2, c.height - 1].map(y => context.getImageData(c.width / 2, y, 1, 1).data[3]);
    });
    expect(alpha).toEqual([0, 255, 0]);
    const bytes = await download(page);
    expect([bytes.readUInt32BE(16), bytes.readUInt32BE(20)]).toEqual([4096, 1078]);
    await page.locator('#export-button').click();
    await page.locator('input[value=svg]').check();
    await expect(page.locator('#vector-detail')).toContainText('front view with outlined lettering');
    const svg = (await download(page)).toString();
    expect(svg).toContain('<title>Rockridge</title><path ');
    expect(svg).not.toContain('<text ');
    expect(svg).not.toContain('<image');
    await page.locator('#bay-style').selectOption('bart-classic');
    await ready(page);
    await expect(model).toBeChecked();
    await expect(page.locator('#sign')).toHaveAttribute('aria-label', /Original suspended sign/);
});

test('the 3D proof reserves clock space before rounding and fills the widest supported crop', async ({ page }) => {
    await page.goto(link + '&view=3d');
    await ready(page);
    await expect(page.locator('#mode-3d')).toBeChecked();
    await page.locator('#export-button').click();
    await page.locator('#wallpaper').check();
    await page.getByLabel('Custom', { exact: true }).check();
    await page.getByLabel('Exact dimensions').check();
    const proof = page.locator('#proof');
    const width = page.locator('#export-width');
    const height = page.locator('#export-height');
    await expect(height).toHaveValue('4096');
    await width.fill('4095');
    await expect(page.locator('#download')).toBeEnabled({ timeout: webGLTimeout(15_000) });
    // The white diffuser should be centered near 57% even when the proof
    // rounds to a square. The clock would otherwise push it down on export.
    const center = await proof.evaluate((c: HTMLCanvasElement) => {
        const data = c.getContext('2d')!.getImageData(c.width / 2, 0, 1, c.height).data;
        const lit = Array.from({ length: c.height }, (_, y) => y).filter(y => data[4 * y + 2] > 205);
        return (lit[0] + lit[lit.length - 1]) / (2 * c.height);
    });
    expect(center).toBeGreaterThan(.54);
    expect(center).toBeLessThan(.60);
    // Leave the width blank until the new crop is complete so changing
    // the margin and height doesn't render two unused 3D proofs.
    await width.clear();
    await page.locator('#wall-margin').fill('6');
    await height.fill('256');
    await width.fill('3072');
    await expect(page.locator('#download')).toBeEnabled({ timeout: webGLTimeout(15_000) });
    const colors = await proof.evaluate((c: HTMLCanvasElement) => {
        const data = c.getContext('2d')!.getImageData(c.width - 64, c.height - 10, 64, 10).data;
        return new Set(new Uint32Array(data.buffer)).size;
    });
    expect(colors).toBeGreaterThan(5);
});

test('without WebGL a 3D link keeps its edits and exports only SVG', { tag: '@fallback' }, async ({ page }) => {
    await page.addInitScript(() => {
        Object.defineProperty(navigator, 'clipboard', { value: undefined });
    });
    await page.goto(link + '&view=3d&env=sunset');
    await ready(page);
    await expect(page.locator('#message')).toContainText('WebGL 2');
    await expect(page.locator('#progress')).toBeEmpty();
    await expect(page.locator('#sign')).toBeHidden();
    await expect(page.locator('#zoom')).toBeDisabled();
    await expect(page.locator('#sign-lighting')).toHaveValue('sunset');
    await page.locator('#bay-name').fill('Market');
    await ready(page);
    await page.locator('#copy-link').click();
    const url = await page.locator('#manual-link').inputValue();
    expect(url).toContain('name=Market');
    expect(url).toContain('view=3d');
    expect(url).toContain('env=sunset');
    await page.keyboard.press('Escape');

    await page.locator('#export-button').click();
    await expect(page.locator('#png')).toBeDisabled();
    await expect(page.locator('#svg')).toBeChecked();
    await expect(page.locator('#vector-detail')).toHaveText(/outlined lettering.*WebGL 2/);
    expect((await download(page)).toString()).toContain('<title>Market</title><path ');
    await page.locator('#library-button').click();
    await expect(page.locator('.station-choice small').first()).toHaveText('Preview unavailable');
});

test('without WebGL mosaics show an error but export SVG and Flat signs export PNG', { tag: '@fallback' }, async ({ page }) => {
    await page.goto('./');
    await ready(page);
    await expect(page.locator('#message')).toContainText('WebGL 2');
    await expect(page.locator('#sign')).toBeHidden();
    await page.locator('#export-button').click();
    await expect(page.locator('#png')).toBeDisabled();
    expect((await download(page)).toString()).toContain('<title>PRINCE ST</title>');

    await page.locator('[data-family=station]').click();
    await expect(page.locator('#message')).toContainText('Switch to Flat');
    await page.locator('#flat-mode').check();
    await ready(page);
    await expect(page.locator('#sign')).toBeVisible();
    await expect(page.locator('#message')).toBeEmpty();
    await page.locator('#export-button').click();
    await expect(page.locator('#png')).toBeEnabled();
    await expect(page.locator('#png')).toBeChecked();
    await page.locator('input[value="1024"]').check();
    expect((await download(page)).subarray(1, 4).toString()).toBe('PNG');
    await page.locator('#mode-3d').check();
    await ready(page);
    await expect(page.locator('#sign')).toBeHidden();
    await expect(page.locator('#message')).toContainText('WebGL 2');
});

test('a direct sign link defers mosaic samples until the tile editor opens', { tag: '@draft' }, async ({ page }) => {
    const requests: string[] = [];
    page.on('request', request => {
        if (request.url().includes('/styles/')) requests.push(request.url().split('/').at(-1)!);
    });
    await page.goto(link);
    await ready(page);
    expect(requests).toEqual([]);
    expect(page.workers()).toHaveLength(0);
    await page.locator('[data-agency=mta]').click();
    await expect(page.getByRole('radio', { name: '3D', exact: true })).toBeChecked();
    // Clearing the first name before its preview finishes shouldn't
    // leave the independent style images blank.
    const lose = await holdPreviewReply(page, 0);
    await page.locator('[data-family=mosaic]').click();
    await page.locator('#name').fill('');
    const samples = page.locator('#era img');
    await expect(samples).toHaveCount(3);
    await expect(samples.first()).toBeVisible();
    await samples.first().scrollIntoViewIfNeeded();
    await expect.poll(() => samples.evaluateAll(images => images.map(image => (image as HTMLImageElement).naturalWidth)))
        .toEqual([390, 390, 390]);
    expect(requests.sort()).toEqual(['dual.avif', 'ind.avif', 'irt.avif']);
    await lose();
    await page.locator('#shuffle').click();
    const name = await page.locator('#name').inputValue();
    await ready(page);
    await expect(page.locator('#sign-mode')).toBeHidden();
    await expect(page.locator('#sign')).toHaveAttribute('aria-label', '3D scene, ' + name + ' in the Dual Contracts style');
});

const arrival = './#v=3&style=bart-arrival&name=Millbrae&line=%2F+Caltrain&detail=8-car%2C+YL+line&option=2&wear=0.1';

test('Lightbox and Arrivals keep their own lighting, wording and camera', { tag: '@draft' }, async ({ page }) => {
    await page.goto(link + '&view=platform&env=night');
    await ready(page);
    const name = page.locator('#bay-name');
    const sign = page.locator('#sign');
    await expect(page.locator('[data-family=lightbox]')).toHaveAttribute('aria-pressed', 'true');
    await expect(sign).toHaveAttribute('aria-label', /3D close-up.*Powell/);
    await expect(page.locator('#sign-lighting')).toHaveValue('night');
    await name.fill('Glen Park');
    await page.locator('[data-family=bartArrivals]').click();
    await name.fill('East Bay');
    await page.locator('#sign-lighting').selectOption('daylight');
    await ready(page);
    await expect(sign).toHaveAttribute('aria-label', /LED display.*East Bay/);
    await page.locator('[data-family=lightbox]').click();
    await ready(page);
    await expect(sign).toHaveAttribute('aria-label', /3D close-up.*Glen Park/);
    await expect(page.locator('#sign-lighting')).toHaveValue('night');
    await page.locator('[data-family=bartArrivals]').click();
    await ready(page);
    await expect(page.locator('#sign-lighting')).toHaveValue('daylight');
    await expect(name).toHaveValue('East Bay');
});

test('a 3D arrival exports the edited wording and stays in 3D when a library example replaces it', { tag: '@draft' }, async ({ page }) => {
    await page.goto(arrival + '&env=daylight');
    await ready(page);
    const name = page.locator('#bay-name');
    const model = page.locator('#mode-3d');
    await name.fill('East Bay');
    await ready(page);
    await expect(model).toBeChecked();
    await expect(page.locator('#sign')).toHaveAttribute('aria-label', /LED display.*East Bay/);
    await page.locator('#export-button').click();
    await page.locator('input[value=svg]').check();
    const svg = (await download(page)).toString();
    expect(svg).toContain('EAST BAY');
    expect(svg).not.toContain('<image');

    await page.locator('#library-button').click();
    await page.getByRole('button', { name: 'Use Millbrae · Caltrain' }).click();
    await ready(page);
    await expect(name).toHaveValue('Millbrae');
    await expect(model).toBeChecked();
    await expect(page.locator('#sign')).toHaveAttribute('aria-label', /LED display/);
});

test('changing lit LEDs alters the red light on the canopy above the board', async ({ page }) => {
    await page.goto(arrival + '&view=led&env=night');
    await ready(page);
    await expect(page.locator('[data-family=bartArrivals]')).toHaveAttribute('aria-pressed', 'true');
    await expect(page.locator('#mode-3d')).toBeChecked();
    async function reflectedRed() {
        await page.locator('#export-button').click();
        await expect(page.locator('#download')).toBeEnabled({ timeout: webGLTimeout(15_000) });
        return page.locator('#proof').evaluate((canvas: HTMLCanvasElement) => {
            const { width, height } = canvas;
            const pixels = canvas.getContext('2d')!.getImageData(width * .35, 0, width * .3, height * .05).data;
            let sum = 0;
            for (let i = 0; i < pixels.length; i += 4) sum += pixels[i] - pixels[i + 1];
            return sum / (pixels.length / 4);
        });
    }
    const full = await reflectedRed();
    await page.keyboard.press('Escape');
    // Count WebGL operations instead of timing a shared runner. Changing
    // only the message needs fresh textures but the same lighting programs.
    const calls = await page.evaluateHandle(() => {
        const counts = { linkProgram: 0, deleteProgram: 0, deleteTexture: 0 };
        const gl = WebGL2RenderingContext.prototype;
        for (const key of ['linkProgram', 'deleteProgram', 'deleteTexture'] as const) {
            const method = Object.getOwnPropertyDescriptor(gl, key)!.value as (...args: unknown[]) => void;
            gl[key] = new Proxy(method, {
                apply(target, receiver, args: unknown[]) {
                    counts[key]++;
                    Reflect.apply(target, receiver, args);
                },
            });
        }
        return counts;
    });
    // The first line is required. Fill it last so the renderer sees only
    // the two messages whose reflected light we compare.
    await page.locator('#bay-name').clear();
    await page.locator('#bay-line').clear();
    await page.locator('#bay-detail').clear();
    await page.locator('#bay-name').fill('I');
    await ready(page);
    expect(full - await reflectedRed()).toBeGreaterThan(20);
    const edit = await calls.jsonValue();
    expect(edit.linkProgram).toBe(0);
    expect(edit.deleteTexture).toBeGreaterThan(0);
    await page.locator('#include-wall').uncheck();
    await page.locator('input[name=size][value="1024"]').check();
    const png = await download(page);
    expect([png.readUInt32BE(16), png.readUInt32BE(20)]).toEqual([1024, 386]);
    // Removing the canopy changes the light count. Its unused programs
    // should have been released by the time the isolated proof is ready.
    expect((await calls.jsonValue()).deleteProgram).toBeGreaterThan(0);
});
