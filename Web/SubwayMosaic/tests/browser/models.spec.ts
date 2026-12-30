import { readFile } from 'node:fs/promises';
import { expect, test, type Page } from '@playwright/test';
import { webGLTimeout, prepareWebGL } from './webgl.ts';
import { hasPinkTile, holdPreviewReply, waitForPreview } from './preview.ts';
import { chooseDesign } from './navigation.ts';

const boeing = './#v=3&style=boeing&name=Ocean+Beach&line=N&detail=Judah&option=&wear=0.1';
const stationLink = './#v=2&kind=station&wear=0.1&placement=platform&name=Prospect+Park&detail=&routes=&accessible=0&elevator=';

async function ready(page: Page) {
    const timeout = webGLTimeout(test.info().tags.includes('@mosaic') ? 40_000 : 20_000);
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
    await chooseDesign(page, id);
    await ready(page);
}

test.beforeEach(async ({ page }, { tags }) => {
    test.slow();
    const mosaic = tags.includes('@mosaic');
    await prepareWebGL(page, tags.includes('@tiled') ? 4 : 3);
    if (tags.includes('@tiled')) {
        // The edited preview uses two workers. Reopen its shared link
        // with just one so an idle worker cannot pass the join check.
        await page.addInitScript(() => {
            Object.defineProperty(navigator, 'hardwareConcurrency', { value: location.hash ? 2 : 4 });
        });
    }
    await page.goto(mosaic ? './' : tags.includes('@vehicle') ? boeing : stationLink);
    await ready(page);
    await expect(page.locator('#sign')).toHaveAttribute('aria-label', /^3D scene,/);
});

test('a legacy MTA sign opens in 3D and keeps its lettering through Flat and copied links', { tag: '@draft' }, async ({ page }) => {
    const name = page.locator('#station-name');
    await expect(page.getByRole('radio', { name: '3D', exact: true })).toBeChecked();
    await expect(page.locator('#sign-mode').getByRole('radio')).toHaveCount(2);
    await expect(name).toHaveValue('Prospect Park');
    await page.locator('#library-button').click();
    await expect(page.locator('#library-view option')).toHaveText(['3D', 'Flat']);
    await expect(page.locator('#library-view')).toHaveValue('3d');
    await page.getByRole('button', { name: 'Back to editor' }).click();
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
    await expect(page.locator('#download')).toBeEnabled({ timeout: webGLTimeout(20_000) });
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
    await expect(page.locator('#design-menu [data-family=station]')).toHaveAttribute('aria-pressed', 'true');
    await expect(page.locator('#mode-3d')).toBeChecked();
    await expect(page.locator('#sign-lighting')).toHaveValue('night');
    await expect(name).toHaveValue('Franklin Av');
});

// Zoom restores the native frame before display filtering can hide a seam.
async function checkJoin(page: Page, boundary: 'columns' | 'capture') {
    await page.locator('#zoom').click();
    const opacity = await page.locator('#sign').evaluate((canvas: HTMLCanvasElement, boundary) => {
        const x = boundary === 'columns' ? Math.floor(canvas.width / 2) : 2048;
        // A gap shows at the join. Overlapping sections can instead
        // leave the far edge of the wall blank.
        const { data } = canvas.getContext('2d')!.getImageData(0, canvas.height / 2, canvas.width, 1);
        return [0, x - 1, x, canvas.width - 1].map(col => data[4 * col + 3]);
    }, boundary);
    expect(opacity).toEqual([255, 255, 255, 255]);
    await page.locator('#zoom').click();
}

test('switching mosaic looks preserves unfinished fields and shared paint', { tag: ['@mosaic', '@tiled'] }, async ({ page }, { project }) => {
    await expect(page.locator('#sign-mode')).toBeHidden();
    const loseOld = await holdPreviewReply(page, 1);
    await page.locator('#add-line').click();
    await page.locator('#directions-tab').click();
    await page.locator('#direction-1').fill('A?');
    await expect(page.locator('#export-button')).toBeDisabled();
    await page.getByRole('radio', { name: 'Realistic' }).check();
    await expect(page.locator('#directions-tab')).toHaveAttribute('aria-selected', 'true');
    await expect(page.locator('#direction-0')).toHaveValue('');
    await expect(page.locator('#direction-1')).toHaveValue('A?');
    await expect(page.locator('#export-button')).toBeDisabled();
    expect(page.workers()).toHaveLength(2);
    // The invalid destination retired the first edit. Only the valid
    // replacement should retry a missing column on the surviving worker.
    expect(await loseOld()).toBe(1);
    const loseCurrent = await holdPreviewReply(page, 1);
    await page.locator('#direction-1').fill('EXIT');
    expect(await loseCurrent()).toBe(2);
    await ready(page);
    await expect.poll(() => page.workers().length).toBe(1);
    if (project.name === 'desktop') await checkJoin(page, 'columns');
    await page.locator('#materials-tab').click();
    await page.locator('#paint').check();
    await page.locator('#brush').fill('#ff0077');
    await page.locator('#sign').click();
    await ready(page);
    expect(page.workers()).toHaveLength(2);
    expect(await hasPinkTile(page, .5)).toBe(true);
    const url = await copyLink(page);
    expect(url).toContain('view=model');
    expect(url).toContain('look=realistic');
    expect(url).toContain('paint=');
    await expect(page.locator('#undo')).toBeEnabled();
    await page.locator('#design-tab').click();
    await expect(page.locator('#second')).toBeVisible();
    await page.locator('#directions-tab').click();
    await expect(page.locator('#direction-0')).toHaveValue('');
    await expect(page.locator('#direction-1')).toHaveValue('EXIT');
    // Reopen with one worker. Give the preview room beside the editing
    // panel to span two 2,048 px WebGL captures on desktop.
    await page.goto('about:blank');
    if (project.name === 'desktop') await page.setViewportSize({ width: 1480, height: 850 });
    await page.goto(url);
    await ready(page);
    expect(page.workers()).toHaveLength(1);
    await expect(page.locator('#sign')).toHaveAttribute('aria-label', /^3D scene,/);
    await expect(page.locator('#undo')).toBeEnabled();
    await expect(page.getByRole('radio', { name: 'Realistic' })).toBeChecked();
    expect(await copyLink(page)).toBe(url);
    await page.getByRole('radio', { name: 'Illustration' }).check();
    await ready(page);
    if (project.name === 'desktop') await checkJoin(page, 'capture');
    expect(await hasPinkTile(page, 0.5)).toBe(true);
    expect(await copyLink(page)).toBe(url.replace('look=realistic', 'look=illustration'));
});

test('vehicle styles stay in 3D and keep their line or car number', { tag: ['@vehicle', '@draft'] }, async ({ page }) => {
    await expect(page.locator('#sign-mode')).toBeHidden();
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
    await expect(page.locator('#design-menu [data-family=lrv]')).toHaveAttribute('aria-pressed', 'true');
    await expect(model).toBeChecked();
    await expect(detail).toHaveValue('2010A');
});

test('the strip reflected in the white wall tiles fades when gloss is turned down', { tag: '@mosaic' }, async ({ page }) => {
    // Use the original white tile field. The Prince St frieze now
    // occupies the top of the decorated crop in place of these tiles.
    await page.click('#walls-tab');
    await page.getByRole('radio', { name: 'Plain tile' }).check();
    // Use a bright tube to isolate the effect of gloss from the station
    // preset, which lights the white wall very gently.
    await page.locator('#materials-tab').click();
    await page.locator('#overhead').fill('50');
    await ready(page);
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
    await page.locator('#gloss').fill('0');
    await ready(page);
    expect(glazed).toBeGreaterThan(await highlights() + .005);
});
