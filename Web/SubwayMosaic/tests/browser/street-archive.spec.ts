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
        if (new URL(request.url()).pathname.includes('/streets/')) requests.push(request.url());
    });
    await chooseDesign(page, 'street');
    await page.fill('#street-name', 'Lyon');
    await chooseDesign(page, 'nyStreet');
    await page.fill('#street-name', 'Jane');
    await page.click('#library-button');
    await expect(page.locator('#library-grid button').first()).toBeVisible();
    expect(requests.filter(url => /streets\/(?:photos|\w+\.json)/.test(url))).toEqual([]);
    await page.getByRole('group', { name: 'Browse' }).getByRole('button', { name: 'Street map' }).click();
    await expect(page.locator('#corner-dates')).toHaveText('Summer 1938');
    await expect(page.locator('#current-photo .photo-source')).toHaveAttribute('href', 'https://www.loc.gov/item/2017732867/');
    await expect(page.locator('#current-photo .loaded')).toBeVisible();
    await page.click('[data-map-city="sf"]');
    await page.click('#corner-compare');
    const viewer = page.locator('#photo-viewer');
    await expect(viewer.locator('h3')).toHaveText(['1969', '2003']);
    await expect(viewer.locator('.loaded')).toHaveCount(2);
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
    await expect(page.locator('#current-photo .loaded')).toBeVisible();
});
