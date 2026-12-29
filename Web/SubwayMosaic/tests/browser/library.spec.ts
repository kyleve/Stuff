import { AxeBuilder } from '@axe-core/playwright';
import { expect, test, type Page } from '@playwright/test';
import { catalog } from '../../src/editor/catalog.ts';
import { interactionPreview } from './preview.ts';
import { chooseDesign } from './navigation.ts';

test.beforeEach(async ({ context }) => {
    await interactionPreview(context);
});

test('compare networks using a custom name, open a sign and keep the original favorite', async ({ page }) => {
    await page.goto('./');
    await page.locator('#name').fill('Sunset');
    await page.locator('#library-button').click();
    const cards = page.locator('.station-choice');
    await expect(cards.last().locator('canvas')).not.toHaveAttribute('data-loaded', '');
    await page.selectOption('#library-collection', { label: 'Powell Street' });
    await expect(cards).toHaveText(['Powell', 'Powell', 'Powell Street Station', 'Powell · Lightbox', 'Powell · 1973']);
    await page.check('#library-try');
    await expect(page.locator('#library-text')).toHaveValue('Sunset');
    await expect(page.locator('#library-view option')).toHaveText(['3D', 'Flat']);
    await page.locator('.station-star').nth(1).click();
    await cards.nth(1).click();
    await expect(page.locator('[data-agency="bart"]')).toHaveAttribute('aria-pressed', 'true');
    await expect(page.locator('#bay-name')).toHaveValue('Sunset');
    await expect(page.locator('#mode-3d')).toBeChecked();
    const other = await page.context().newPage();
    await other.goto('./');
    await other.locator('#library-button').click();
    await other.locator('.station-star').first().click();
    await other.close();
    await page.locator('#library-button').click();
    await expect(page.locator('#library-collection')).toHaveValue('Powell Street');
    await expect(page.locator('#library-try')).not.toBeChecked();
    await page.locator('#library-saved').click();
    await expect(cards).toHaveCount(2);
    await page.locator('.station-star').first().click();
    await expect(cards).toHaveText(['Powell']);
    await expect(page.locator('.station-meta b')).toHaveText('BART');
    await page.locator('.station-star').click();
    await expect(page.locator('#library-empty')).toBeVisible();
    await page.locator('#library-empty button').click();
    await expect(cards.first()).toBeVisible();
    await page.selectOption('#library-view', 'flat');
    await page.selectOption('#library-family', 'bart');
    await page.locator('#library-empty button').click();
    await expect(page.locator('#library-view')).toHaveValue('3d');
    await expect(page.locator('.station-meta').getByText('Muni').first()).toBeAttached();
});

test('removing a favorite deep in the list keeps focus on the next design', async ({ page }) => {
    const favorites = catalog.slice(0, 32);
    await page.addInitScript(items => localStorage.setItem('station-type.favorites', JSON.stringify(items)),
        favorites.map(entry => entry.id));
    await page.goto('./');
    await page.click('#library-button');
    await page.click('#library-saved');
    const stars = page.locator('.station-star');
    await stars.nth(29).press('Space');
    await expect(stars).toHaveCount(31);
    await expect(stars.nth(29)).toBeFocused();
    await expect(stars.nth(29)).toHaveAccessibleName('Favorite ' + favorites[30].name + ' · ' + favorites[30].detail);
});

test('Try my text carries one destination from a single exit or a pair', async ({ page }) => {
    await page.goto('./#v=1&name=FULTON&style=ind&palette=1&wear=0.3&tablet=indHighExitLeft');
    for (const name of ['Jay St.', 'Pearl St.']) {
        await page.fill('#name', name);
        await page.click('#library-button');
        await page.fill('#library-query', 'High St');
        await page.check('#library-try');
        await expect(page.locator('#library-text')).toHaveValue(name);
        await page.getByRole('button', { name: /Use High St · Street exits in 2019/ }).click();
        await expect(page.getByLabel('Left caption')).toHaveValue(name.toUpperCase());
        await expect(page.getByRole('textbox', { name: 'Right caption' })).toHaveValue('ADAMS ST.');
    }
});

test('search, preview and cancel leave the original name untouched', async ({ page }) => {
    await page.goto('./');
    const name = page.locator('#name');
    await name.fill('Park');
    await page.locator('#library-button').click();
    await page.fill('#library-query', 'High St');
    await expect(page.locator('.station-choice').first()).toHaveText(/^High St ·/);
    await expect(page.getByRole('button', { name: /Use 42 St · High inlay/ })).toBeAttached();
    await page.selectOption('#library-family', 'all');
    await page.fill('#library-query', '72nd Street');
    await expect(page.locator('.station-choice')).toContainText(['72 St · Broadway', '72 St · Local & Express']);
    await page.fill('#library-query', 'Bleecker');
    const image = page.locator('.station-choice canvas').first();
    await expect(image).toHaveAttribute('data-loaded', '');
    const original = await image.evaluateHandle(canvas => canvas);
    await page.fill('#library-query', 'Bleecker St');
    await page.selectOption('#library-family', 'mosaic');
    expect(await original.evaluate(canvas => canvas.isConnected)).toBe(true);
    await page.check('#library-try');
    expect(await original.evaluate(canvas => canvas.isConnected)).toBe(false);
    await page.fill('#library-text', '東京');
    await expect(page.locator('#library-empty')).toBeVisible();
    await page.uncheck('#library-try');
    await expect(page.locator('.station-choice')).toHaveText(['Bleecker St']);
    await page.getByRole('button', { name: 'Back to editor' }).click();
    await expect(name).toHaveValue('Park');
});

test('a route and a feature stay selected while comparing designs and returning from the editor', async ({ page }) => {
    await page.goto('./');
    await page.click('#library-button');
    const train = page.locator('#library-routes').getByRole('radio', { name: 'Route M' });
    await train.check();
    await page.selectOption('#library-feature', 'arrows');
    await page.fill('#library-query', 'Queens');
    const results = page.locator('#library-results');
    const card = results.getByRole('button', { name: /Use Woodhaven Blvd · 60 Av and 92 St/ });
    await card.scrollIntoViewIfNeeded();
    const position = await results.evaluate(el => el.scrollTop);
    expect(position).toBeGreaterThan(0);
    await card.click();
    await page.click('#library-button');
    await expect(train).toBeChecked();
    await expect(page.locator('#library-feature')).toHaveValue('arrows');
    await expect(page.locator('#library-query')).toHaveValue('Queens');
    await expect(card).toBeInViewport();
    await expect.poll(() => results.evaluate(el => el.scrollTop)).toBe(position);
    await page.click('#library-reset');
    await expect(page.locator('#library-query')).toHaveValue('');
    await expect(page.locator('#library-routes').getByRole('radio', { name: 'All routes' })).toBeChecked();
});

test('Original 28 follows the route and supports a separate editable shield', async ({ page }) => {
    await page.goto('./');
    await page.click('#library-button');
    await page.selectOption('#library-collection', { label: 'Original 28' });
    const cards = page.locator('.station-choice');
    await expect(cards).toHaveCount(28);
    await expect(cards.first()).toHaveText('Old City Hall');
    await expect(cards.last()).toHaveText('145 St · Broadway');
    await cards.nth(11).click();
    await expect(page.locator('#ordinals')).toBeChecked();
    await page.click('#walls-tab');
    const badge = page.locator('#plaque');
    await expect(badge).toHaveAttribute('placeholder', '33');
    await badge.fill('ny17');
    await expect(page.locator('#sign')).toHaveAttribute('aria-description', /plaque NY17/);
    await page.check('[name=background][value=springVandam]');
    await expect(badge).toHaveValue('');
    await badge.fill('summer');
    await expect(page.locator('#sign')).toHaveAttribute('aria-description', /plaque SUMMER/);
    await page.check('[name=background][value=plain]');
    await expect(badge).toBeHidden();
    await page.click('#design-tab');
    await expect(page.locator('#name')).toHaveValue('33RD ST');
});

test('the last chosen design stays in view after the gallery changes column count', async ({ page }) => {
    await page.setViewportSize({ width: 390, height: 844 });
    await page.goto('./');
    await page.click('#library-button');
    const card = page.getByRole('button', { name: /^Use Jefferson St ·/ }).first();
    await card.click();
    await page.setViewportSize({ width: 844, height: 390 });
    await page.click('#library-button');
    await expect(card).toBeInViewport();
});

// The selected dot has a yellow ring. Its top edge must be tappable
// even when a fitted result is close to the floating map controls.
function selectionOnMap(page: Page) {
    return page.locator('#archive-map canvas').evaluate((canvas: HTMLCanvasElement) => {
        const { width, height } = canvas;
        const box = canvas.getBoundingClientRect();
        const pixels = canvas.getContext('2d')!.getImageData(0, 0, width, height).data;
        for (let i = 0; i < pixels.length; i += 4) {
            if (pixels[i] !== 252 || pixels[i + 1] !== 204 || pixels[i + 2] !== 10) continue;
            const target = document.elementFromPoint(box.x + (i / 4 % width) * box.width / width,
                box.y + Math.floor(i / 4 / width) * box.height / height);
            return target === canvas ? 'tappable' : 'covered';
        }
        return 'absent';
    });
}

test('browse the subway by line and date, inspect a source on demand and edit a tablet', async ({ page }) => {
    let photos = 0;
    await page.route('https://**/*', route => {
        photos++;
        return route.fulfill({ status: 404 });
    });
    await page.goto('./');
    await page.locator('#library-button').click();
    await page.locator('#archive-toggle').click();
    await expect(page.locator('#archive-count')).toContainText('472 active stations');
    await expect(page.locator('#archive-detail h3')).toHaveText('72 St');
    await page.locator('#archive-map').getByRole('button', { name: 'Zoom in', exact: true }).click();
    await page.locator('#archive-filters').click();
    await page.selectOption('#archive-borough', 'Queens');
    await page.locator('#archive-filters').click();
    await page.locator('#archive-map').getByRole('button', { name: 'Fit stations' }).click();
    await expect.poll(() => selectionOnMap(page)).toBe('tappable');
    await page.locator('#archive-filters').click();
    await page.selectOption('#archive-borough', '');
    await page.locator('#archive-routes').getByRole('radio', { name: 'Route 1', exact: true }).check();
    await page.selectOption('#archive-year', '1904');
    await page.selectOption('#archive-designer', 'Heins & LaFarge');
    await page.fill('#station-query', 'Columbus');
    await expect(page.locator('#archive-list button')).toHaveCount(1);
    await expect(page.locator('#archive-detail article')).toHaveCount(4);
    await expect(page.locator('#archive')).toBeVisible();
    expect(await page.locator('#archive').evaluate(el => el.scrollWidth <= el.clientWidth)).toBe(true);
    const result = await new AxeBuilder({ page }).withTags(['wcag2a', 'wcag2aa', 'wcag21a', 'wcag21aa']).analyze();
    expect(result.violations.map(v => [v.id, v.nodes.map(n => n.target)])).toEqual([]);
    expect(photos).toBe(0);
    await page.getByRole('button', { name: 'Compare photo' }).last().click();
    await expect(page.locator('#archive-detail figcaption')).toContainText('Photo unavailable');
    expect(photos).toBe(1);
    await page.getByRole('button', { name: /Columbus Circle · Faience Edit/ }).click();
    await expect(page.locator('#name')).toHaveValue('COLUMBUS');
    await expect(page.locator('#second')).toHaveValue('CIRCLE');
});

test('change platforms in a complex, explore nearby and return to the same map after editing', async ({ page }) => {
    await page.goto('./');
    await page.click('#library-button');
    await page.click('#archive-toggle');
    await page.fill('#station-query', 'Canal Street');
    const platforms = page.getByRole('group', { name: 'Platforms in this station' });
    await expect(platforms.getByRole('button')).toHaveCount(4);
    const bridge = platforms.getByRole('button', { name: /^N Q \d+ designs?/ });
    await bridge.click();
    // The search centered R/W. Picking a nearby platform leaves that
    // marker in place, so tapping the map center should return to it.
    await page.locator('canvas.station-map').click();
    await expect(platforms.getByRole('button', { name: /^R W \d+ designs?/ })).toHaveAttribute('aria-pressed', 'true');
    await bridge.click();
    await page.getByRole('button', { name: 'Map key', exact: true }).click();
    await expect(page.locator('#map-key')).toBeVisible();
    await page.keyboard.press('Escape');
    await expect(page.locator('#map-key')).toBeHidden();
    await expect(bridge).toHaveAttribute('aria-pressed', 'true');
    const edit = page.getByRole('button', { name: /Canal St · Manhattan Bridge Edit/ });
    const image = await edit.locator('canvas').elementHandle();
    const geographic = page.getByRole('button', { name: 'Geographic', exact: true });
    await geographic.click();
    await expect(bridge).toHaveAttribute('aria-pressed', 'true');
    await expect(page.locator('#station-query')).toHaveValue('Canal Street');
    await page.click('#archive-nearby');
    await expect(page.locator('#station-query')).toHaveValue('');
    expect(await image.evaluate(el => el.isConnected)).toBe(true);
    await page.click('#archive-expand');
    await expect(page.locator('#archive-summary')).toContainText('Canal St');
    await page.click('#archive-summary');
    await edit.click();
    await page.click('#library-button');
    await page.click('#archive-toggle');
    await expect(geographic).toHaveAttribute('aria-pressed', 'true');
    await expect(bridge).toHaveAttribute('aria-pressed', 'true');
    await expect(edit).toBeVisible();
});

test('the map uses the space from each sidebar and restores the current selection after expanding', async ({ page }) => {
    await page.setViewportSize({ width: 1366, height: 850 });
    await page.goto('./');
    await page.click('#library-button');
    await page.click('#archive-toggle');
    const list = page.getByRole('button', { name: 'Station list', exact: true });
    const details = page.getByRole('button', { name: 'Station details', exact: true });
    const expand = page.locator('#archive-expand');
    const query = page.locator('#station-query');
    const current = page.locator('#archive-list [aria-current]');
    const mapWidth = () => page.locator('canvas.station-map').evaluate(el => el.clientWidth);
    const split = await mapWidth();
    await list.click();
    expect(await mapWidth()).toBeGreaterThan(split);
    await expect(details).toHaveAttribute('aria-expanded', 'true');
    await list.click();
    await details.click();
    const withList = await mapWidth();
    expect(withList).toBeGreaterThan(split);
    await expand.click();
    expect(await mapWidth()).toBeGreaterThan(withList);
    await query.fill('Far Rockaway');
    await page.click('#archive-nearby');
    await expand.click();
    await expect(details).toHaveAttribute('aria-expanded', 'false');
    await expect(current).toBeInViewport({ ratio: 0.9 });
    await expect(page.locator('#archive-summary')).toContainText('Far Rockaway');
    await query.press('Enter');
    await expect(page.locator('#archive-detail')).toBeFocused();
    await expect(page.locator('#archive-name')).toBeInViewport();

    await page.setViewportSize({ width: 390, height: 844 });
    await page.click('#archive-list-toggle');
    await expect(current).toBeInViewport({ ratio: 0.9 });
    await current.press('End');
    await page.click('#archive-list-toggle');
    await page.setViewportSize({ width: 844, height: 390 });
    await page.click('#archive-list-toggle');
    await expect(current).toBeInViewport({ ratio: 0.9 });
});

test('undoing a station switch restores unfinished lettering and the active mosaic tool', async ({ page }) => {
    await page.goto('./');
    await chooseDesign(page, 'street');
    await page.click('#library-button');
    await expect(page.locator('#library-title')).toHaveText('Street library');
    await page.getByRole('button', { name: 'Back to editor' }).click();
    await chooseDesign(page, 'transit');
    await page.fill('#name', 'My stop');
    await page.click('#directions-tab');
    await page.fill('#direction-1', 'Exit 🗽');
    await page.click('#wall-map');
    await page.getByRole('button', { name: /Prince St · Bench Edit/ }).click();
    const undo = page.getByRole('button', { name: 'Undo switch' });
    await expect(page.locator('#name')).toHaveValue('PRINCE ST.');
    await undo.click();
    await expect(page.locator('#directions-tab')).toBeFocused();
    await expect(page.locator('#direction-1')).toHaveValue('Exit 🗽');
    await expect(page.locator('#name')).toHaveValue('My stop');
    await expect(page.locator('#export-button')).toBeDisabled();
    await page.click('#library-button');
    await expect(page.locator('#library-family')).toHaveValue('mosaic');
    await page.fill('#library-query', 'Bleecker');
    await page.locator('.station-choice').first().click();
    await expect(undo).toBeVisible();
    await page.fill('#name', 'My other stop');
    await expect(undo).toBeHidden();
});

test('a renamed mosaic opens the right platform even after sharing a wall used by several stations', async ({ page }) => {
    await page.addInitScript(() => Object.defineProperty(navigator, 'clipboard', { value: undefined }));
    await page.goto('./');
    await page.click('#library-button');
    await page.fill('#library-query', '72 Street');
    await page.getByRole('button', { name: /Use 72 St · Central Park West/ }).click();
    await page.fill('#name', 'Prince St');
    await page.click('#copy-link');
    const link = await page.locator('#manual-link').inputValue();
    await page.goto('about:blank');
    await page.goto(link);
    await page.getByRole('button', { name: '72 St NYC map' }).click();
    await expect(page.locator('#archive-name')).toHaveText('72 St');
    await expect(page.locator('#archive-line-info')).toContainText('IND');
    await expect(page.getByRole('button', { name: /72 St · Central Park West Edit/ })).toBeVisible();
    await page.fill('#station-query', 'Queens');
    await page.getByRole('button', { name: 'Back to editor' }).click();
    await page.click('#walls-tab');
    await page.fill('#wall-search', 'Canal St');
    await page.getByRole('radio', { name: 'Canal St · Manhattan Bridge' }).check();
    await page.getByRole('button', { name: 'Canal St NYC map' }).click();
    await expect(page.locator('#station-query')).toHaveValue('');
    const platforms = page.getByRole('group', { name: 'Platforms in this station' });
    await expect(platforms.getByRole('button', { name: /^N Q \d+ designs?/ })).toHaveAttribute('aria-pressed', 'true');
    await page.getByRole('button', { name: 'Back to editor' }).click();
    await page.click('#design-tab');
    await expect(page.locator('#name')).toHaveValue('PRINCE ST');
});

test('changing map layout and opening a modern station sign preserves the mosaic search', async ({ page }) => {
    await page.emulateMedia({ reducedMotion: 'reduce' });
    await page.goto('./');
    await page.click('#library-button');
    await page.fill('#library-query', 'Steinway');
    await page.click('#archive-toggle');
    await page.fill('#station-query', 'Columbus Circle');
    const map = page.locator('canvas.station-map');
    const platforms = page.getByRole('group', { name: 'Platforms in this station' });
    await page.getByRole('button', { name: 'Geographic', exact: true }).click();
    // The fitted geographic map centers the IND. Its A marker sits just
    // above the 1 at Columbus Circle. In the diagram the 1 is farther west.
    const center = await map.evaluate(el => ({ x: el.clientWidth / 2, y: el.clientHeight / 2 }));
    await map.click({ position: { x: center.x - 17, y: center.y + 4 } });
    await expect(platforms.getByRole('button', { name: /^1 / })).toHaveAttribute('aria-pressed', 'true');
    await page.getByRole('button', { name: 'Diagram', exact: true }).click();
    // Switching back keeps the 1 pinned. The D is now on the far
    // right of the transfer bar, well clear of its geographic position.
    await map.click({ position: { x: center.x + 64, y: center.y + 4 } });
    await expect(platforms.getByRole('button', { name: /^A C B D / })).toHaveAttribute('aria-pressed', 'true');
    await page.getByRole('button', { name: /59 St · Columbus Circle Edit/ }).click();
    await page.check('#flat-mode');
    await page.click('#library-button');
    await expect(page.locator('#library-family')).toHaveValue('mosaic');
    await expect(page.locator('#library-query')).toHaveValue('Steinway');
    await page.click('#archive-toggle');
    await expect(page.getByRole('button', { name: 'Diagram', exact: true })).toHaveAttribute('aria-pressed', 'true');
    await expect(page.locator('#station-query')).toHaveValue('Columbus Circle');
    await page.getByRole('button', { name: /59 St · Columbus Circle Edit/ }).click();
    await expect(page.locator('#flat-mode')).toBeChecked();
});

test('closed stops, list navigation and returning to the library keep separate search state', async ({ page }) => {
    await page.goto('./');
    await page.locator('#library-button').click();
    await page.fill('#library-query', 'Steinway');
    await page.locator('#archive-toggle').click();
    // Both searches match 42 St, but only the second names High St.
    await page.fill('#station-query', 'High inlay');
    await expect(page.locator('#archive-detail h3')).toContainText('42 St');
    await page.fill('#station-query', 'High Street');
    await expect(page.locator('#archive-detail h3')).toHaveText('High St');
    await page.fill('#station-query', '');
    await page.selectOption('#archive-status', 'Closed');
    await expect(page.locator('#archive-list button')).toHaveCount(5);
    const toggle = page.locator('#archive-list-toggle');
    if (await toggle.isVisible()) await toggle.click();
    const list = page.locator('#archive-list');
    await list.locator('[aria-current]').press('End');
    await expect(page.locator('#archive-detail h3')).toHaveText('Worth St');
    await expect(page.locator('#archive-detail')).toContainText('Closed 1962');
    await page.fill('#station-query', 'unknown');
    await expect(page.locator('#archive-detail h3')).toHaveText('No matching stations');
    await page.locator('#archive-reset').click();
    await page.locator('#designs-toggle').click();
    await expect(page.locator('#library-query')).toHaveValue('Steinway');
    await page.locator('#archive-toggle').click();
    await expect(page.locator('#archive-map canvas')).toHaveCount(1);
    await expect(page.locator('#archive-detail h3')).toHaveText('72 St');
});

test('subway history follows a former branch in either layout and restores today’s service', async ({ page }) => {
    await page.emulateMedia({ reducedMotion: 'reduce' });
    await page.goto('./');
    await page.click('#library-button');
    await page.click('#archive-toggle');
    await page.click('#history-toggle');
    const year = page.getByRole('slider', { name: 'Subway year' });
    const rows = page.locator('#archive-list button');
    await expect(year).toHaveAttribute('aria-valuetext', 'Oct 27, 1904, 28 stations, Gibbs Hi-V');
    await expect(rows).toHaveCount(28);
    await year.press('ArrowRight');
    await expect(year).toHaveAttribute('aria-valuetext', /Dec 1904/);
    await year.fill(String(1939 - 1904 + 1));
    await page.fill('#station-query', 'Pelham');
    await expect(page.locator('#archive-name')).toHaveText('Pelham Bay Park');
    await expect.poll(() => selectionOnMap(page)).toBe('tappable');
    await page.fill('#station-query', 'Worlds Fair');
    await expect(rows).toHaveCount(1);
    await expect(page.locator('#archive-name')).toHaveText('World’s Fair');
    await page.getByRole('button', { name: 'Geographic' }).click();
    await year.press('ArrowRight');
    await expect(rows).toHaveCount(0);
    await expect.poll(() => selectionOnMap(page)).toBe('absent');
    await page.click('#history-previous');
    await expect(page.locator('#archive-name')).toHaveText('World’s Fair');
    await expect.poll(() => selectionOnMap(page)).toBe('tappable');
    await page.click('#archive-nearby');
    await year.press('ArrowRight');
    await expect(page.locator('#archive-name')).not.toHaveText('World’s Fair');
    await year.press('ArrowLeft');
    await expect(page.locator('#archive-name')).toHaveText('World’s Fair');
    await page.click('#archive-reset');
    await expect(year).toHaveAttribute('aria-valuetext', /1939, .* R1$/);
    await year.press('End');
    await expect(year).toHaveAttribute('aria-valuetext', /Today, .* R211$/);
    await expect(page.locator('#history-today')).toBeDisabled();
    await expect(page.locator('#archive-line-info')).toContainText('Accessible');
    await expect(page.locator('#archive-count')).toContainText('472 active stations');
    await page.click('#history-toggle');
    await expect(year).toBeHidden();
    await expect(page.getByRole('button', { name: 'Geographic' })).toHaveAttribute('aria-pressed', 'true');
    await page.fill('#station-query', 'Worlds Fair');
    await page.getByRole('button', { name: 'View 1939 map' }).click();
    await expect(year).toBeFocused();
    await expect(year).toHaveAttribute('aria-valuetext', /^1939,/);
    await expect(page.locator('#archive-name')).toHaveText('World’s Fair');
    await expect(page.getByRole('button', { name: 'Geographic' })).toHaveAttribute('aria-pressed', 'true');
});

test('dragging by a door keeps the date under the car and leaving the map pauses playback', async ({ page }) => {
    await page.clock.install();
    await page.goto('./');
    await page.click('#library-button');
    await page.click('#archive-toggle');
    await page.click('#history-toggle');
    const year = page.getByRole('slider', { name: 'Subway year' });
    const car = page.locator('#history-fleet .running');
    await expect(car).toBeVisible();
    const { x, y, width, height } = (await car.boundingBox())!;
    const door = x + width * .88;
    await page.mouse.move(door, y + height / 2);
    await page.mouse.down();
    await page.mouse.move(door + 100, y + height / 2);
    await expect(year).not.toHaveValue('0');
    await page.mouse.move(door, y + height / 2);
    await expect(year).toHaveValue('0');
    await page.keyboard.press('Escape');
    await expect(page.locator('#library')).toBeHidden();
    await page.mouse.move(door + 140, y + height / 2);
    await page.mouse.up();
    await page.click('#library-button');
    await page.click('#archive-toggle');
    await expect(year).toHaveValue('0');
    await page.locator('#history-years').getByText('1940').click();
    await expect(year).toHaveAttribute('aria-valuetext', /^1940,/);
    const play = page.getByRole('button', { name: 'Play subway history' });
    await play.click();
    await page.clock.fastForward(1000);
    await expect(year).not.toHaveAttribute('aria-valuetext', /^1940,/);
    await page.click('#designs-toggle');
    await expect(page.locator('#history-play')).toHaveAttribute('aria-label', 'Play subway history');
    const paused = await page.locator('#history-range').inputValue();
    await page.clock.fastForward(1000);
    await page.click('#archive-toggle');
    await expect(play).toBeVisible();
    await expect(year).toHaveValue(paused);
    await year.press('Home');
    await expect(page.locator('#archive-list button')).toHaveCount(28);
});

test('a selected look follows period signs from the library and renamed stops in the archive', async ({ page }) => {
    await page.goto('./');
    const illustration = page.getByRole('radio', { name: 'Illustration' });
    const realistic = page.getByRole('radio', { name: 'Realistic' });
    await illustration.click();
    await page.locator('#library-button').click();
    await page.selectOption('#library-collection', { label: 'Lost New York' });
    await expect(page.locator('.station-choice')).toHaveCount(20);
    await expect(page.locator('#library-grid .station-history').first()).toContainText('1905');
    await page.selectOption('#library-collection', { label: 'Before Helvetica' });
    await expect(page.locator('.station-choice')).toHaveCount(7);
    await page.getByRole('button', { name: /Use 50 St · West End/ }).click();
    await expect(page.locator('#name')).toHaveValue('50TH. STREET');
    await expect(page.locator('#tablet')).toHaveValue('serifEnamel');
    await expect(illustration).toBeChecked();
    await realistic.check();
    await page.locator('#name').fill('Park Avenue');
    await expect(page.locator('#sign')).toHaveAttribute('aria-label', /PARK AVENUE/);
    await page.locator('#library-button').click();
    await page.locator('#archive-toggle').click();
    await page.selectOption('#archive-status', 'Vanished names');
    await page.fill('#station-query', 'Mott Avenue');
    await expect(page.locator('#archive-detail h3')).toHaveText('149 St-Hostos');
    await expect(page.locator('#archive-detail article')).toHaveCount(2);
    await page.getByRole('button', { name: /N.Y. Central Line Edit/ }).click();
    await expect(page.locator('#name')).toHaveValue('N.Y. CENTRAL LINE');
    await expect(page.locator('#tablet')).toHaveValue('inlaidArrow');
    await expect(realistic).toBeChecked();
    await expect(page.locator('#sign')).toHaveAttribute('aria-label', /N.Y. CENTRAL LINE.*arrow pointing left/);
});
