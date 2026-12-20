import { readFile } from 'node:fs/promises';
import { expect, test, type Page } from '@playwright/test';
import { mosaic3DTimeout, prepareMosaic3D } from './mosaic-3d.ts';
import { disableWebGL, waitForPreview } from './preview.ts';

const boeing = './#v=3&style=boeing&name=Ocean+Beach&line=N&detail=Judah&option=&wear=0.1';
const stationLink = './#v=2&kind=station&wear=0.1&placement=platform&name=Prospect+Park&detail=&routes=&accessible=0&elevator=';

async function ready(page: Page, timeout = 20_000) {
    await waitForPreview(page, timeout);
    await expect(page.locator('#export-button')).toBeEnabled({ timeout });
    await expect(page.locator('#notice')).toBeEmpty();
}

async function copyLink(page: Page) {
    await page.evaluate(() => {
        Object.defineProperty(navigator, 'clipboard', {
            configurable: true, value: { writeText: (s: string) => { document.body.dataset.copy = s; } },
        });
    });
    await page.locator('#copy-link').click();
    return (await page.locator('body').getAttribute('data-copy'))!;
}

async function open(page: Page, id: string) {
    await page.locator(`[data-family="${id}"], [data-agency="${id}"], [data-vehicle="${id}"]`).click();
    await ready(page);
}

async function reopenWithoutWebGL(page: Page, url = page.url()) {
    await disableWebGL(page);
    // A fragment change alone would keep the previous WebGL context.
    await page.goto('about:blank');
    await page.goto(url);
    await waitForPreview(page, 20_000);
    await expect(page.locator('#notice')).toContainText('3D is unavailable');
    await expect(page.locator('#sign')).toBeVisible();
    await expect(page.locator('#sign')).not.toHaveAttribute('aria-label', /3D scene/);
}

test.beforeEach(async ({ page }, { tags }) => {
    test.slow();
    test.skip(!await page.evaluate(() => !!document.createElement('canvas').getContext('webgl2')), 'WebGL 2 required');
    const mosaic = tags.includes('@mosaic');
    if (mosaic) await prepareMosaic3D(page, 3);
    await page.goto(mosaic ? './' : tags.includes('@vehicle') ? boeing : stationLink);
    await ready(page, mosaic ? mosaic3DTimeout() : 20_000);
    await expect(page.locator('#sign')).toHaveAttribute('aria-label', /^3D scene,/);
});

test('a legacy MTA sign opens in 3D and keeps its lettering through Flat and copied links', async ({ page }) => {
    const name = page.locator('#station-name');
    await expect(page.getByRole('radio', { name: '3D', exact: true })).toBeChecked();
    await expect(page.locator('#sign-mode').getByRole('radio')).toHaveCount(2);
    await expect(name).toHaveValue('Prospect Park');
    await page.locator('#library-button').click();
    await expect(page.locator('#library-view option')).toHaveText(['3D', 'Flat']);
    await expect(page.locator('#library-view')).toHaveValue('3d');
    await page.getByRole('button', { name: 'Close library' }).click();
    await page.locator('#flat-mode').check();
    await name.fill('Franklin Av');
    await page.locator('#mode-3d').check();
    await expect(name).toHaveValue('Franklin Av');
    await page.locator('#sign-lighting').selectOption('night');
    await ready(page);
    const url = await copyLink(page);
    expect(url).toContain('view=model');
    await page.locator('#flat-mode').check();
    await ready(page);
    await expect(name).toHaveValue('Franklin Av');
    await open(page, 'lirr');
    await expect(page.locator('#mode-3d')).toBeChecked();
    await page.locator('#rail-name').fill('Mineola');
    await page.locator('#rail-left').fill('Westbound');
    await ready(page);
    await page.locator('#export-button').click();
    await page.locator('#include-wall').uncheck();
    await expect(page.locator('#download')).toBeEnabled({ timeout: 20000 });
    const alpha = await page.locator('#proof').evaluate((canvas: HTMLCanvasElement) => {
        const { width, height } = canvas;
        const pixels = canvas.getContext('2d')!.getImageData(0, 0, width, height).data;
        return [pixels[3], pixels.some((v, i) => i % 4 === 3 && v === 255)];
    });
    expect(alpha).toEqual([0, true]);
    await page.locator('input[value=svg]').check();
    const file = page.waitForEvent('download');
    await page.locator('#download').click();
    const svg = await readFile(await (await file).path(), 'utf8');
    expect(svg).toContain('Mineola');
    expect(svg).toContain('Westbound');
    expect(svg).not.toContain('<image');
    await page.goto(url);
    await ready(page);
    await expect(page.locator('[data-family=station]')).toHaveAttribute('aria-pressed', 'true');
    await expect(page.locator('#mode-3d')).toBeChecked();
    await expect(page.locator('#sign-lighting')).toHaveValue('night');
    await expect(name).toHaveValue('Franklin Av');
});

test('changing lighting preserves unfinished mosaic fields and the painted tile is shareable', { tag: ['@mosaic', '@tiled'] }, async ({ page }, { project }) => {
    await expect(page.locator('#sign-mode')).toBeHidden();
    await page.locator('#add-line').click();
    await page.locator('#directions-tab').click();
    await page.locator('#direction-1').fill('A?');
    await expect(page.locator('#export-button')).toBeDisabled();
    await page.locator('#tile-lighting').selectOption('daylight');
    await expect(page.locator('#directions-tab')).toHaveAttribute('aria-selected', 'true');
    await expect(page.locator('#direction-0')).toHaveValue('');
    await expect(page.locator('#direction-1')).toHaveValue('A?');
    await expect(page.locator('#export-button')).toBeDisabled();
    await page.locator('#direction-1').fill('EXIT');
    await ready(page, mosaic3DTimeout());
    if (project.name === 'desktop') {
        // The wall must be opaque on both sides of the WebGL capture boundary.
        const seam = await page.locator('#sign').evaluate((canvas: HTMLCanvasElement) => {
            const { data } = canvas.getContext('2d')!.getImageData(2047, canvas.height / 2, 2, 1);
            return [data[3], data[7]];
        });
        expect(seam).toEqual([255, 255]);
    }
    await page.locator('#materials-tab').click();
    await page.locator('#paint').check();
    await page.locator('#sign').click();
    await ready(page, mosaic3DTimeout());
    const url = await copyLink(page);
    expect(url).toContain('view=model');
    expect(url).toContain('env=daylight');
    expect(url).toContain('paint=');
    await expect(page.locator('#undo')).toBeEnabled();
    await page.locator('#design-tab').click();
    await expect(page.locator('#second')).toBeVisible();
    await page.locator('#directions-tab').click();
    await expect(page.locator('#direction-0')).toHaveValue('');
    await expect(page.locator('#direction-1')).toHaveValue('EXIT');
    await reopenWithoutWebGL(page, url);
    await expect(page.locator('#undo')).toBeEnabled();
    expect(await copyLink(page)).toBe(url.replace('&view=model', ''));
});

test('the Boeing preview shows both ivory pillars in 3D and in the fallback', { tag: '@vehicle' }, async ({ page }) => {
    await expect(page.locator('#sign-mode')).toBeHidden();
    async function checkPillars() {
        const sides = await page.locator('#sign').evaluate((canvas: HTMLCanvasElement) => {
            const { width, height } = canvas;
            const row = canvas.getContext('2d')!.getImageData(0, height / 2, width, 1).data;
            return [false, true].map(right => {
                let ivory = 0;
                // The rubber gasket is darker than the painted car body.
                for (let x = 0; x < width * .1; x++) {
                    const i = 4 * (right ? width - 1 - x : x);
                    if (Math.min(row[i], row[i + 1], row[i + 2]) > 110) ivory++;
                }
                return ivory / width;
            });
        });
        for (const side of sides) expect(side).toBeGreaterThan(.012);
    }
    await checkPillars();
    await reopenWithoutWebGL(page);
    await checkPillars();
});

test('vehicle styles stay in 3D and keep their line or car number', { tag: '@vehicle' }, async ({ page }) => {
    const detail = page.locator('#bay-detail');
    await detail.fill('Custom line');
    await open(page, 'siemens');
    await detail.fill('2077A');
    const model = page.locator('#mode-3d');
    await ready(page);
    await expect(detail).toHaveValue('2077A');
    await detail.fill('2010A');
    await open(page, 'boeing');
    await expect(model).toBeChecked();
    await expect(detail).toHaveValue('Custom line');
    await open(page, 'siemens');
    await expect(detail).toHaveValue('2010A');
    const url = await copyLink(page);
    expect(url).toContain('view=model');
    await open(page, 'bart');
    await open(page, 'bartTrain');
    await expect(model).toBeHidden();
    await expect(page.locator('#bay-style')).toHaveValue('bart-vehicle');
    await page.locator('#bay-name').fill('Concord');
    await ready(page);
    await open(page, 'muni');
    await expect(model).toBeChecked();
    await expect(detail).toHaveValue('2010A');
    await open(page, 'bart');
    await expect(model).toBeChecked();
    await expect(page.locator('#bay-name')).toHaveValue('Concord');
    await page.goto(url);
    await ready(page);
    await expect(page.locator('[data-family=lrv]')).toHaveAttribute('aria-pressed', 'true');
    await expect(model).toBeChecked();
    await expect(detail).toHaveValue('2010A');
});

test('Prince St keeps its deep blue field in 3D and responds to station lighting', { tag: '@mosaic' }, async ({ page }) => {
    const sample = () => page.locator('#sign').evaluate((canvas: HTMLCanvasElement) => {
        const { width, height } = canvas;
        // The middle of the tablet contains cobalt and cream in both crops.
        // Glare lifts red toward blue and washes out the cobalt.
        const { data } = canvas.getContext('2d')!.getImageData(width * .2, height * .4, width * .6, height * .2);
        let cobalt = 0, brightness = 0;
        for (let i = 0; i < data.length; i += 4) {
            cobalt += Math.max(0, data[i + 2] - data[i]);
            brightness += data[i] + data[i + 1] + data[i + 2];
        }
        const pixels = data.length / 4;
        return { cobalt: cobalt / pixels, brightness: brightness / (3 * pixels) };
    });
    const station = await sample();
    await page.locator('#materials-tab').click();
    await page.locator('#tile-lighting').selectOption('night');
    await ready(page, mosaic3DTimeout());
    const night = await sample();
    expect(night.brightness).toBeGreaterThan(station.brightness * .1);
    expect(night.brightness).toBeLessThan(station.brightness * .95);

    await reopenWithoutWebGL(page);
    const reference = await sample();
    expect(station.cobalt).toBeGreaterThan(reference.cobalt * .8);
    expect(station.brightness).toBeGreaterThan(reference.brightness * .8);
    expect(station).not.toEqual(reference);
});

test('the strip reflected in the white wall tiles fades when gloss is turned down', { tag: '@mosaic' }, async ({ page }) => {
    // Use the original white tile field. The Prince St frieze now
    // occupies the top of the decorated crop in place of these tiles.
    await page.click('#walls-tab');
    await page.getByRole('radio', { name: 'Plain tile' }).check();
    await ready(page, mosaic3DTimeout());
    // Count bright reflections without depending on their exact position.
    const highlights = () => page.locator('#sign').evaluate((canvas: HTMLCanvasElement) => {
        const { data } = canvas.getContext('2d')!.getImageData(0, 0, canvas.width, canvas.height * .28);
        let bright = 0;
        for (let i = 0; i < data.length; i += 4) {
            if (Math.min(data[i], data[i + 1], data[i + 2]) > 246) bright++;
        }
        return bright / (data.length / 4);
    });
    const glazed = await highlights();
    await page.locator('#materials-tab').click();
    await page.locator('#gloss').fill('0');
    await ready(page, mosaic3DTimeout());
    expect(glazed).toBeGreaterThan(await highlights() + .005);
});
