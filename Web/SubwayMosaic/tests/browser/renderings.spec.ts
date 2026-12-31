import { readFile } from 'node:fs/promises';
import { expect, test as base, type Page } from '@playwright/test';
import { catalog } from '../../src/editor/catalog.ts';
import type { MosaicLook } from '../../src/mosaic/design.ts';
import { editableLink } from '../../src/mosaic/links.ts';
import { renderExample } from '../../src/signs/agencies.ts';
import { bayLink } from '../../src/signs/bay/bay-links.ts';
import { modern, original } from '../../src/signs/bart/lettering.ts';
import { setLine } from '../../src/signs/lettering.ts';
import { signLink } from '../../src/signs/sign-links.ts';
import { streetLink } from '../../src/streets/links.ts';
import type { Lighting } from '../../src/rendering/lighting.ts';
import { interactionPreview, limitPreview } from './preview.ts';

type Mode = '3d' | 'flat';
interface Preset {
    id: string;
    lighting?: Lighting;
    look?: MosaicLook;
    fullPlatform?: true;
}

type Example = string | Preset;
const renderTimeout = 60_000;

// Catalog links replace the design in place. Keep the editor's WebGL
// context, lighting environment and shader programs warm across groups.
// The standalone lettering specimen still gets its own page.
const test = base.extend<object, { editor: Page }>({
    editor: [async ({ browser }, use) => {
        // The portrait tablet still uses the wide crop that the 928 × 320
        // references exercise. A desktop now fits tools beside the artwork.
        const page = await browser.newPage({ viewport: { width: 820, height: 1180 } });
        await limitPreview(page, 928);
        await use(page);
        await page.close();
    }, { scope: 'worker' }],
});

function exampleLink({ id, lighting, look, fullPlatform }: Preset, mode: Mode, base: string) {
    const entry = catalog.find(item => item.id === id);
    if (!entry) throw new Error('Missing catalog example ' + id);
    const design = renderExample(lighting && 'kind' in entry.design ? { ...entry.design, lighting } : entry.design, mode, look);
    if (!('kind' in design)) return editableLink(fullPlatform ? { ...design, fullPlatform } : design, base);
    if (design.kind === 'street') return streetLink(design, base);
    if (design.kind === 'bay') return bayLink(design, base);
    return signLink(design, base);
}

// Lighting doesn't change the canvas label. Put a different design
// between two lighting presets so we can detect the new frame below.
function renderings(title: string, examples: Record<string, Example>, mode: Mode = '3d') {
    test(title, async ({ editor: page, baseURL }) => {
        test.setTimeout(Object.keys(examples).length * renderTimeout + 30_000);
        // The last frame of the previous group may still be visible.
        let previous = await page.evaluate(() => {
            const sign = document.querySelector('#sign');
            return { label: sign?.ariaLabel, wall: sign?.ariaDescription };
        });
        for (const [name, example] of Object.entries(examples)) {
            const preset = typeof example === 'string' ? { id: example } : example;
            const { id, lighting, look } = preset;
            await test.step([id, lighting, look].filter(Boolean).join(' · '), async () => {
                await page.goto(exampleLink(preset, mode, baseURL!));
                // Fragment navigation can finish before the editor sees hashchange.
                // Several walls at 81 St share the same two number tiles.
                // Both the name and the wall description update after drawing.
                await page.waitForFunction(last => {
                    const sign = document.querySelector('#preview[aria-busy="false"] #sign:not([hidden])');
                    return sign?.ariaLabel && (sign.ariaLabel !== last.label || sign.ariaDescription !== last.wall);
                }, previous, { timeout: renderTimeout });
                await expect(page.locator('#notice')).toBeEmpty();
                if (lighting) await expect(page.locator('#sign-lighting')).toHaveValue(lighting);
                if (look) await expect(page.locator('#mosaic-look :checked')).toHaveValue(look);
                const { label, wall, width, height, png } = await page.locator('#sign').evaluate((canvas: HTMLCanvasElement) => ({
                    label: canvas.ariaLabel, wall: canvas.ariaDescription, width: canvas.width, height: canvas.height,
                    png: canvas.toDataURL('image/png').slice('data:image/png;base64,'.length),
                }));
                previous = { label, wall };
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

// The wide references read the native canvas. At phone size the last
// scaling step can lose the raised TH and the joints behind the bench.
test('46 St lettering and grout at phone size', async ({ page, baseURL }) => {
    test.setTimeout(renderTimeout + 30_000);
    await page.setViewportSize({ width: 393, height: 852 });
    await page.goto(exampleLink({ id: 'mosaic/46 St · 46 St left' }, '3d', baseURL!));
    const sign = page.locator('#preview[aria-busy="false"] #sign:not([hidden])');
    await expect(sign).toHaveAccessibleName(/^3D scene,/, { timeout: renderTimeout });
    expect(await sign.screenshot()).toMatchSnapshot('queensBench-phone.png', { threshold: .1, maxDiffPixels: 0 });
});

// Removing the wall gives the tablet its own light. A wall snapshot
// cannot catch that light washing out the pale joints above the name.
test('Union Square preserves the ivory frame in a transparent Realistic PNG', async ({ page, baseURL }) => {
    // The first proof can start drawing before the wall is unchecked.
    test.setTimeout(2 * renderTimeout + 30_000);
    await interactionPreview(page);
    await page.goto(exampleLink({ id: 'mosaic/14 St – Union Square', look: 'realistic' }, '3d', baseURL!));
    await page.locator('#export-button').click();
    await page.getByLabel('Include surrounding wall').uncheck();
    await page.getByLabel('1,024', { exact: true }).check();
    const pending = page.waitForEvent('download');
    await page.getByRole('button', { name: 'Download PNG' }).click();
    const download = await pending;
    const png = await readFile(await download.path());
    expect(png).toMatchSnapshot('union-realistic-transparent.png', { threshold: .1, maxDiffPixels: 0 });
});

renderings('IND Eighth Avenue', {
    inwood: 'mosaic/Inwood · 207 after 1999',
    upper145: 'mosaic/145 St · Upper level',
    amsterdam: 'mosaic/163 St · Ventilation grilles',
    cathedral: 'mosaic/Cathedral Pkwy · 110 Street exit',
    harlem: 'mosaic/135 St · 137 Street left',
    centralPark: 'mosaic/96 St · 97 Street exit',
    overlook: 'mosaic/190 St · Arched recess',
    fortWashington: 'mosaic/181 St · Fort Washington',
});

renderings('IND Eighth Avenue · Midtown', {
    columbusCircle: 'mosaic/Columbus Circle · Inlaid 59',
    portAuthority: 'mosaic/42 St · High inlay',
    fiftyJunction: 'mosaic/50 St · 52 Street exit',
    doubleArrow: 'mosaic/50 St · Double arrow',
    orchid: 'mosaic/42 St · Original orchid',
    stackedExits: 'mosaic/42 St · Lower platform, stacked exits',
    chelsea: 'mosaic/23 St',
    miniature23: 'mosaic/23 St · Miniature',
    chelseaGate: { id: 'mosaic/23 St · Iron gate' },
    mezzanine14: 'mosaic/14 St · Miniature',
    track14: 'mosaic/14 St · Track wall',
});

renderings('IND West 4 St', {
    westUpper: 'mosaic/West 4 St · Upper level',
    westUpperRecess: 'mosaic/West 4 St · Upper recess',
    westStep: 'mosaic/West 4 St · Lower step',
    westLowerRecess: 'mosaic/West 4 St · Lower recess',
    westPlatform: 'mosaic/West 4 St · Across the platform',
});

renderings('IND Spring Street', {
    springSouth: 'mosaic/Spring St · South end · Original',
    springNorth: 'mosaic/Spring St · North end · Replacement',
    springCharlton: 'mosaic/Spring St · Downtown in 2018',
    springVandam: 'mosaic/Spring St · Vandam in 2007',
    springRight: 'mosaic/Spring St · Right arrow in 1999',
    springGate: 'mosaic/Spring St · Gate in 2009',
    springUptown: 'mosaic/Spring St · Uptown trains',
    springDowntown: 'mosaic/Spring St · Downtown trains',
    springPairs: 'mosaic/Spring St · Twin lights',
    springPlatform: 'mosaic/Spring St · Platform underpass',
});

renderings('IND Canal Street', {
    canalBlue: 'mosaic/Canal St · Blue frame',
    canalExpress: 'mosaic/Canal St · Between the tracks',
    canalUptown: 'mosaic/Canal St · Uptown',
    canalStep: 'mosaic/Canal St · Step in 1999',
    canalLayers: 'mosaic/Canal St · Two layers in 2013',
    canalSeam: 'mosaic/Canal St · Open joint in 2011',
    canalStriped: 'mosaic/Canal St · Striped board in 2007',
});

renderings('IND Chambers Street', {
    chambersLights: 'mosaic/Chambers St · Platform lights',
    chambersStep: 'mosaic/Chambers St · Red reflection',
    chambersTen: 'mosaic/Chambers St · Ten cars in 1998',
});

renderings('IND Hudson Terminal', {
    hudsonTerminal: 'mosaic/World Trade Center · H and M in 1971',
    hudsonPrune: 'mosaic/World Trade Center · H and M in 1997',
    hudsonRetile: 'mosaic/World Trade Center · Retiling in 1998',
});

renderings('IND Church passage', {
    churchWire: 'mosaic/World Trade Center · St Pauls Church in 1998',
    churchEyes: 'mosaic/World Trade Center · St Pauls Church in 1999',
});

renderings('IND Broadway–Nassau', {
    nassauAmber: 'mosaic/Broadway–Nassau · Train shadow in 1990',
    nassauReturn: 'mosaic/Broadway–Nassau · At the corner in 1999',
    nassauLong: 'mosaic/Broadway–Nassau · Long wall in 2009',
});

renderings('IND Fulton St retile', {
    fultonTail: 'mosaic/Fulton St · Tail light in August 2010',
    fultonReturn: 'mosaic/Fulton St · New tiles in December 2010',
    fultonRecess: 'mosaic/Fulton St · Striped wall in 2019',
});

renderings('IND Fulton St porcelain', {
    fultonHook: 'mosaic/Fulton St · Yellow pipe in 2015',
    fultonLilac: 'mosaic/Fulton St · Lilac band in 2024',
    fultonBrace: 'mosaic/Fulton St · Wall bracket in 2025',
});

renderings('IND High St platform', {
    highBand: 'mosaic/High St · Purple band in 1999',
    highTubes: 'mosaic/High St · Lamps in 2007',
    highBracket: 'mosaic/High St · Track bracket in 2009',
    highClose: 'mosaic/High St · Close-up in 2021',
});

renderings('IND High St street exits', {
    exitsEarly: 'mosaic/High St · Street exits in 2009',
    exits: 'mosaic/High St · Street exits in 2019',
    fulton: 'mosaic/High St · Fulton St close-up',
    adams: 'mosaic/High St · Adams St close-up',
});

renderings('IND High St landings', {
    cranberry: 'mosaic/High St · Fulton by Cranberry St',
    george: 'mosaic/High St · Hotel St. George',
    adamsBench: { id: 'mosaic/High St · Adams St bench', fullPlatform: true },
});

renderings('IND High St track markers', {
    high819: 'mosaic/High St · 819+00 in 2012',
    high818: 'mosaic/High St · 818+50 in 2024',
    high820: 'mosaic/High St · 820+00 in 2026',
});

renderings('IND Jay Street', {
    jaySelector: 'mosaic/Jay St · Route selector',
    jayDoor: 'mosaic/Jay St · Money train door',
    jayStripes: 'mosaic/Jay St · Warning stripes',
    jayPipes: 'mosaic/Jay St · Exposed pipes',
    jayColumns: { id: 'mosaic/Jay St · Rebuilt caption', fullPlatform: true },
});

renderings('IND Penn Station', {
    penn: 'mosaic/34 St – Penn Station',
    pennLights: 'mosaic/34 St · Across the tracks',
    pennEarly: 'mosaic/34 St · Penn in 1999',
    numbers1999: 'mosaic/34 St · 34 in 1999',
    numbers2007: 'mosaic/34 St · 34 in 2007',
    garden: 'mosaic/34 St · Madison Square Garden right',
    thirtyThird: 'mosaic/34 St · 33 Street exit',
});

renderings('IND mezzanine arrows', {
    toManhattan: 'mosaic/65 St · Manhattan and Brooklyn',
    steinwayStairs: 'mosaic/Steinway St · Manhattan and Brooklyn',
    steinwayJamaica: 'mosaic/Steinway St · Jamaica',
    steinwayStairwell: 'mosaic/Steinway St · Jamaica stairwell',
    toBrooklyn: 'mosaic/Greenpoint Av · Brooklyn',
    northSide: 'mosaic/Woodhaven Blvd · 60 Av and 92 St',
    rampRoad: 'mosaic/Court Sq · 45 Road right',
    courtRamp: 'mosaic/Court Sq · Ramp to the 7',
    exit21: 'mosaic/21 St · Street exit',
    toJamaica: 'mosaic/Nassau Av · Long Island City',
});

renderings('IND Crosstown platforms', {
    crosstown21: 'mosaic/21 St · Stepped band',
    greenpoint: 'mosaic/Greenpoint Av · North end',
    metropolitanTransfer: 'mosaic/Metropolitan Av · Right transfer',
    broadwayExit: 'mosaic/Broadway · Platform exit',
    broadwayFrames: 'mosaic/Broadway · Transposed letters',
    myrtleShadow: 'mosaic/Myrtle–Willoughby · Channel shadow',
    bedford: 'mosaic/Bedford–Nostrand · Bedford',
    classonSeat: 'mosaic/Classon Av · Wood bench',
    clintonDirectory: 'mosaic/Clinton–Washington · Schools in 1999',
    fultonPanel: 'mosaic/Fulton St · Low exit',
    fultonCaptions: 'mosaic/Fulton St · Short captions',
    fultonBench: 'mosaic/Fulton St · Queens-bound',
});

renderings('81 St Museum of Natural History', {
    museumStreet: 'mosaic/81 St · Street exit',
    museumExit: 'mosaic/81 St · Museum exit',
    lizard: 'mosaic/81 St · Lizard',
    quail: 'mosaic/81 St · Quail',
    salamanders: 'mosaic/81 St · Salamanders',
    coelophysis: 'mosaic/81 St · Coelophysis',
    museumPlatform: { id: 'mosaic/81 St · Museum exit', fullPlatform: true },
});

renderings('Early IRT glass', {
    broadwayName: 'mosaic/72 St · Lettering adaptation',
    panelSteel: { id: 'mosaic/72 St · Historic panel', fullPlatform: true },
    columbiaExit: 'mosaic/Columbia University',
    columbiaSeal: { id: 'mosaic/Columbia University · Seal', fullPlatform: true },
    lafayette: 'mosaic/Spring St',
    springShield: { id: 'mosaic/Spring St', fullPlatform: true },
    springIrtArrow: 'mosaic/Spring St · Exit arrow',
    wallGreen: 'mosaic/Wall St',
    wallStockade: { id: 'mosaic/Wall St · Stockade', fullPlatform: true },
    circleGlass: 'mosaic/Columbus Circle',
    circlePier: { id: 'mosaic/Columbus Circle · Number pier', fullPlatform: true },
    circleBeam: { id: 'mosaic/Columbus Circle', fullPlatform: true },
});

renderings('Queens Boulevard · Grand Avenue', {
    grand54: 'mosaic/Grand Av – Newtown',
    grandRight: 'mosaic/Grand Av · 54 Av right',
    grandBroadway: { id: 'mosaic/Grand Av · Broadway left', fullPlatform: true },
    grandBench: { id: 'mosaic/Grand Av · Broadway bench', fullPlatform: true },
    grandStep: 'mosaic/Grand Av · Stepped band',
    grandPatch: 'mosaic/Grand Av · Name tablet',
});

renderings('Platform tablet details', {
    circleFans: 'mosaic/Columbus Circle · Faience',
    circleShips: 'mosaic/Columbus Circle · Vine cornice',
    canalBroadway: 'mosaic/Canal St',
    canalBridge: 'mosaic/Canal St · Manhattan Bridge',
    montrose: 'mosaic/Montrose Av',
    sheridan: 'mosaic/Christopher St – Sheridan Sq',
    sheridanPlatform: { id: 'mosaic/Christopher St – Sheridan Sq', fullPlatform: true },
});

renderings('MTA mosaics and enamel plates', {
    prince: 'mosaic/Prince St',
    eighth: 'mosaic/8 Av · L',
    lorimer: 'mosaic/Lorimer St · Crosstown transfer',
    bushwick: 'mosaic/Bushwick Av · Pillar',
    panel: 'mosaic/72 St · Historic panel',
    bleecker: 'mosaic/Bleecker St',
    steinway: 'mosaic/Steinway St',
    conductorBoard: 'mosaic/Steinway St · 34 Av right',
    steinwayPatch: 'mosaic/Steinway St · 1999 repair',
    steinwayPlatform: 'mosaic/Steinway St · 2009 platform',
    fortySix: 'mosaic/46 St',
    patchedExit: 'mosaic/46 St · Patched exit',
    queensBench: 'mosaic/46 St · 46 St left',
    shortReflection: 'mosaic/46 St · 46 St in 2003',
    mcclellan: 'mosaic/167 St · McClellan St',
    concourseBench: 'mosaic/167 St · 167 St exit',
    concourseBrick: 'mosaic/170 St',
    stairArrow: 'mosaic/170 St · Double arrow',
    elmhurst: 'mosaic/Elmhurst Av · City Hospital',
    queensPlaza: 'mosaic/Queens Plaza',
    monastery: 'mosaic/179 St · Monastery and Retreat House',
    jamaica: 'mosaic/179 St · Platform ribbons',
    fifth: 'mosaic/5 Av · 53 St lower platform',
    museum: 'mosaic/81 St – Museum of Natural History',
    enamel: 'mosaic/50 St · West End',
    woodside: 'mosaic/61 St · Woodside',
});

renderings('Alternate mosaic looks', {
    princeRealistic: { id: 'mosaic/Prince St', look: 'realistic' },
    princePlatform: 'mosaic/Prince St · Bench',
    steinwayIllustration: { id: 'mosaic/Steinway St', look: 'illustration' },
    woodsideIllustration: { id: 'mosaic/61 St · Woodside', look: 'illustration' },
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

renderings('New York street plates', {
    cornelia: 'nyStreet/Cornelia St',
    nyHumpback: 'nyStreet/E. 3rd St',
    broadway: 'nyStreet/Broadway',
    nyMetropolitan: 'nyStreet/Metropolitan Av',
    districtNight: { id: 'nyStreet/Cornelia St', lighting: 'night' },
    greenNight: { id: 'nyStreet/Fulton St', lighting: 'night' },
});

renderings('Street intersections', {
    scottCorner: 'street/Scott & O’Farrell',
    haightCorner: 'street/Haight & Ashbury',
    villageCorner: 'nyStreet/Cornelia St & Bleecker St',
    eastVillage: 'nyStreet/E. 3rd St & 1st Ave',
});

renderings('Flat station and street signs', {
    scottCorner: 'street/Scott & O’Farrell',
    platform: 'station/Times Sq · 42 St',
    raised: 'street/Scott',
    district: 'nyStreet/Cornelia St',
    nyWebb: 'nyStreet/Webb Av',
    nyColden: 'nyStreet/Colden St',
    nySheepshead: 'nyStreet/Sheepshead Bay Rd',
    nyRichmond: 'nyStreet/Richmond Av',
}, 'flat');
