import { execFileSync } from 'node:child_process';
import { expect, test } from '@playwright/test';
import { catalog } from '../../src/editor/catalog.ts';
import { editableLink } from '../../src/mosaic/links.ts';
import { bayExample, bayStyle, renderExample } from '../../src/signs/agencies.ts';
import { bayLink } from '../../src/signs/bay/bay-links.ts';
import { modern, original } from '../../src/signs/bart/lettering.ts';
import { setLine } from '../../src/signs/lettering.ts';
import { signLink } from '../../src/signs/sign-links.ts';
import { streetLink } from '../../src/streets/street.ts';
import type { Lighting } from '../../src/rendering/lighting.ts';
import { limitPreview } from './preview.ts';

type Mode = '3d' | 'flat';
type Example = string | { id: string; lighting: Lighting };
const renderTimeout = 60_000;

// Actions checks out LFS pointers. Fetch only these references, and only
// when the rendering suite actually runs. Local comparisons stay offline.
test.beforeAll(() => {
    if (process.env.GITHUB_ACTIONS === 'true') {
        execFileSync('git', ['lfs', 'pull', '--include=SubwayMosaic/tests/browser/__Snapshots__/*.png', '--exclude='], {
            stdio: 'inherit',
        });
    }
});

function exampleLink(id: string, mode: Mode, base: string, lighting?: Lighting) {
    const entry = catalog.find(item => item.id === id);
    if (!entry) throw new Error('Missing catalog example ' + id);
    const design = renderExample(lighting ? { ...entry.design, lighting } : entry.design, mode);
    if (!('kind' in design)) return editableLink(design, base);
    if (design.kind === 'street') return streetLink(design, base);
    if (design.kind === 'bay') return bayLink(design, base);
    return signLink(design, base);
}

// Keep one WebGL context warm across a group of related designs.
// Lighting doesn't change the canvas label. Put a different design
// between two lighting presets so we can detect the new frame below.
function renderings(title: string, examples: Record<string, Example>, mode: Mode = '3d') {
    test(title, async ({ page, baseURL }) => {
        test.setTimeout(Object.keys(examples).length * renderTimeout + 30_000);
        await limitPreview(page, 928);
        let previousLabel: string | null = null;
        for (const [name, example] of Object.entries(examples)) {
            const { id, lighting } = typeof example === 'string' ? { id: example } : example;
            await test.step(lighting ? id + ' · ' + lighting : id, async () => {
                await page.goto(exampleLink(id, mode, baseURL!, lighting));
                // Fragment navigation can finish before the editor sees hashchange.
                // The canvas label changes only after the new frame is drawn.
                await page.waitForFunction(previous => {
                    const sign = document.querySelector('#preview[aria-busy="false"] #sign:not([hidden])');
                    return sign?.ariaLabel && sign.ariaLabel !== previous;
                }, previousLabel, { timeout: renderTimeout });
                await expect(page.locator('#notice')).toBeEmpty();
                if (lighting) {
                    const control = id.startsWith('mosaic/') ? '#tile-lighting' : '#sign-lighting';
                    await expect(page.locator(control)).toHaveValue(lighting);
                }
                const { label, width, height, png } = await page.locator('#sign').evaluate((canvas: HTMLCanvasElement) => ({
                    label: canvas.ariaLabel, width: canvas.width, height: canvas.height,
                    png: canvas.toDataURL('image/png').slice('data:image/png;base64,'.length),
                }));
                previousLabel = label;
                expect([width, height]).toEqual([928, 320]);
                if (mode === '3d') expect(label).toMatch(/^3D scene,|, 3D close-up,|, LED display, straight on,/);
                else await expect(page.locator('#wall')).toContainClass('flat');
                expect.soft(Buffer.from(png, 'base64'), id).toMatchSnapshot(`${name}-${mode}.png`, {
                    threshold: 0.1, maxDiffPixels: 0,
                });
            });
        }
    });
}

renderings('MTA mosaics and enamel plates', {
    prince: 'mosaic/Prince St',
    panel: 'mosaic/72 St · Historic panel',
    bleecker: 'mosaic/Bleecker St',
    museum: 'mosaic/81 St – Museum of Natural History',
    woodsideNight: { id: 'mosaic/61 St · Woodside', lighting: 'night' },
    enamel: 'mosaic/50 St · West End',
    woodside: 'mosaic/61 St · Woodside',
});

renderings('MTA station and commuter rail signs', {
    entrance: 'station/59 St · Columbus Circle',
    platform: 'station/Times Sq · 42 St',
    column: 'station/72 St · Broadway',
    wayfinding: 'wayfinding/72 St · Local & Express',
    lirr: 'lirr/Mastic – Shirley',
    north: 'north/Katonah',
});

renderings('Muni stations, streetcars and cable cars', {
    market: 'metro/Powell',
    central: 'metro/Chinatown - Rose Pak',
    castro: 'column/Castro',
    pcc: 'streetcar/F Market to Castro',
    cable: 'stop/Powell & Hyde',
    pccNight: { id: "streetcar/F Market to Fisherman's Wharf", lighting: 'night' },
    centralNight: { id: 'metro/Chinatown - Rose Pak', lighting: 'night' },
});

renderings('Muni light rail displays', {
    boeing: 'lrv/N outbound',
    breda: 'lrv/N Judah',
    color: 'lrv/N Judah to Ocean Beach',
    siemens: 'lrv/N Ocean Beach',
    interior: 'lrv/Inside the N',
    side: 'lrv/N Caltrain',
    testCar: 'lrv/Muni test car',
    colorSide: { id: 'lrv/L Taraval', lighting: 'night' },
    interiorNight: { id: 'lrv/Inside the N', lighting: 'night' },
    siemensNight: { id: 'lrv/N Ocean Beach', lighting: 'night' },
});

test('BART lettering fits around exit signs, airport markers and neighboring lines', async ({ page }) => {
    // Measure the drawn contours in a standalone export, without the camera.
    async function bounds(id: string, name: string, line = '', detail = '', option?: string) {
        const style = bayStyle(id);
        const design = bayExample(style);
        const panel = style.render({ ...design, name, line, detail, option: option ?? design.option }, () => {
            throw new Error('Unexpected local type');
        });
        await page.setContent(`<body style="margin:0"><svg width="${panel.width}" height="${panel.height}">${panel.face}</svg>`);
        return page.locator('svg g:has(> title)').evaluateAll(groups => groups.map(group => {
            const { top, bottom, left, right } = group.getBoundingClientRect();
            return { top, bottom, left, right };
        }));
    }
    const [powell] = await bounds('bart-lightbox', 'Powell');
    expect((powell.right - powell.left) / 640).toBeCloseTo(.26, 2);
    const [exits] = await bounds('bart-lightbox', 'Dublin / Pleasanton');
    const [plain] = await bounds('bart-lightbox', 'Dublin / Pleasanton', '', '', 'Name only');
    expect(exits.left).toBeGreaterThan(111);
    expect(exits.right).toBeLessThan(656 - 111);
    expect(plain.left).toBeLessThan(exits.left);
    const [first, second] = await bounds('bart-eye', 'King', '', 'JOSÉ');
    expect(first.bottom).toBeLessThan(second.top);
    const [, near] = await bounds('bart-platform', 'Daly City', '1');
    const [, far] = await bounds('bart-platform', 'Daly City, Millbrae', '1');
    expect(near.left).toBeLessThan(far.left);
    const [upper, lower] = await bounds('bart-platform', 'Fremont', '', 'Richmond', 'Right');
    expect(upper.right).toBeCloseTo(lower.right);
    const [left] = await bounds('bart-transfer', 'Richmond', '', '', 'Left first');
    const [right] = await bounds('bart-transfer', 'Richmond', '', '', 'Right first');
    expect(left.left).toBeCloseTo(600 - right.right);
    const [, airport, , destination] = await bounds('bart-platform', 'Antioch', '2', 'SAN JOSÉ');
    expect(airport.left).toBeGreaterThan(destination.right);
    for (const letter of ['É', 'g', '1']) {
        const [badge] = await bounds('bart-platform', 'Daly City', letter, '');
        expect(badge.top).toBeGreaterThan(21);
        expect(badge.bottom).toBeLessThan(85);
    }
});

// Check the alphabet outside the scene so a small counter or accent
// doesn't disappear into texture filtering at the editor's preview scale.
test('BART lettering at a common cap height', async ({ page }) => {
    const rows = [
        [modern, 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'],
        [modern, 'abcdefghijklmnopqrstuvwxyz'],
        [modern, '0123456789   San José · Peña & 24th'],
        [original, 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'],
        [original, '0123456789   LAKE MERRITT'],
    ] as const;
    const lines = rows.map(([alphabet, value], i) =>
        setLine(alphabet, value, 34, () => { throw new Error('Missing outline for ' + value); })
            .draw(24, 60 + 68 * i, i < 3 ? '#15171a' : '#fffef7', 'start'));
    await page.setContent(`<svg width="1056" height="356" xmlns="http://www.w3.org/2000/svg">
        <rect width="1056" height="356" fill="#fffef7"/>
        <rect y="213" width="1056" height="143" fill="#15171a"/>${lines.join('')}</svg>`);
    expect(await page.locator('svg').screenshot()).toMatchSnapshot('bart-lettering.png', { threshold: .1, maxDiffPixels: 0 });
});

renderings('BART platforms, trains and arrivals', {
    stripe: 'stripe/Powell',
    eye: 'stripe/Powell Street Station',
    classic: 'lightbox/Powell · 1973',
    lightbox: 'lightbox/Powell · Lightbox',
    destinations: 'bartWay/Daly City · SFO',
    transfer: 'bartWay/Fremont and Richmond',
    train: 'bartTrain/Daly City · Blue Line',
    arrivals: 'bartArrivals/Millbrae · Caltrain',
    lightboxNight: { id: 'lightbox/Powell · Lightbox', lighting: 'night' },
    wayNight: { id: 'bartWay/Daly City · SFO', lighting: 'night' },
    stripeNight: { id: 'stripe/Powell', lighting: 'night' },
    trainNight: { id: 'bartTrain/San Bruno · Red Line', lighting: 'night' },
});

renderings('San Francisco street plates', {
    blue: 'street/Coso Ave',
    raised: 'street/Scott',
    highway: 'street/Octavia',
    aluminum: 'street/Castro',
    modern: 'street/Hickory',
    raisedNight: { id: 'street/Scott', lighting: 'night' },
    modernNight: { id: 'street/Hickory', lighting: 'night' },
});

renderings('Flat station and street signs', {
    platform: 'station/Times Sq · 42 St',
    raised: 'street/Scott',
}, 'flat');
