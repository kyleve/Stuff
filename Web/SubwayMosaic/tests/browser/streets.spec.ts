import { readFile } from 'node:fs/promises';
import { expect, test, type Page } from '@playwright/test';
import { interactionPreview, waitForPreview } from './preview.ts';
import { webGLTimeout, prepareWebGL } from './webgl.ts';
import { chooseDesign } from './navigation.ts';

test.beforeEach(async ({ page }, { tags }) => {
    if (tags.includes('@finish')) {
        test.slow();
        await prepareWebGL(page, 7);
    } else if (!tags.includes('@model')) await interactionPreview(page);
});

test('Streets and Transit keep unfinished drafts and share the full-window selector', async ({ page }) => {
    await page.goto('./');
    const mosaicName = await page.locator('#name').inputValue();
    await chooseDesign(page, 'muni');
    await page.locator('#bay-name').fill('Civic Center');
    await page.locator('#switch-design').click();
    await page.getByRole('button', { name: 'Streets San Francisco', exact: true }).click();
    await waitForPreview(page);
    await expect(page.getByRole('navigation', { name: 'Design type' })).toHaveCount(0);
    await expect(page.locator('#street-name')).toHaveValue('Scott');
    await page.locator('#street-name').fill('');
    await expect(page.locator('#export-button')).toBeDisabled();
    await chooseDesign(page, 'transit');
    await expect(page.locator('#bay-name:visible')).toHaveValue('Civic Center');
    await chooseDesign(page, 'street');
    await expect(page.locator('#street-name')).toHaveValue('');
    await page.locator('#street-name').fill('Sutter');
    await page.locator('#street-block').clear();
    await expect(page.locator('#street-arrow')).toBeDisabled();
    await page.locator('#reset').click();
    await expect(page.locator('#street-name')).toHaveValue('Scott');
    await page.locator('#reset').click();
    await expect(page.locator('#street-name')).toHaveValue('Sutter');
    await page.locator('#fullscreen').click();
    await chooseDesign(page, 'metro');
    await expect(page.locator('#bay-name:visible')).toHaveValue('Civic Center');
    await chooseDesign(page, 'street');
    await expect(page.locator('#street-name')).toHaveValue('Sutter');
    await expect(page.locator('#street-block')).toHaveValue('');
    await page.keyboard.press('Escape');
    await expect(page.locator('#streets')).toHaveAttribute('aria-pressed', 'true');
    await chooseDesign(page, 'mta');
    await expect(page.locator('#name')).toBeVisible();
    await expect(page.locator('#name')).toHaveValue(mosaicName);
});

test('street library examples, editable links and vector exports use the same plates', async ({ page }) => {
    await page.goto('./');
    await chooseDesign(page, 'street');
    await page.getByRole('button', { name: 'Street library', exact: true }).click();
    await page.locator('#library-family').selectOption('street');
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

async function failNextImage(page: Page) {
    await page.evaluate(() => {
        const prototype = HTMLImageElement.prototype;
        const original = Object.getOwnPropertyDescriptor(prototype, 'decode')!;
        prototype.decode = () => {
            Object.defineProperty(prototype, 'decode', original);
            return Promise.reject(new Error('Simulated decode failure'));
        };
    });
}

test('a failed street image can be retried with the next edit', async ({ page }) => {
    await page.goto('./');
    await waitForPreview(page);
    await failNextImage(page);
    await chooseDesign(page, 'street');
    await expect(page.getByText('Could not render this design. Edit it to try again.')).toBeVisible();
    await page.locator('#street-name').fill('Pine');
    await expect(page.locator('#export-button')).toBeEnabled();
});

test('era changes keep the draft, isolate the blue plate, and restore the street lighting', { tag: '@finish' }, async ({ page }) => {
    await page.goto('./');
    await chooseDesign(page, 'street');
    const light = page.locator('#sign-lighting');
    const era = page.locator('#street-era');
    await page.locator('#street-name').fill('Market');
    await page.locator('#street-block').fill('1952');
    await light.selectOption('sunset');
    for (const value of ['highway', 'aluminum', 'modern', 'blue']) {
        await era.selectOption(value);
        await waitForPreview(page, webGLTimeout());
        await expect(page.locator('#street-name')).toHaveValue('Market');
        await expect(page.locator('#export-button')).toBeEnabled();
    }
    await expect(page.locator('#street-block')).toBeHidden();
    await expect(page.locator('#sign')).not.toHaveAttribute('aria-label', /1952/);
    await chooseDesign(page, 'transit');
    await chooseDesign(page, 'bart');
    await expect(light.locator('option[value=station]')).toHaveText('Station');
    await chooseDesign(page, 'street');
    await expect(light).toHaveValue('sunset');
    await era.selectOption('embossed');
    await expect(page.locator('#street-block')).toHaveValue('1952');
    await waitForPreview(page, webGLTimeout());
    const pixels = () => page.locator('#sign').evaluate((canvas: HTMLCanvasElement) => {
        const sample = document.createElement('canvas');
        sample.width = 120;
        sample.height = 60;
        sample.getContext('2d')!.drawImage(canvas, 0, 0, 120, 60);
        return sample.toDataURL();
    });
    const golden = await pixels();
    await page.locator('#street-wear').fill('92');
    await waitForPreview(page, webGLTimeout());
    expect(await pixels()).not.toBe(golden);
    await page.locator('#flat-mode').check();
    await expect(page.locator('#street-wear')).toBeHidden();
    await expect(light).toBeHidden();
    await page.getByRole('radio', { name: '3D', exact: true }).check();
    await expect(page.locator('#street-wear')).toHaveValue('92');
    await expect(light).toHaveValue('sunset');
});

test('Scott keeps the block through a 3D failure, retry and return to Flat', { tag: '@model' }, async ({ page }) => {
    test.slow();
    await prepareWebGL(page, 1);
    await page.goto('./#v=4&city=sf&era=embossed&name=Scott&block=1400&arrow=right&view=flat');
    await waitForPreview(page);
    await expect(page.locator('#flat-mode')).toBeChecked();
    await failNextImage(page);
    await page.getByRole('radio', { name: '3D', exact: true }).check();
    await waitForPreview(page);
    const message = page.locator('#message');
    await expect(message).toHaveText('Could not render this design. Edit it to try again.');
    await expect(page.locator('#sign')).toBeHidden();
    await expect(page.locator('#export-button')).toBeDisabled();
    await expect(page.locator('#street-block')).toHaveValue('1400');
    await page.locator('#sign-lighting').selectOption('sunset');
    await waitForPreview(page, webGLTimeout());
    await expect(message).toBeEmpty();
    await expect(page.locator('#sign')).toBeVisible();
    await expect(page.locator('#export-button')).toBeEnabled();
    await expect(page.locator('#sign')).toHaveAttribute('aria-label', /3D scene.*Scott.*1400/);
    await page.locator('#flat-mode').check();
    await waitForPreview(page);
    await page.locator('#export-button').click();
    await expect(page.locator('#proof')).toBeVisible();
    const alpha = await page.locator('#proof').evaluate((canvas: HTMLCanvasElement) =>
        canvas.getContext('2d')!.getImageData(3, 3, 1, 1).data[3]);
    expect(alpha).toBe(0);
    await expect(page.locator('#frame-options')).toBeHidden();
});

test('New York restores unfinished era choices independently of San Francisco and Transit', async ({ page }) => {
    await page.goto('./');
    const name = page.locator('#street-name'), era = page.locator('#street-era');
    await chooseDesign(page, 'street');
    await name.fill('Market');
    await chooseDesign(page, 'nyStreet');
    await expect(name).toHaveValue('Cornelia St');
    await page.locator('#street-district').fill('NoHo Historic District');
    await name.fill('Great Jones St');
    await era.selectOption('borough');
    await page.locator('#street-borough').selectOption('brooklyn');
    await era.selectOption('humpback');
    await page.locator('#street-cross').clear();
    await expect(page.locator('#copy-link')).toBeDisabled();
    await chooseDesign(page, 'transit');
    await expect(page.locator('#name')).toHaveValue('PRINCE ST');
    await chooseDesign(page, 'street');
    await expect(name).toHaveValue('Market');
    await chooseDesign(page, 'nyStreet');
    await expect(page.locator('#street-cross')).toHaveValue('');
    await expect(page.locator('#export-button')).toBeDisabled();
    await era.selectOption('borough');
    await expect(page.locator('#street-borough')).toHaveValue('brooklyn');
    await expect(page.locator('#copy-link')).toBeEnabled();
    await page.locator('#reset').click();
    await expect(name).toHaveValue('Cornelia St');
    await page.locator('#reset').click();
    await expect(name).toHaveValue('Great Jones St');
    await era.selectOption('modern');
    await expect(page.locator('#street-district')).toHaveValue('NoHo Historic District');
    await page.locator('#street-treatment').selectOption('green');
    await expect(page.locator('#street-district')).toBeHidden();
    await expect(page.locator('#sign')).toHaveAccessibleName(/New York, Standard green, Great Jones St/);
});

test('a Flat street design reopens with an edited district and exports New York paths', async ({ page }) => {
    await page.goto('./');
    await chooseDesign(page, 'nyStreet');
    await page.locator('#flat-mode').check();
    await page.locator('#library-button').click();
    await expect(page.locator('#library-title')).toHaveText('Street library');
    await expect(page.getByRole('link', { name: /^Style reference for Bleecker St/ })).toBeVisible();
    await page.getByRole('button', { name: /^Use Bleecker St/ }).click();
    await page.locator('#street-district').fill('South Village Historic District');
    await page.evaluate(() => {
        Object.defineProperty(navigator, 'clipboard', {
            value: { writeText: (link: string) => { document.body.dataset.link = link; } },
        });
    });
    await page.locator('#copy-link').click();
    const link = (await page.locator('body').getAttribute('data-link'))!;
    await page.goto('about:blank');
    await page.goto(link);
    await expect(page.locator('#flat-mode')).toBeChecked();
    await expect(page.locator('#street-district')).toHaveValue('South Village Historic District');
    await page.locator('#export-button').click();
    await page.locator('input[value=svg]').check();
    const pending = page.waitForEvent('download');
    await page.locator('#download').click();
    const file = await pending;
    expect(file.suggestedFilename()).toBe('bleecker-st-nyc-modern-flat.svg');
    const svg = await readFile(await file.path(), 'utf8');
    expect(svg).toContain('<path');
    expect(svg).not.toMatch(/<image|<text/);
});

test('each street keeps its block, support and camera through layout, era, city and undo', async ({ page }) => {
    await page.goto('./');
    await chooseDesign(page, 'street');
    const pair = page.locator('#street-pair');
    const cross = page.locator('#street-cross');
    const zoom = page.locator('#zoom');
    await zoom.click();
    await expect(zoom).toHaveAttribute('aria-pressed', 'true');
    await pair.check();
    await expect(zoom).toHaveAttribute('aria-pressed', 'false');
    await expect(cross).toHaveValue('O’Farrell');
    await zoom.click();
    await page.locator('#cross-block').fill('1900');
    await page.locator('#cross-arrow').selectOption('left');
    await waitForPreview(page);
    await expect(zoom).toHaveAttribute('aria-pressed', 'true');
    await page.locator('#street-mount').selectOption('bands');
    await expect(zoom).toHaveAttribute('aria-pressed', 'false');
    await page.locator('#street-angle').selectOption('second');
    await page.locator('#street-era').selectOption('blue');
    await expect(page.locator('#cross-block')).toBeHidden();
    await page.locator('#cross-era').selectOption('embossed');
    await expect(page.locator('#cross-block')).toHaveValue('1900');
    await cross.clear();
    await expect(page.locator('#export-button')).toBeDisabled();
    await page.locator('#street-single').check();
    await expect(page.locator('#export-button')).toBeEnabled();
    await chooseDesign(page, 'nyStreet');
    await pair.check();
    await expect(cross).toHaveValue('Bleecker St');
    await page.locator('#cross-era').selectOption('modern');
    await page.locator('#cross-treatment').selectOption('green');
    await expect(page.locator('#sign')).toHaveAccessibleName(/Historic district, Cornelia St.*Standard green, Bleecker St/);
    await chooseDesign(page, 'street');
    await pair.check();
    await expect(cross).toHaveValue('');
    await cross.fill('Pine');
    await page.locator('#street-era').selectOption('highway');
    await page.locator('#reset').click();
    await expect(pair).not.toBeChecked();
    await page.locator('#reset').click();
    await expect(pair).toBeChecked();
    await expect(page.locator('#street-mount')).toHaveValue('bands');
    await expect(page.locator('#street-angle')).toHaveValue('second');
    await expect(page.locator('#sign')).toHaveAccessibleName(/Highway Gothic, Scott, 1400 right, .*Raised enamel, Pine, 1900 left/);
});

test('a corner from the library exports the selected street or both, without changing the editor', async ({ page }) => {
    await page.goto('./');
    await chooseDesign(page, 'nyStreet');
    await page.locator('#flat-mode').check();
    await page.locator('#library-button').click();
    await page.getByRole('button', { name: /^Use E\. 3rd St & 1st Ave/ }).click();
    await expect(page.locator('#street-view')).toBeHidden();
    await page.locator('#street-name').fill('E. 5th St');
    const sign = page.locator('#sign');
    await expect(sign).toHaveAccessibleName(/E\. 5th St, 1st Ave.*1st Ave, E\. 5th St/);
    await page.locator('#export-button').click();
    const target = page.locator('#street-target');
    await expect(target.locator('option')).toHaveText(['Full intersection', 'First · E. 5th St', 'Cross · 1st Ave']);
    await page.locator('#svg').check();
    const download = async (name: string) => {
        const waiting = page.waitForEvent('download');
        await page.locator('#download').click();
        const file = await waiting;
        expect(file.suggestedFilename()).toBe(name + '-flat.svg');
        return readFile(await file.path(), 'utf8');
    };
    await target.selectOption('second');
    const cross = await download('1st-ave-nyc-humpback');
    await page.locator('#export-button').click();
    await expect(target).toHaveValue('both');
    const both = await download('e-5th-st-and-1st-ave-nyc-intersection');
    expect(cross).toContain('<path');
    expect(both.length).toBeGreaterThan(cross.length);
    await expect(page.locator('#street-pair')).toBeChecked();
});
