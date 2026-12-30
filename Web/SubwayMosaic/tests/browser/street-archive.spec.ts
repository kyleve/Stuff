import { expect, test } from '@playwright/test';
import { chooseDesign } from './navigation.ts';
import { interactionPreview } from './preview.ts';

test.beforeEach(async ({ page }) => {
    await interactionPreview(page);
    await page.route('https://**/*', route => route.abort());
    await page.goto('./');
});

test('browse the photographed streets without loading the map on ordinary edits or replacing either draft', async ({ page }) => {
    const requests: string[] = [];
    page.on('request', request => {
        const url = new URL(request.url());
        if (url.protocol === 'https:' || /\/streets\/(?:photos\/|\w+\.json)/.test(url.pathname)) {
            requests.push(url.href);
        }
    });
    await chooseDesign(page, 'street');
    await page.fill('#street-name', 'Lyon');
    await chooseDesign(page, 'nyStreet');
    await page.fill('#street-name', 'Jane');
    await page.click('#library-button');
    await expect(page.locator('#library-grid button').first()).toBeVisible();
    expect(requests).toEqual([]);
    await page.getByRole('group', { name: 'Browse' }).getByRole('button', { name: 'Street map' }).click();
    await expect(page.locator('#corner-dates')).toHaveText('Summer 1938');
    await expect(page.locator('#current-photo .photo-source')).toHaveAttribute('href', 'https://www.loc.gov/item/2017732867/');
    await expect(page.locator('#current-photo .loaded')).toBeVisible();
    await page.click('[data-map-city="sf"]');
    await page.click('#corner-compare');
    const viewer = page.locator('#photo-viewer');
    for (const year of ['1969', '2003']) {
        const entry = viewer.locator('section').filter({ has: page.getByRole('heading', { name: year }) });
        await expect(entry.locator('.loaded')).toBeVisible();
        await expect(entry.locator('.photo-note')).toBeVisible();
    }
    const zoom = viewer.getByRole('button', { name: /Zoom photograph.*2003/ });
    await zoom.press('Enter');
    expect(await zoom.evaluate(el => el.scrollWidth > el.clientWidth || el.scrollHeight > el.clientHeight)).toBe(true);
    await expect(viewer.getByRole('button', { name: /Zoom photograph.*1969/ })).toHaveAttribute('aria-pressed', 'false');
    await zoom.press('Enter');
    await expect(zoom).toHaveAttribute('aria-pressed', 'false');
    await page.keyboard.press('Escape');
    await expect(viewer).toBeHidden();
    await page.fill('#street-query', 'Adler');
    await expect(page.locator('#corner-results button')).toHaveCount(2);
    await page.press('#street-query', 'ArrowDown');
    await page.keyboard.press('Enter');
    await expect(page.locator('#corner-former')).toHaveText('Formerly Adler Place');
    await expect(page.locator('#street-plot')).toBeFocused();
    await page.click('#street-details-toggle');
    await expect(page.locator('#street-details')).toBeHidden();
    await page.keyboard.press('Escape');
    await expect(page.locator('#street-name')).toHaveValue('Jane');
    await chooseDesign(page, 'street');
    await expect(page.locator('#street-name')).toHaveValue('Lyon');
});

test('the map separates two nearby Lombard Street corners and lets the keyboard return to the city', async ({ page }) => {
    await chooseDesign(page, 'street');
    await page.click('#street-map');
    const map = page.locator('#street-plot');
    const group = map.getByRole('button', { name: /Lombard.*corners, zoom in/ });
    await group.click();
    await map.getByRole('button', { name: 'Lombard & Leavenworth' }).click();
    await expect(page.locator('#corner-dates')).toHaveText('2014');
    await map.getByRole('button', { name: 'Lombard & Hyde' }).click();
    await expect(page.locator('#corner-dates')).toHaveText('2022');
    await map.press('Home');
    await expect(group).toBeVisible();
    await group.press('ArrowDown');
    await expect(group).toBeHidden();
    await expect(map).toBeFocused();
    await page.keyboard.press('Home');
    await expect(group).toBeVisible();
    await page.click('#street-list-toggle');
    await expect(page.locator('#corner-list')).toBeVisible();
    await map.focus();
    await expect(page.locator('#corner-list')).toBeHidden();
});

test('a missing photograph or street file leaves search, credit and copying available and can be retried', async ({ page }) => {
    await chooseDesign(page, 'nyStreet');
    await page.route('**/streets/nyc.json', route => route.abort(), { times: 1 });
    await page.route('**/streets/photos/evans-1938.jpg', route => route.abort(), { times: 1 });
    await page.click('#street-map');
    await expect(page.locator('#street-map-status')).toContainText('unavailable');
    await expect(page.locator('#current-photo .unavailable')).toBeVisible();
    await page.fill('#street-query', 'Cornelia');
    await page.press('#street-query', 'Enter');
    await expect(page.locator('#corner-dates')).toHaveText('Undated');
    await expect(page.locator('#current-photo .photo-source')).toHaveAttribute('href', /cornelia-street/);
    await page.click('#edit-photo');
    await expect(page.locator('#street-name')).toHaveValue('Cornelia St');
    await expect(page.locator('#street-cross')).toHaveValue('Bleecker St');
    await page.click('#library-button');
    await page.click('#archive-toggle');
    await expect(page.locator('#street-map-status')).toBeEmpty();
    await page.fill('#street-query', '61st Street');
    await page.press('#street-query', 'Enter');
    await expect(page.locator('#current-photo .loaded')).toBeVisible();
});

test('a late city response cannot replace a reopened street map', async ({ page }) => {
    await chooseDesign(page, 'nyStreet');
    const pending = await page.evaluateHandle(() => {
        const fetch = window.fetch.bind(window);
        const reply = Promise.withResolvers<Response>();
        window.fetch = (url, options) => {
            const address = url instanceof Request ? url.url : String(url);
            if (!address.endsWith('streets/nyc.json')) return fetch(url, options);
            window.fetch = fetch;
            // Simulate a failed response already in flight when the map is closed.
            return reply.promise;
        };
        return () => reply.resolve(new Response(null, { status: 503 }));
    });
    await page.click('#street-map');
    const status = page.locator('#street-map-status');
    await expect(status).toHaveText('Loading streets…');
    await page.click('[data-map-city="sf"]');
    await page.click('#designs-toggle');
    await expect(page.locator('#library-grid button').first()).toBeVisible();
    await page.click('#archive-toggle');
    await expect(page.locator('#current-photo .loaded')).toBeVisible();
    await expect(status).toBeEmpty();
    await pending.evaluate(reply => reply());
    await expect(status).toBeEmpty();
    await expect(page.locator('#corner-dates')).toHaveText('Summer 1938');
});

test('a dated copy keeps its source after a rename, sharing, transit and Undo reset', async ({ page }) => {
    await chooseDesign(page, 'street');
    await page.click('#street-map');
    await page.click('#corner-compare');
    await page.getByRole('button', { name: 'Edit 2003 copy' }).click();
    await expect(page.locator('#street-mount')).toHaveValue('bands');
    await expect(page.locator('#undo-switch')).toBeHidden();
    await page.fill('#street-name', 'Page');
    await page.evaluate(() => {
        Object.defineProperty(navigator, 'clipboard', {
            value: { writeText: (url: string) => { document.body.dataset.link = url; } },
        });
    });
    await page.click('#copy-link');
    const link = (await page.locator('body').getAttribute('data-link'))!;
    await page.goto('about:blank');
    await page.goto(link);
    await chooseDesign(page, 'transit');
    await chooseDesign(page, 'street');
    await page.click('#reset');
    await expect(page.locator('#street-map')).toHaveText('Street map');
    await page.click('#reset');
    await expect(page.locator('#street-name')).toHaveValue('Page');
    await page.click('#street-map');
    await expect(page.locator('#corner-name')).toHaveText('Haight & Ashbury');
    await expect(page.locator('#corner-dates [aria-pressed=true]')).toHaveText('2003');
    await page.click('#edit-photo');
    await expect(page.locator('#street-name')).toHaveValue('Haight');
    await page.click('#street-map');
    await page.getByRole('button', { name: '1969', exact: true }).click();
    await page.click('#edit-photo');
    await expect(page.locator('#street-mount')).toHaveValue('cap');
    await expect(page.locator('#street-name')).toHaveValue('Ashbury');
});

test('Undo a cross-city copy restores the destination fields, including unfinished work and the source', async ({ page }) => {
    await chooseDesign(page, 'street');
    await page.click('#street-map');
    await page.keyboard.press('Escape');
    await chooseDesign(page, 'nyStreet');
    await page.fill('#street-name', 'Jane St');
    await page.click('#library-button');
    await page.click('#archive-toggle');
    await page.click('[data-map-city="sf"]');
    await page.click('#edit-photo');
    await expect(page.locator('#undo-switch')).toBeHidden();
    await page.click('#library-button');
    await expect(page.locator('#library-family')).toHaveValue('street');
    await page.click('#archive-toggle');
    await expect(page.locator('#corner-name')).toHaveText('Haight & Ashbury');
    await page.keyboard.press('Escape');
    await page.fill('#street-name', 'Lyon');
    await page.fill('#street-cross', '');
    await chooseDesign(page, 'nyStreet');
    await page.click('#street-map');
    await page.click('[data-map-city="sf"]');
    await page.getByRole('button', { name: '2003', exact: true }).click();
    await page.click('#edit-photo');
    await expect(page.locator('#street-name')).toHaveValue('Haight');
    const undo = page.getByRole('button', { name: 'Undo copy' });
    await expect(undo).toBeVisible();
    await undo.press('Enter');
    await expect(page.locator('#street-name')).toBeFocused();
    await expect(page.locator('#street-name')).toHaveValue('Lyon');
    await expect(page.locator('#street-cross')).toHaveValue('');
    await expect(page.locator('#street-map')).toContainText('1969');
    await expect(page.locator('#export-button')).toBeDisabled();
    await chooseDesign(page, 'nyStreet');
    await expect(page.locator('#street-name')).toHaveValue('Jane St');
});
