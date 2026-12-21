import { execFileSync } from 'node:child_process';
import { expect, test } from '@playwright/test';
import { catalog } from '../../src/editor/catalog.ts';
import { editableLink } from '../../src/mosaic/links.ts';
import { renderExample } from '../../src/signs/agencies.ts';
import { bayLink } from '../../src/signs/bay/bay-links.ts';
import { signLink } from '../../src/signs/sign-links.ts';
import { streetLink } from '../../src/streets/street.ts';
import { limitPreview } from './preview.ts';

type Mode = '3d' | 'flat';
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

function exampleLink(id: string, mode: Mode, base: string) {
    const entry = catalog.find(item => item.id === id);
    if (!entry) throw new Error('Missing catalog example ' + id);
    const design = renderExample(entry.design, mode);
    if (!('kind' in design)) return editableLink(design, base);
    if (design.kind === 'street') return streetLink(design, base);
    if (design.kind === 'bay') return bayLink(design, base);
    return signLink(design, base);
}

// Keep one WebGL context warm across a group of related designs.
function renderings(title: string, examples: Record<string, string>, mode: Mode = '3d') {
    test(title, async ({ page, baseURL }) => {
        test.setTimeout(Object.keys(examples).length * renderTimeout + 30_000);
        await limitPreview(page, 928);
        let previousLabel: string | null = null;
        for (const [name, id] of Object.entries(examples)) {
            await test.step(id, async () => {
                await page.goto(exampleLink(id, mode, baseURL!));
                // Fragment navigation can finish before the editor sees hashchange.
                // The canvas label changes only after the new frame is drawn.
                await page.waitForFunction(previous => {
                    const sign = document.querySelector('#preview[aria-busy="false"] #sign:not([hidden])');
                    return sign?.ariaLabel && sign.ariaLabel !== previous;
                }, previousLabel, { timeout: renderTimeout });
                await expect(page.locator('#notice')).toBeEmpty();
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
});

renderings('Muni light rail displays', {
    boeing: 'lrv/N outbound',
    breda: 'lrv/N Judah',
    color: 'lrv/N Judah to Ocean Beach',
    siemens: 'lrv/N Ocean Beach',
    interior: 'lrv/Inside the N',
    side: 'lrv/N Caltrain',
    testCar: 'lrv/Muni test car',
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
});

renderings('San Francisco street plates', {
    blue: 'street/Coso Ave',
    raised: 'street/Scott',
    highway: 'street/Octavia',
    aluminum: 'street/Castro',
    modern: 'street/Hickory',
});

renderings('Flat station and street signs', {
    platform: 'station/Times Sq · 42 St',
    raised: 'street/Scott',
}, 'flat');
