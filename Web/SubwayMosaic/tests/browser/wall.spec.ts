import { expect, test, type Page } from '@playwright/test';
import { AxeBuilder } from '@axe-core/playwright';
import { stations } from '../../src/mosaic/stations.ts';
import { readDesign } from '../../src/mosaic/links.ts';
import { webGLTimeout, prepareWebGL, requireWebGL } from './webgl.ts';
import { hasPinkTile, interactionPreview, waitForPreview } from './preview.ts';

async function ready(page: Page, timeout?: number) {
    await waitForPreview(page, timeout);
    await expect(page.locator('#copy-link')).toBeEnabled({ timeout });
}

async function panel(page: Page, title: string) {
    await page.getByRole('tab', { name: title }).click();
}

test.beforeEach(async ({ page }, { tags }) => {
    if (tags.includes('@png')) await requireWebGL(page, 3);
    // The brush test needs a draft wide enough to shrink on the phone.
    await interactionPreview(page, { width: tags.includes('@paint') ? 900 : undefined });
});

test('a saved platform view follows edits and resets with the station wall', async ({ page }) => {
    await page.goto('./#v=1&name=QUEENS&style=ind&palette=1&wear=0.3&background=springUptown&tablet=indUnderpassRight&platform=1');
    await panel(page, 'Wall');
    const platform = page.getByRole('checkbox', { name: 'Full platform view' });
    await expect(platform).toBeChecked();
    const plaque = page.locator('#plaque');
    await expect(plaque).not.toHaveAccessibleDescription(/Full platform view/);
    await plaque.fill('HALE');
    const sign = page.locator('#sign');
    await expect(sign).toHaveAttribute('aria-description', /Full platform view.*HALE/);
    await platform.uncheck();
    await expect(sign).toHaveAttribute('aria-description', /Station wall.*HALE/);
    await expect(plaque).toHaveAccessibleDescription(/Full platform view/);
    await platform.check();
    await page.check('[name=background][value=westLower]');
    await expect(platform).not.toBeChecked();
    await page.check('[name=background][value=plain]');
    await expect(page.locator('#full-platform')).toBeHidden();
});

test('an exit repair follows the strip until the destination changes', async ({ page }) => {
    await page.goto('./#v=1&name=QUEENS&style=ind&palette=0&wear=0.3&tablet=indQueens&sign=46TH+ST&arrow=right&exit=patch46');
    await panel(page, 'Directions');
    const setting = page.getByRole('combobox', { name: 'Exit tiles' });
    await expect(setting).toHaveValue('patch46');
    await setting.selectOption('');
    await ready(page);
    await expect(page.locator('#sign')).not.toHaveAttribute('aria-label', /Missing/);
    await setting.selectOption('patch46');
    await ready(page);
    await expect(page.locator('#sign')).toHaveAttribute('aria-label', /Missing TH and S/);
    await page.locator('#direction-0').fill('48th St');
    await expect(setting).toBeHidden();
    await page.locator('#direction-0').fill('46th St');
    await expect(setting).toHaveValue('');
    await page.locator('#arrow-0').selectOption('left');
    await setting.selectOption('bench46');
    await page.locator('#direction-1').fill('Trains');
    await expect(setting).toBeHidden();
    await page.locator('#direction-1').clear();
    await expect(setting).toHaveValue('');
});

test('customize a station and restore the artwork, signs and finish on a second screen', async ({ page }) => {
    await page.addInitScript(() => {
        Object.defineProperty(navigator, 'clipboard', { value: undefined });
    });
    await page.goto('./');
    await page.locator('#library-button').click();
    const library = page.locator('#library');
    await expect(library.locator('#library-grid a')).toHaveCount(stations.filter(station => station.source).length);
    await expect(library.locator('.station-choice')).toHaveCount(stations.length);
    await expect(library.locator('canvas[data-loaded]').first()).toBeVisible();
    await library.getByRole('button', { name: /Use 81 St – Museum of Natural History/ }).click();
    await ready(page);
    await expect(page.locator('#sign')).toHaveAttribute('aria-label', /NATURAL HISTORY.*MUSEUM \(left\).*monarch/);
    await panel(page, 'Wall');
    await expect(page.getByRole('radio', { name: '81 St · Museum', exact: true })).toBeChecked();
    await expect(page.locator('#wall-photo')).toHaveAttribute('href', /81_Street_wall/);
    await page.getByRole('radio', { name: 'Canal St', exact: true }).check();
    await panel(page, 'Design');
    await page.locator('#name').fill('Sea & Sky');
    await page.locator('#second').fill("Children's Museum");
    await page.locator('#layout').selectOption('subtitle');
    await panel(page, 'Directions');
    await page.locator('#arrow-0').selectOption('both');
    await page.locator('#direction-1').fill('Planetarium');
    await panel(page, 'Artwork');
    await page.getByLabel('Whale').check();
    await panel(page, 'Materials');
    await page.locator('input[data-color="letter"]').fill('#edcba9');
    await page.locator('input[data-color="grout"]').fill('#234567');
    await page.locator('#gloss').fill('77');
    await page.locator('#light').fill('33');
    await page.getByLabel('Overhead light', { exact: true }).fill('68');
    await page.getByRole('radio', { name: 'Realistic' }).check();
    await ready(page);
    await page.locator('#copy-link').click();
    const url = new URL(await page.locator('#manual-link').inputValue());
    expect(url.pathname).toBe(new URL(page.url()).pathname);
    expect(readDesign(url.hash)).toMatchObject({
        text: 'SEA & SKY', line2: "CHILDREN'S MUSEUM", layout: 'subtitle', style: 'ind', motif: 'whale', background: 'canal',
        directions: [{ text: 'MUSEUM', arrow: 'both' }, { text: 'PLANETARIUM', arrow: 'right' }],
        colors: { letter: '#edcba9', field: '#221f4b' }, grout: '#234567', look: 'realistic', light: 0.33, gloss: 0.77, overhead: 0.68,
    });
    const other = await page.context().newPage();
    await interactionPreview(other);
    await other.setViewportSize({ width: page.viewportSize()!.width > 700 ? 390 : 1280, height: 844 });
    await other.goto(url.href);
    await ready(other);
    await expect(other.locator('#name')).toHaveValue('SEA & SKY');
    await expect(other.locator('#sign')).toHaveAttribute('aria-label', /SEA & SKY.*PLANETARIUM.*whale/);
    await panel(other, 'Wall');
    await expect(other.getByRole('radio', { name: 'Canal St', exact: true })).toBeChecked();
    await panel(other, 'Materials');
    await expect(other.locator('#light')).toHaveValue('33');
    await expect(other.locator('#overhead')).toHaveValue('68');
    await expect(other.locator('input[data-color="grout"]')).toHaveValue('#234567');
    await other.locator('#restore').click();
    await expect(other.locator('#overhead')).toHaveValue('10');
    await expect(other.getByRole('radio', { name: 'Realistic' })).toBeChecked();
    await other.locator('#reset').click();
    await ready(other);
    expect(new URL(other.url()).hash).toBe('');
    await expect(other.locator('#sign')).toHaveAttribute('aria-label', '3D scene, PRINCE ST in the Dual Contracts style');
    await other.locator('#library-button').click();
    await other.locator('.station-choice').first().click();
    await ready(other);
    await expect(other.locator('#name')).toHaveValue(stations[0].design.text);
    await other.close();
});

test('manual and balanced name layouts reject invalid text on either line or direction', async ({ page }) => {
    await page.goto('./#v=1&style=broken');
    await expect(page.locator('#notice')).toContainText('could not be read');
    const errors: string[] = [];
    page.on('pageerror', err => errors.push(err.message));
    // A one-line name exposes Balance lines while editing. Moving focus
    // to the action must still let the click through.
    await page.locator('#name').fill('BROADWAY LAFAYETTE');
    await page.getByRole('button', { name: 'Balance lines' }).click();
    await expect(page.locator('#name')).toHaveValue('BROADWAY');
    await expect(page.locator('#second')).toHaveValue('LAFAYETTE');
    await page.locator('#remove-line').click();
    await page.locator('#name').fill('34TH STREET – PENN STATION');
    await ready(page);
    await expect(page.locator('#sign')).toHaveAttribute('aria-label', /PENN STATION/);
    await page.locator('#name').fill('A VERY LONG NAME WITH AN EMOJI 🗽');
    for (const button of ['balance', 'copy-link', 'export-button']) {
        await expect(page.locator('#' + button)).toBeDisabled();
    }
    expect(errors).toEqual([]);
    await page.locator('#name').fill('81ST ST.·MUSEUM OF NATURAL HISTORY.');
    await ready(page);
    await expect(page.locator('#sign')).toHaveAttribute('aria-label', /MUSEUM OF \/ NATURAL HISTORY/);
    await page.locator('#balance').click();
    await expect(page.locator('#second')).toHaveValue('NATURAL HISTORY.');
    await page.locator('#second').fill('<');
    await expect(page.locator('#copy-link')).toBeDisabled();
    await expect(page.locator('#export-button')).toBeDisabled();
    await page.locator('#remove-line').click();
    await page.locator('#add-line').click();
    await page.locator('#second').fill('Children’s Museum');
    await page.locator('#balance').click();
    await ready(page);
    expect(errors).toEqual([]);
    await page.locator('#name').fill('81ST ST.·MUSEUM OF');
    await page.locator('#second').fill('Museum');
    await panel(page, 'Directions');
    await page.locator('#direction-0').fill('🗽');
    await expect(page.locator('#validation')).toContainText('Destination 1');
    await expect(page.locator('#export-button')).toBeDisabled();
    await page.locator('#direction-0').clear();
    await ready(page);
    await expect(page.locator('#sign')).toHaveAttribute('aria-label', /MUSEUM OF \/ MUSEUM/);
    await panel(page, 'Design');
    await page.getByLabel('IND', { exact: true }).check();
    await page.selectOption('#tablet', 'indBroadwayNassau');
    await expect(page.getByLabel('Left caption')).toHaveValue('81ST ST.·MUSEUM OF');
    await expect(page.getByRole('textbox', { name: 'Right caption' })).toHaveValue('Museum');
    await expect(page.locator('#second-caption')).toContainText('Right caption');
    await expect(page.locator('#second-length')).toHaveText('6 / 24');
    await page.getByRole('button', { name: 'Remove right caption' }).click();
    await expect(page.getByRole('textbox', { name: 'Caption', exact: true })).toHaveValue('81ST ST.·MUSEUM OF');
    await page.getByRole('button', { name: '+ Add caption' }).click();
    await page.getByRole('textbox', { name: 'Right caption' }).fill('Museum');
    await page.selectOption('#tablet', 'indHighExitLeft');
    await expect(page.getByRole('textbox', { name: 'Right caption' })).toHaveValue('Museum');
    await expect(page.locator('#layout')).toBeHidden();
    await page.selectOption('#tablet', 'indCaption');
    await expect(page.getByRole('textbox', { name: 'Second line' })).toHaveValue('Museum');
    await expect(page.locator('#second-caption')).toBeHidden();
    await expect(page.locator('#layout')).toBeHidden();
    await page.locator('#reset').click();
    await page.getByRole('button', { name: 'Undo reset' }).click();
    await expect(page.locator('#second')).toHaveValue('Museum');
    await page.selectOption('#tablet', 'indName');
    await expect(page.locator('#layout')).toBeVisible();
});

test('copy link works from a selected example and after editing without changing the original', async ({ page }) => {
    await page.addInitScript(() => {
        Object.defineProperty(navigator, 'clipboard', {
            value: { writeText: (s: string) => { document.body.dataset.copy = s; } },
        });
    });
    await page.goto('./');
    await page.locator('#library-button').click();
    const coneyIsland = page.getByRole('button', { name: 'Use Coney Island (concept)' });
    await coneyIsland.click();
    await ready(page);
    await page.locator('#copy-link').click();
    await expect(page.locator('#notice')).toContainText('copied');
    const href = await page.locator('body').getAttribute('data-copy');
    const original = stations.find(station => station.name === 'Coney Island (concept)')!.design;
    expect(readDesign(new URL(href!).hash)).toEqual({ ...original, view: 'model', look: 'illustration' });
    await page.locator('#second').fill('Boardwalk');
    await ready(page);
    await page.locator('#copy-link').click();
    await expect(page.locator('body')).toHaveAttribute('data-copy', /BOARDWALK/);
    await page.locator('#library-button').click();
    await coneyIsland.click();
    await expect(page.locator('#second')).toHaveValue('STILLWELL AV');
});

test('library and keyboard-operated design panels fit and expose accessible controls', async ({ page }) => {
    await page.goto('./');
    await ready(page);
    await page.locator('#library-button').click();
    const check = async () => {
        const result = await new AxeBuilder({ page }).withTags(['wcag2a', 'wcag2aa', 'wcag21a', 'wcag21aa']).analyze();
        expect(result.violations.map(v => [v.id, v.nodes.map(n => n.target)])).toEqual([]);
        expect(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth)).toBe(true);
    };
    await check();
    await page.locator('.station-choice').first().click();
    await ready(page);
    await page.locator('#design-tab').focus();
    for (const tab of ['design', 'walls', 'directions', 'art', 'materials']) {
        await expect(page.locator('#' + tab)).toBeVisible();
        await check();
        await page.keyboard.press('ArrowRight');
    }
    await expect(page.locator('#design-tab')).toBeFocused();
});

test('history navigation dismisses an export for the previous wall', { tag: '@png' }, async ({ page }) => {
    const suffix = '&style=dual&palette=0&wear=0.4';
    await page.goto('./#v=1&name=UNION+SQ' + suffix);
    await ready(page);
    await page.evaluate(hash => { location.hash = hash; }, '#v=1&name=GRAND+CENTRAL' + suffix);
    await expect(page.locator('#name')).toHaveValue('GRAND CENTRAL');
    await page.locator('#export-button').click();
    await expect(page.locator('#proof')).toBeVisible({ timeout: webGLTimeout() });
    await page.goBack();
    await expect(page.locator('#export')).toBeHidden();
    await ready(page);
    await expect(page.locator('#name')).toHaveValue('UNION SQ');
});

test('Zoom finds the first editable name on a split wall and follows a change of crop', async ({ page }) => {
    await page.goto('./#v=1&name=BWAY&style=ind&palette=0&wear=0.16&background=nassauReturn&tablet=indBroadwayEnd&line=NASSAU&layout=equal');
    await ready(page);
    await panel(page, 'Materials');
    await page.check('#paint');
    await page.locator('#zoom').click();

    const canvas = page.locator('#sign');
    // The middle of the original view is blank tile. With the camera on
    // BWAY, the brush should land on the W just left of the center.
    const mark = async () => {
        await page.evaluate(() => window.scrollTo(0, 0));
        const box = (await page.locator('#wall').boundingBox())!;
        const image = (await canvas.boundingBox())!;
        // The corner puts BWAY just left of the image midpoint and NASSAU far to the right.
        expect(box.x + box.width / 2).toBeLessThan(image.x + image.width / 2);
        await page.mouse.click(box.x + box.width * .48, box.y + box.height / 2);
        await ready(page);
        await expect(page.locator('#undo')).toBeEnabled();
        await page.locator('#undo').click();
        await ready(page);
    };
    await mark();
    const height = await canvas.getAttribute('height');
    await page.setViewportSize({ width: page.viewportSize()!.width > 700 ? 390 : 1366, height: 844 });
    await expect(canvas).not.toHaveAttribute('height', height!);
    await ready(page);
    await mark();
});

test('the reduced preview and the zoomed view paint the same tile and share its color', { tag: '@paint' }, async ({ page }) => {
    await page.setViewportSize({ width: 400, height: 844 });
    await page.addInitScript(() => {
        Object.defineProperty(navigator, 'clipboard', {
            value: { writeText: (s: string) => { document.body.dataset.copy = s; } },
        });
    });
    await page.goto('./');
    await ready(page);
    await panel(page, 'Materials');
    await page.locator('#paint').check();
    await page.locator('#brush').fill('#ff0077');
    const sign = page.locator('#sign');
    const zoom = page.locator('#zoom');
    // Column 400 is a joint. Aim inside the same piece even when a phone
    // rounds a pointer event to the nearest screen pixel.
    const x = 403 / 900;
    const tap = async () => {
        const box = (await sign.boundingBox())!;
        await page.mouse.click(box.x + box.width * x, box.y + box.height / 2);
        await ready(page);
        await expect(page.locator('#undo')).toBeEnabled();
        await page.evaluate(() => document.body.removeAttribute('data-copy'));
        await page.locator('#copy-link').click();
        return (await page.locator('body').getAttribute('data-copy'))!;
    };
    const displayedWidth = () => sign.evaluate((canvas: HTMLCanvasElement) => canvas.width);
    const reduced = await displayedWidth();
    expect(reduced).toBeLessThan(900);
    expect(await hasPinkTile(page, x)).toBe(false);
    const link = await tap();
    expect(await hasPinkTile(page, x)).toBe(true);
    expect(readDesign(new URL(link).hash)?.paint?.[0].color).toBe('#ff0077');
    await page.locator('#undo').click();
    await ready(page);
    await expect(page.locator('#undo')).toBeDisabled();
    expect(await hasPinkTile(page, x)).toBe(false);
    await zoom.click();
    await expect(sign).toHaveAttribute('width', '900');
    expect(await tap()).toBe(link);
    expect(await hasPinkTile(page, x)).toBe(true);
    await zoom.click();
    await expect(sign).toHaveAttribute('width', String(reduced));
    // A resize within the same crop must also refit the existing preview.
    await page.setViewportSize({ width: 430, height: 844 });
    await expect.poll(displayedWidth).toBeGreaterThan(reduced);
    await page.goto('about:blank');
    await page.goto(link);
    await ready(page);
    await expect(page.locator('#undo')).toBeEnabled();
    expect(await hasPinkTile(page, x)).toBe(true);
    await page.locator('#name').fill('New cuts');
    await panel(page, 'Materials');
    await expect(page.locator('#clear-paint')).toBeDisabled();
});

test('the 72 St panel can become a named tablet and keep its frame in an editable link', { tag: '@mosaic' }, async ({ page }) => {
    test.slow();
    await page.addInitScript(() => {
        Object.defineProperty(navigator, 'clipboard', {
            value: { writeText: (url: string) => { document.body.dataset.copy = url; } },
        });
    });
    await page.goto('./');
    await page.locator('#library-button').click();
    await page.selectOption('#library-collection', { label: '72 St · Broadway' });
    await expect(page.locator('.station-choice')).toHaveCount(4);
    await page.getByRole('button', { name: /Use 72 St · Historic panel/ }).click();
    await ready(page);
    await expect(page.locator('#name')).toBeHidden();
    await expect(page.locator('#tablet')).toHaveValue('panel');
    await panel(page, 'Wall');
    await expect(page.getByRole('radio', { name: '72 St · Broadway' })).toBeChecked();
    await panel(page, 'Design');
    await page.locator('#add-name').click();
    await expect(page.locator('#tablet')).toHaveValue('broadway');
    await page.fill('#name', 'West Side');
    await page.selectOption('#tablet', 'panel');
    await ready(page);
    await page.locator('#copy-link').click();
    await expect(page.locator('#notice')).toContainText('copied');
    const panelUrl = await page.locator('body').getAttribute('data-copy');
    expect(readDesign(new URL(panelUrl!).hash)?.text).toBe('72 ST');
    await page.locator('#add-name').click();
    await expect(page.locator('#name')).toHaveValue('West Side');
    await ready(page);
    await page.locator('#copy-link').click();
    await expect(page.locator('#notice')).toContainText('copied');
    const url = await page.locator('body').getAttribute('data-copy');
    await page.selectOption('#tablet', 'bleecker');
    await page.getByLabel('Dual Contracts', { exact: true }).check();
    await expect(page.locator('#tablet')).toBeVisible();
    await expect(page.locator('#tablet option[value="bleecker"]')).toHaveCount(0);
    await expect(page.locator('#tablet option[value="canarsie"]')).toHaveCount(1);
    await expect(page.locator('#tablet')).toHaveValue('');

    expect(readDesign(new URL(url!).hash)?.view).toBe('model');
    const other = await page.context().newPage();
    await prepareWebGL(other, 2);
    await other.goto(url!);
    await ready(other, webGLTimeout());
    await expect(other.locator('#tablet')).toHaveValue('broadway');
    await expect(other.locator('#name')).toHaveValue('WEST SIDE');
    await expect(other.locator('#sign-mode')).toBeHidden();
    const sign = other.locator('#sign');
    await expect(sign).toHaveAttribute('aria-label', /3D scene, WEST SIDE/);
    await panel(other, 'Wall');
    await expect(other.getByRole('radio', { name: '72 St · Broadway' })).toBeChecked();
    await other.getByRole('radio', { name: 'Plain tile' }).check();
    await ready(other, webGLTimeout());
    await expect(other.locator('#wall-photo')).toBeHidden();
    await expect(sign).toHaveAttribute('aria-description', 'Station wall, Plain tile');
    await expect(sign).toHaveAttribute('aria-label', /3D scene, WEST SIDE/);
    await other.close();
});

test('a brush tap on the steel post at 72 St ignores the glass behind it and reaches a sign in front', async ({ page }) => {
    await page.goto('./#v=1&name=72+ST&style=irt&palette=1&wear=0.32&tablet=panel&background=broadway&platform=1&sign=BROADWAY&arrow=left');
    await ready(page);
    await panel(page, 'Materials');
    await page.check('#paint');
    await page.locator('#brush').fill('#ff0077');
    const sign = page.locator('#sign');
    await sign.scrollIntoViewIfNeeded();
    const box = (await sign.boundingBox())!;
    const x = box.x + box.width / 2, y = box.y + box.height / 2;
    // The post sits half a bay from the center. Wide previews
    // show more bays but both cameras show the same wall height.
    const post = x + box.height * .178;
    await page.mouse.click(post, y);
    await expect(page.locator('#paint-tip')).toContainText('Choose a tile');
    await expect(page.locator('#undo')).toBeDisabled();
    // The BROADWAY arrow crosses the very same post.
    const arrow = .872;
    await page.mouse.click(post, box.y + box.height * arrow);
    await ready(page);
    await expect(page.locator('#undo')).toBeEnabled();
    expect(await hasPinkTile(page, (post - box.x) / box.width, arrow)).toBe(true);
});

test('legacy 72 St links keep their wall through lettering and a named frame selects its matching wall', async ({ page }) => {
    await page.goto('./#v=1&name=72+ST&style=irt&palette=1&wear=0.4&tablet=panel&paint=41cff0077');
    await ready(page);
    await expect(page.locator('#notice')).toContainText('without its old brush strokes');
    await expect(page.locator('#undo')).toBeDisabled();
    await page.locator('#add-name').click();
    await ready(page);
    await expect(page.locator('#sign')).toHaveAttribute('aria-description', 'Station wall, 72 St · Broadway');
    await page.selectOption('#tablet', 'bleecker');
    await ready(page);
    await panel(page, 'Wall');
    await expect(page.getByRole('radio', { name: 'Bleecker St' })).toBeChecked();
    await page.getByRole('radio', { name: 'Old City Hall' }).check();
    await ready(page);
    await expect(page.locator('#sign')).toHaveAttribute('aria-description', 'Station wall, Old City Hall');
    await panel(page, 'Design');
    await expect(page.locator('#tablet')).toHaveValue('bleecker');
});

test('find and apply a second wall at the same station without replacing the name', async ({ page, browserName }) => {
    await page.goto('./');
    await ready(page);
    const name = await page.locator('#name').inputValue();
    await panel(page, 'Wall');
    const search = page.getByRole('searchbox', { name: 'Find a wall' });
    await search.fill('nothing here');
    await expect(page.locator('#wall-count')).toHaveText('No matching walls');
    await search.fill('High St');
    await search.press(browserName === 'webkit' ? 'Alt+Tab' : 'Tab');
    await expect(page.getByRole('radio', { name: /^High St ·/ }).first()).toBeFocused();
    await expect(page.getByRole('radio', { name: '42 St · Inlaid band' })).toBeVisible();
    await search.fill('Steinway');
    await expect(page.getByRole('radio', { name: 'Steinway St · Broadway', exact: true })).toBeVisible();
    await search.fill('Jackson Heights');
    await expect(page.getByRole('radio', { name: 'Roosevelt Av', exact: true })).toBeVisible();
    await search.fill('5th Avenue lower');
    await expect(page.locator('[data-wall="fifthLower"]')).toBeVisible();
    await search.fill('59 St');
    await expect(page.getByRole('radio', { name: 'Columbus Circle', exact: true })).toBeVisible();
    await search.fill('14 St');
    await expect(page.getByRole('radio', { name: '14 St · Mezzanine' })).toBeVisible();
    await expect(page.getByRole('radio', { name: /145 St/ })).toHaveCount(0);
    await search.fill('137th Street');
    await expect(page.locator('#wall-count')).toHaveText('2 walls');
    await search.press(browserName === 'webkit' ? 'Alt+Tab' : 'Tab');
    await expect(page.getByRole('radio', { name: '137 St', exact: true })).toBeFocused();
    await page.keyboard.press('ArrowRight');
    await page.keyboard.press('Space');
    await ready(page);
    await expect(page.locator('#wall-photo')).toHaveAttribute('href', /137th_Street_City_College/);
    await panel(page, 'Design');
    await expect(page.locator('#name')).toHaveValue(name);
    await panel(page, 'Wall');
    await expect(search).toHaveValue('');
    const current = page.getByRole('radio', { name: '137 St · City College' });
    await expect(current).toBeChecked();
    await page.evaluate(() => window.scrollTo(0, document.body.scrollHeight));
    await expect(current).toBeInViewport();
    await expect(search).toBeInViewport();
    await expect(page.getByRole('tab', { name: 'Design' })).toBeInViewport();
    await panel(page, 'Design');
    await expect(page.locator('#name')).toBeInViewport({ ratio: 1 });
});
