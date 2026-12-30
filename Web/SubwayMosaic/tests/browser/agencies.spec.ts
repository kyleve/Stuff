import { readFile } from 'node:fs/promises';
import { AxeBuilder } from '@axe-core/playwright';
import { expect, test, type Page } from '@playwright/test';
import { examplesFor } from '../../src/signs/agencies.ts';
import { interactionPreview, waitForPreview } from './preview.ts';
import { prepareWebGL } from './webgl.ts';
import { chooseDesign } from './navigation.ts';

async function ready(page: Page) {
    await waitForPreview(page);
    await expect(page.locator('#sign')).toBeVisible();
    await expect(page.locator('#export-button')).toBeEnabled();
}

async function choose(page: Page, id: string) {
    const control = await chooseDesign(page, id);
    await expect(control).toHaveAttribute('aria-pressed', 'true');
    await ready(page);
}

async function download(page: Page) {
    const pending = page.waitForEvent('download');
    await page.locator('#download').click();
    return readFile(await (await pending).path());
}

test.beforeEach(async ({ page, context }, { tags }) => {
    if (tags.includes('@draft')) {
        test.slow();
        await prepareWebGL(page, 4);
    } else await interactionPreview(context);
    await page.goto('./');
    await ready(page);
});

test('custom text seeds a new agency while separate drafts survive switching and invalid edits', async ({ page }) => {
    await page.locator('#name').clear();
    // Dispatch both events in one task, before the worker paints the new name.
    await page.evaluate(() => {
        const name = document.querySelector<HTMLInputElement>('#name')!;
        name.value = 'City Hall';
        name.dispatchEvent(new Event('input', { bubbles: true }));
        document.querySelector<HTMLButtonElement>('[data-agency=muni]')!.click();
    });
    await ready(page);
    await expect(page.locator('#bay-name')).toHaveValue('City Hall');
    await page.locator('#bay-name').fill('Valencia');
    await choose(page, 'bart');
    await expect(page.locator('#bay-name')).toHaveValue('Valencia');
    await page.locator('#bay-name').fill('Fruitvale');
    await choose(page, 'muni');
    await expect(page.locator('#bay-name')).toHaveValue('Valencia');
    await page.locator('#bay-name').clear();
    await expect(page.locator('#copy-link')).toBeDisabled();
    await expect(page.locator('#export-button')).toBeDisabled();
    await choose(page, 'bart');
    await expect(page.locator('#bay-name')).toHaveValue('Fruitvale');
    await choose(page, 'mta');
    await expect(page.locator('#name')).toHaveValue('City Hall');
    await chooseDesign(page, 'muni');
    await expect(page.locator('#bay-name')).toHaveValue('');
    await expect(page.locator('#export-button')).toBeDisabled();
    await page.locator('#reset').click();
    await ready(page);
    await expect(page.locator('#bay-name')).toHaveValue('Powell');
});

test('opening an MTA station template without editing it leaves it available for an incoming name', async ({ page }) => {
    await choose(page, 'station');
    await choose(page, 'bart');
    await page.locator('#bay-name').fill('Civic Center');
    await choose(page, 'mta');
    await expect(page.locator('#station-name')).toHaveValue('Civic Center');
    await expect(page.locator('input[name=placement][value=platform]')).toBeChecked();
});

test('vehicle changes preserve the destination and distinguish a line name from the car number', async ({ page }) => {
    await choose(page, 'muni');
    await choose(page, 'lrv');
    await page.locator('#bay-line').fill('N');
    await page.locator('#bay-detail').fill('Outer Judah');
    await page.locator('#bay-name').fill('Ocean Beach');
    await page.locator('#bay-option').selectOption('Inside');
    await expect(page.locator('#bay-detail')).toBeHidden();
    await ready(page);
    await expect(page.locator('#sign')).not.toHaveAttribute('aria-label', /Judah/);
    await choose(page, 'boeing');
    await expect(page.locator('#bay-detail')).toHaveValue('Outer Judah');
    await choose(page, 'siemens');
    await page.locator('#bay-detail').fill('2071A');
    await page.locator('#bay-option').selectOption('Side');
    await expect(page.locator('#bay-detail')).toBeHidden();
    await choose(page, 'bart');
    await choose(page, 'muni');
    await choose(page, 'breda-color');
    await expect(page.locator('#bay-detail')).toHaveValue('Outer Judah');
    await choose(page, 'metro');
    await choose(page, 'lrv');
    await choose(page, 'siemens');
    await expect(page.locator('#bay-detail')).toHaveValue('2071A');
    await expect(page.locator('#bay-name')).toHaveValue('Ocean Beach');
    await expect(page.locator('#bay-line')).toHaveValue('N');
    await page.locator('#bay-option').selectOption('Test car');
    await expect(page.locator('#bay-line')).toBeHidden();
    await page.locator('#export-button').click();
    await page.locator('input[value=svg]').check();
    await page.locator('#include-wall').uncheck();
    const svg = (await download(page)).toString();
    expect(svg).toContain('2071A');
    expect(svg).toContain('OCEAN BEACH');
    expect(svg).not.toContain('Judah');
});

test('the isolated PCC casing stays rounded in both fitted and square PNGs', { tag: '@draft' }, async ({ page }) => {
    await choose(page, 'muni');
    await choose(page, 'streetcar');
    for (const square of [false, true]) {
        await page.locator('#export-button').click();
        await page.locator('#include-wall').uncheck();
        if (square) {
            await page.getByLabel('Custom', { exact: true }).check();
            await page.getByLabel('Exact dimensions').check();
            await page.locator('#export-width').fill('640');
            await page.locator('#export-height').fill('640');
        } else await page.locator('input[name=size][value="2048"]').check();
        const png = 'data:image/png;base64,' + (await download(page)).toString('base64');
        const result = await page.evaluate(async src => {
            const image = new Image();
            image.src = src;
            await image.decode();
            const { width, height } = image;
            const ctx = document.createElement('canvas').getContext('2d')!;
            ctx.canvas.width = width;
            ctx.canvas.height = height;
            ctx.drawImage(image, 0, 0);
            const { data } = ctx.getImageData(0, 0, width, height);
            const alpha = (x: number, y: number) => data[(y * width + x) * 4 + 3];
            // The isolated camera leaves transparent space even in a fitted PNG.
            // Find the rim on each axis before checking the four curved corners.
            const midX = Math.floor(width / 2), midY = Math.floor(height / 2);
            let top = 0, left = 0;
            while (top < midY && !alpha(midX, top)) top++;
            while (left < midX && !alpha(left, midY)) left++;
            const x = left + 2, y = top + 2;
            const right = width - x - 1, bottom = height - y - 1;
            return {
                width, height, top, left,
                corners: [alpha(x, y), alpha(right, y), alpha(x, bottom), alpha(right, bottom)],
                rim: alpha(midX, y), side: alpha(x, midY),
            };
        }, png);
        expect(result.width).toBe(square ? 640 : 2048);
        if (square) {
            expect(result.height).toBe(640);
            expect(result.top).toBeGreaterThan(160);
        }
        expect(result.left).toBeLessThan(result.width * .1);
        expect(result).toMatchObject({ corners: [0, 0, 0, 0], rim: 255, side: 255 });
    }
});

test('an isolated BART train PNG keeps the route LEDs and their blue glow', { tag: '@draft' }, async ({ page }) => {
    await choose(page, 'bart');
    await choose(page, 'bartTrain');
    await page.locator('#export-button').click();
    await page.locator('#include-wall').uncheck();
    await page.locator('input[name=size][value="2048"]').check();
    const png = 'data:image/png;base64,' + (await download(page)).toString('base64');
    const samples = await page.evaluate(async src => {
        const image = new Image();
        image.src = src;
        await image.decode();
        const { width, height } = image;
        const ctx = document.createElement('canvas').getContext('2d')!;
        ctx.canvas.width = width;
        ctx.canvas.height = height;
        ctx.drawImage(image, 0, 0);
        const { data } = ctx.getImageData(0, 0, width, height);
        // The isolated camera centers the 736 by 88 panel with 10% extra space.
        // Sample the centers and gaps inside the blue 16 by 16 route square.
        const scale = Math.min(width / 736, height / 88) / 1.1;
        const pixel = (x: number, y: number) => 4 * (Math.floor(height / 2 + (y - 44) * scale) * width
            + Math.floor(width / 2 + (x - 368) * scale));
        let coreLift = 0, blueSpill = 0, count = 0;
        for (let y = 16; y < 72; y += 4) {
            for (let x = 16; x < 72; x += 4) {
                const gap = pixel(x, y);
                coreLift += data[pixel(x + 2, y + 2)] - data[gap];
                blueSpill += data[gap + 2];
                count++;
            }
        }
        return { coreLift: coreLift / count, blueSpill: blueSpill / count };
    }, png);
    expect(samples.coreLift).toBeGreaterThan(35);
    expect(samples.blueSpill).toBeGreaterThan(170);
});

test('the agency library opens a bilingual sign and its editable link restores the theme', async ({ page, context }) => {
    await choose(page, 'muni');
    await page.locator('#library-button').click();
    const menu = page.locator('#library-family');
    await expect(menu.locator('optgroup[label=Muni] option')).toHaveText(['All Muni', 'Metro wall', 'Column', 'Light rail', 'Streetcar', 'Cable car']);
    await menu.selectOption('lrv');
    const vehicles = examplesFor('lrv');
    const last = page.locator('#library-grid canvas').last();
    await last.scrollIntoViewIfNeeded();
    await expect(last).toHaveAttribute('data-loaded', '');
    await expect(page.locator('#library-grid a')).toHaveCount(vehicles.length);
    await menu.selectOption('metro');
    await page.getByRole('button', { name: 'Use Chinatown - Rose Pak' }).click();
    await page.locator('#bay-name').fill('A & B');
    await ready(page);
    await page.evaluate(() => {
        Object.defineProperty(navigator, 'clipboard', {
            value: { writeText: (s: string) => { document.body.dataset.copy = s; } },
        });
    });
    await page.locator('#copy-link').click();
    await expect(page.locator('body')).toHaveAttribute('data-copy', /#v=3&style=muni-central/);
    const href = (await page.locator('body').getAttribute('data-copy'))!;
    const other = await context.newPage();
    await other.goto(href);
    await ready(other);
    await expect(other.locator('html')).toHaveAttribute('data-network', 'muni');
    await expect(other.locator('#sign')).toHaveAttribute('aria-label', /A & B.*華埠/);
    await other.locator('#export-button').click();
    await other.locator('input[value=svg]').check();
    const file = (await download(other)).toString();
    expect(file).toContain('A &amp; B 華埠');
    await other.goto(href + '&option=extra');
    await expect(other.locator('#export')).toBeHidden();
    await expect(other.locator('html')).toHaveAttribute('data-network', 'mta');
    await expect(other.locator('#notice')).toContainText('could not be read');
});

test('BART platform variants keep Montgomery and can export a portrait arrivals wallpaper', { tag: '@draft' }, async ({ page }) => {
    await choose(page, 'bart');
    await page.locator('#library-button').click();
    await expect(page.locator('#library-family optgroup[label=BART] option')).toHaveText(['All BART', 'Platform', 'Lightbox', 'Wayfinding', 'Train', 'Arrivals']);
    await page.getByRole('button', { name: 'Use Montgomery · Above the tracks', exact: true }).click();
    await page.locator('#bay-style').selectOption('bart-eye');
    await expect(page.locator('#bay-name')).toHaveValue('Montgomery');
    await expect(page.locator('#bay-option')).toHaveValue('Montgomery burgundy');
    await choose(page, 'bartArrivals');
    await page.locator('#bay-name').fill('Richmond');
    await ready(page);
    await page.locator('#export-button').click();
    await page.locator('#wallpaper').check();
    await page.locator('input[name=size][value="2048"]').check();
    const data = await download(page);
    expect([data.readUInt32BE(16), data.readUInt32BE(20)]).toEqual([945, 2048]);
});

test('BART Train and Arrivals have their own drafts and library examples', async ({ page }) => {
    await choose(page, 'bart');
    const name = page.locator('#bay-name');
    const option = page.locator('#bay-option');
    const style = page.locator('#bay-style');
    await choose(page, 'bartTrain');
    await expect(style).toBeHidden();
    await name.fill('Concord');
    await option.selectOption('Green');
    await choose(page, 'bartArrivals');
    await expect(style).toBeHidden();
    await expect(name).toHaveValue('Millbrae');
    await name.fill('Richmond');
    await option.selectOption('4');
    await choose(page, 'bartTrain');
    await expect(name).toHaveValue('Concord');
    await expect(option).toHaveValue('Green');
    await choose(page, 'bartArrivals');
    await expect(name).toHaveValue('Richmond');
    await expect(option).toHaveValue('4');

    await page.locator('#library-button').click();
    const menu = page.locator('#library-family');
    const examples = page.locator('#library-grid .station-choice');
    await expect(menu).toHaveValue('bartArrivals');
    await expect(examples).toHaveText(examplesFor('bartArrivals').map(item => item.name));
    await menu.selectOption('bartTrain');
    await expect(examples).toHaveText(examplesFor('bartTrain').map(item => item.name));
});

test('agency controls fit narrow widths and both new themes expose accessible controls', async ({ page }) => {
    for (const agency of ['muni', 'bart']) {
        await choose(page, agency);
        await choose(page, agency === 'muni' ? 'lrv' : 'bartWay');
        if (agency === 'muni') await expect(page.locator('#bay-wear')).toBeInViewport({ ratio: 1 });
        const result = await new AxeBuilder({ page }).withTags(['wcag2a', 'wcag2aa', 'wcag21aa']).analyze();
        expect(result.violations.map(v => [v.id, v.nodes.map(n => n.target)])).toEqual([]);
        for (const width of [320, 375, 390, 701, 768, 1024, 1280]) {
            await page.setViewportSize({ width, height: 800 });
            await ready(page);
            expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBeLessThanOrEqual(width);
        }
    }
});
