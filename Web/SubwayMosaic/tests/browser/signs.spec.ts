import { readFile } from 'node:fs/promises';
import { AxeBuilder } from '@axe-core/playwright';
import { expect, test, type Page } from '@playwright/test';
import type { Family } from '../../src/signs/signs.ts';
import { requireWebGL, webGLTimeout } from './webgl.ts';
import { interactionPreview, waitForPreview } from './preview.ts';
import { chooseDesign } from './navigation.ts';

async function ready(page: Page) {
    await waitForPreview(page);
    await expect(page.locator('#sign')).toBeVisible();
    await expect(page.locator('#export-button')).toBeEnabled();
}

async function choose(page: Page, family: Family) {
    await chooseDesign(page, family);
    await ready(page);
}

async function download(page: Page) {
    await expect(page.locator('#proof')).toBeVisible({ timeout: webGLTimeout() });
    const pending = page.waitForEvent('download');
    await page.locator('#download').click();
    return readFile(await (await pending).path());
}

async function copyLink(page: Page) {
    await page.evaluate(() => {
        Object.defineProperty(navigator, 'clipboard', {
            value: { writeText: (s: string) => { document.body.dataset.copy = s; } },
        });
    });
    await page.locator('#copy-link').click();
    return (await page.locator('body').getAttribute('data-copy'))!;
}

test.beforeEach(async ({ page, context }, { tags }) => {
    if (tags.includes('@png')) await requireWebGL(page, 3);
    await interactionPreview(context);
    await page.goto('./');
    await ready(page);
});

test('flat station artwork survives edits and exports solid color right to the sign edges', async ({ page }) => {
    await expect(page.locator('#flat-mode')).toBeHidden();
    await choose(page, 'station');
    await page.locator('#sign-lighting').selectOption('night');
    await page.locator('#sign-wear').fill('77');
    await page.locator('#flat-mode').check();
    await page.locator('#station-name').fill('Astor Place');
    await page.locator('#station-routes').fill('6');
    await ready(page);
    await expect(page.locator('#sign-lighting')).toBeHidden();
    await expect(page.locator('#sign-wear')).toBeHidden();
    await choose(page, 'lirr');
    await expect(page.locator('#flat-mode')).toBeVisible();
    await expect(page.locator('#mode-3d')).toBeChecked();
    await expect(page.locator('#sign-lighting')).toBeVisible();
    await choose(page, 'station');
    await expect(page.locator('#flat-mode')).toBeChecked();
    await page.locator('#export-button').click();
    await expect(page.locator('#frame-options')).toBeHidden();
    await expect(page.locator('#wall-option')).toBeHidden();
    await page.locator('input[value="1024"]').check();
    const png = await download(page);
    const samples = await page.evaluate(async src => {
        const image = new Image();
        image.src = src;
        await image.decode();
        const c = document.createElement('canvas');
        c.width = image.width;
        c.height = image.height;
        const ctx = c.getContext('2d')!;
        ctx.drawImage(image, 0, 0);
        const data = ctx.getImageData(0, 0, c.width, c.height).data;
        const pixel = (index: number) => Array.from(data.slice(index * 4, index * 4 + 4));
        const colors = new Set<number>();
        for (let i = 0; i < data.length; i += 4) colors.add(data[i] * 65536 + data[i + 1] * 256 + data[i + 2]);
        return {
            corners: [0, c.width - 1, c.width * (c.height - 1), c.width * c.height - 1].map(pixel),
            green: colors.has(0x009952), white: colors.has(0xffffff),
        };
    }, 'data:image/png;base64,' + png.toString('base64'));
    expect(samples).toEqual({ corners: Array(4).fill([0, 0, 0, 255]), green: true, white: true });
    await page.locator('#mode-3d').check();
    await ready(page);
    await expect(page.locator('#sign-lighting')).toHaveValue('night');
    await expect(page.locator('#sign-wear')).toHaveValue('77');
});

test('flat wayfinding ignores the previous wallpaper and supports editable SVG and padded PNG', async ({ page }) => {
    await choose(page, 'wayfinding');
    await page.locator('#export-button').click();
    await page.locator('#wallpaper').check();
    await page.keyboard.press('Escape');
    await page.locator('#flat-mode').check();
    await page.locator('#way-add').click();
    await page.locator('#way-text-2').fill('A & B');
    await ready(page);
    await page.locator('#export-button').click();
    await expect(page.locator('#devices')).toBeHidden();
    await page.locator('input[value=svg]').check();
    const svg = (await download(page)).toString();
    expect(svg).toContain('A &amp; B');
    expect(svg).toContain('>Exit</text>');
    expect(svg).not.toMatch(/<defs|opacity|filter|gradient|<image/i);
    await page.locator('#export-button').click();
    await page.locator('#png').check();
    await page.getByLabel('Custom', { exact: true }).check();
    await page.getByLabel('Exact dimensions').check();
    await page.locator('#export-width').fill('800');
    await page.locator('#export-height').fill('800');
    await expect(page.locator('#download')).toBeEnabled({ timeout: webGLTimeout() });
    const alpha = await page.locator('#proof').evaluate((c: HTMLCanvasElement) =>
        [0, c.height / 2, c.height - 1].map(y => c.getContext('2d')!.getImageData(c.width / 2, y, 1, 1).data[3]));
    expect(alpha).toEqual([0, 255, 0]);
    const bytes = await download(page);
    expect([bytes.readUInt32BE(16), bytes.readUInt32BE(20)]).toEqual([800, 800]);
    await page.locator('#mode-3d').check();
    await ready(page);
    await page.locator('#export-button').click();
    await expect(page.locator('#wallpaper')).toBeChecked();
    await expect(page.locator('#devices')).toBeVisible();
});

test('switching mid-render keeps the edited mosaic and the station design independent', async ({ page }) => {
    // Start the mosaic render and switch before the worker can deliver its result.
    await page.evaluate(() => {
        const name = document.querySelector<HTMLInputElement>('#name')!;
        name.value = 'BOWERY';
        name.dispatchEvent(new Event('input', { bubbles: true }));
        document.querySelector<HTMLButtonElement>('button[data-family="station"]')!.click();
    });
    await ready(page);
    const sign = page.locator('#sign');
    const name = page.locator('#station-name');
    await expect(sign).toHaveAttribute('aria-label', /81 St/);
    await expect(page.locator('input[name=placement][value=entrance]')).toBeChecked();
    await name.clear();
    await expect(page.locator('#export-button')).toBeDisabled();
    await expect(page.locator('#copy-link')).toBeDisabled();
    await name.fill('Sea & Sky');
    await page.locator('#station-detail').fill('Uptown');
    await page.locator('#station-routes').fill('AC');
    await page.locator('#station-accessible').check();
    await page.locator('#station-elevator').fill('Elevator on 8 Av');
    await ready(page);
    await expect(sign).toHaveAttribute('aria-label', /Sea & Sky.*Uptown/s);
    await page.locator('#export-button').click();
    await page.locator('input[value=svg]').check();
    const svg = (await download(page)).toString();
    expect(svg).toContain('viewBox=');
    expect(svg).toContain('Sea &amp; Sky');
    expect(svg).toContain('Elevator on 8 Av');
    expect(svg).toContain('<text');

    await page.locator('input[name=placement][value=column]').check();
    await choose(page, 'mosaic');
    await expect(sign).toHaveAttribute('aria-label', /BOWERY/);
    await choose(page, 'station');
    await expect(name).toHaveValue('Sea & Sky');
    await expect(page.locator('input[name=placement][value=column]')).toBeChecked();
    await page.locator('#reset').click();
    await expect(name).toHaveValue(/81 St/);
});

test('a copied wayfinding link restores rows and rejects an extra direction field', async ({ page, context }) => {
    await choose(page, 'wayfinding');
    const rows = page.locator('[id^=way-text-]:visible');
    for (let count = await rows.count(); count > 1; count--) await page.locator('#way-remove-0').click();
    await page.locator('#way-type-0').selectOption('transfer');
    await page.locator('#way-routes-0').fill('NQRW');
    await page.locator('#way-text-0').fill('Queens\n& Midtown');
    await page.locator('#way-arrow-0').selectOption('↖');
    await page.locator('#way-accessible-0').check();
    await page.locator('#way-add').click();
    await page.locator('#way-type-1').selectOption('exit');
    await page.locator('#way-text-1').fill('Lexington Av');
    await page.locator('#sign-wear').fill('73');
    await page.locator('#flat-mode').check();
    await ready(page);
    const href = await copyLink(page);
    expect(href).toContain('#v=2&kind=wayfinding');
    const other = await context.newPage();
    await other.goto(href);
    await ready(other);
    await expect(other.locator('#sign')).toHaveAttribute('aria-label', /Queens.*Lexington Av/s);
    await expect(other.locator('#way-text-0')).toHaveValue('Queens\n& Midtown');
    await expect(other.locator('#way-routes-0')).toHaveValue('NQRW');
    await expect(other.locator('#way-arrow-0')).toHaveValue('↖');
    await expect(other.locator('#way-accessible-0')).toBeChecked();
    await expect(other.locator('#sign-wear')).toHaveValue('73');
    await expect(other.locator('#flat-mode')).toBeChecked();
    await other.locator('#way-remove-0').click();
    await expect(other.locator('#way-type-0')).toHaveValue('exit');
    await expect(other.locator('#way-text-0')).toHaveValue('Lexington Av');
    await other.goto(href + '&arrow=invalid');
    await expect(other.locator('#notice')).toContainText('could not be read');
    await other.close();
});

test('a flat LIRR link keeps the stripe and leaves a transparent gap above the direction board', async ({ page }) => {
    await choose(page, 'lirr');
    await page.locator('#flat-mode').check();
    await page.locator('#rail-name').fill('Mineola');
    await page.locator('#rail-band').fill('#ff00ff');
    await page.locator('#rail-left').fill('New York');
    await page.locator('#rail-right').clear();
    await ready(page);
    const href = await copyLink(page);
    expect(href).toContain('view=flat');
    await choose(page, 'north');
    await page.evaluate(hash => { location.hash = hash; }, new URL(href).hash);
    await expect(page.locator('#design-menu [data-family=lirr]')).toHaveAttribute('aria-pressed', 'true');
    await ready(page);
    await expect(page.locator('#flat-mode')).toBeChecked();
    await expect(page.locator('#rail-name')).toHaveValue('Mineola');
    await page.locator('#export-button').click();
    await expect(page.locator('#download')).toBeEnabled({ timeout: webGLTimeout() });
    const samples = await page.locator('#proof').evaluate((c: HTMLCanvasElement) => {
        const pixel = (x: number, y: number) => Array.from(c.getContext('2d')!.getImageData(x, y, 1, 1).data);
        return {
            stripe: pixel(0, 0), name: pixel(0, c.height / 4),
            gap: pixel(c.width / 2, c.height / 2), directions: pixel(c.width / 2, c.height - 1),
        };
    });
    expect(samples).toEqual({
        stripe: [255, 0, 255, 255], name: [255, 255, 255, 255],
        gap: [0, 0, 0, 0], directions: [255, 255, 255, 255],
    });
    await page.keyboard.press('Escape');
    await page.locator('#rail-left').clear();
    await ready(page);
    await page.locator('#export-button').click();
    await page.locator('input[value=svg]').check();
    const svg = (await download(page)).toString();
    expect(svg).toContain('>Mineola</text>');
    expect(svg).toContain('fill="#ff00ff"');
    expect(svg).toMatch(/viewBox="0 0 [\d.]+ 100"/);
    expect(svg).not.toMatch(/<path|<defs|<image/);
});

test('commuter rail edits survive a library selection on the other railroad and reach the PNG proof', { tag: '@png' }, async ({ page }) => {
    await choose(page, 'lirr');
    await page.locator('#rail-name').fill('Ocean Beach');
    await page.locator('#rail-band').fill('#ff00ff');
    await page.locator('#rail-italic').check();
    await choose(page, 'north');
    await page.locator('#flat-mode').check();
    await page.locator('#rail-name').fill('River View');
    await page.locator('#library-button').click();
    const library = page.locator('#library');
    const example = library.locator('.station-choice').last();
    await expect(example.locator('canvas')).toBeVisible();
    await expect(library.getByRole('link', { name: /Photo/i }).first()).toHaveAttribute('href', /^https:/);
    await example.click();
    await ready(page);
    await expect(page.locator('#rail-name')).not.toHaveValue('River View');
    await expect(page.locator('#flat-mode')).toBeChecked();
    await choose(page, 'lirr');
    await expect(page.locator('#mode-3d')).toBeChecked();
    await expect(page.locator('#sign')).toHaveAttribute('aria-label', /Ocean Beach/);
    await expect(page.locator('#rail-italic')).toBeChecked();
    await page.locator('#export-button').click();
    await page.locator('#png').check();
    await page.locator('#wallpaper').check();
    await page.locator('input[name=device][value=desktop]').check();
    await page.locator('input[name=size][value="1024"]').check();
    await expect(page.locator('#download')).toBeEnabled({ timeout: webGLTimeout() });
    const magenta = await page.locator('#proof').evaluate((canvas: HTMLCanvasElement) => {
        const pixels = canvas.getContext('2d')!.getImageData(0, 0, canvas.width, canvas.height).data;
        let count = 0;
        for (let i = 0; i < pixels.length; i += 4) {
            if (pixels[i] > 170 && pixels[i + 1] < 75 && pixels[i + 2] > 170) count++;
        }
        return count;
    });
    expect(magenta).toBeGreaterThan(100);
    const png = await download(page);
    expect([png.readUInt32BE(16), png.readUInt32BE(20)]).toEqual([1024, 576]);
});

test('sign controls fit and remain accessible across families', async ({ page }) => {
    for (const family of ['station', 'wayfinding', 'lirr', 'north'] as const) {
        await choose(page, family);
        await expect(page.locator('#sign-controls')).toBeVisible();
        expect(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth)).toBe(true);
        const result = await new AxeBuilder({ page }).withTags(['wcag2a', 'wcag2aa', 'wcag21aa']).analyze();
        expect(result.violations.map(v => [v.id, v.nodes.map(n => n.target)])).toEqual([]);
    }
});

test('hidden entrance instructions stay in the local draft without blocking another placement', async ({ page }) => {
    await choose(page, 'station');
    const elevator = page.locator('#station-elevator');
    const accessible = page.locator('#station-accessible');
    await accessible.check();
    await elevator.fill('Three\ninvalid\nlines');
    await expect(page.locator('#export-button')).toBeDisabled();
    await accessible.uncheck();
    await ready(page);
    await accessible.check();
    await expect(page.locator('#export-button')).toBeDisabled();
    await page.locator('input[name=placement][value=platform]').check();
    await ready(page);
    await expect(page.locator('#sign')).toHaveAttribute('aria-label', /Accessible/);
    const href = await copyLink(page);
    expect(href).toContain('placement=platform');
    expect(href).not.toMatch(/invalid|routes=BC/);
    await choose(page, 'north');
    await choose(page, 'station');
    await page.locator('input[name=placement][value=entrance]').check();
    await expect(elevator).toHaveValue('Three\ninvalid\nlines');
    await expect(page.locator('#export-button')).toBeDisabled();
    await elevator.fill('Elevator on the corner');
    await ready(page);
});

test('rounding the PNG short edge still fills the outermost background pixels', { tag: '@png' }, async ({ page }) => {
    await choose(page, 'lirr');
    await page.locator('#rail-name').fill('A');
    await page.locator('#rail-left').clear();
    await page.locator('#rail-right').clear();
    await ready(page);
    await page.locator('#export-button').click();
    await page.locator('#wall-margin').fill('0');
    await page.locator('input[name=size][value=custom]').check();
    // A 5:1 plate at this long edge is 205.4 pixels tall. Fitting it into
    // the rounded 205px without extending the wall leaves a pixel per side.
    await page.locator('#long-edge').fill('1027');
    const png = await download(page);
    const edges = await page.evaluate(async data => {
        const image = new Image();
        image.src = 'data:image/png;base64,' + data;
        await image.decode();
        const context = document.createElement('canvas').getContext('2d')!;
        context.canvas.width = image.width;
        context.drawImage(image, 0, 0);
        return [0, 1026].map(x => context.getImageData(x, 100, 1, 1).data[3]);
    }, png.toString('base64'));
    expect(edges).toEqual([255, 255]);
});
