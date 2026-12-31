import { expect, test } from '@playwright/test';
import { countBells, trackErrors, viewPixels, waitForDrive } from './start.ts';

test('the Russvern switch changes the map at rest and routes a moving tram onto Michelangelo Court', async ({ page }) => {
    const errors = trackErrors(page);
    await page.goto('/');
    await waitForDrive(page);
    const sign = page.locator('#switch');
    await expect(sign).toBeHidden();
    await page.keyboard.press('g');
    await page.locator('#select-siemens').click();
    await page.keyboard.press('m');
    await page.locator('#destinations').selectOption({ label: 'Russvern Drive' });
    await expect(sign).toHaveAccessibleName('Change track, Left to Russvern Drive');
    await expect(sign).toHaveAccessibleDescription(/^\d+ m$/);
    await expect(page.locator('#street')).toHaveText('Russvern Drive');
    const radar = page.locator('#radar');
    const route = await radar.evaluate((map: HTMLCanvasElement) => map.toDataURL());
    await page.keyboard.press('ArrowRight');
    await expect(sign).toHaveAccessibleName('Change track, Right to Michelangelo Court');
    await expect.poll(() => radar.evaluate((map: HTMLCanvasElement) => map.toDataURL())).not.toBe(route);
    await page.keyboard.press('x');
    await expect(page.locator('#branch')).toHaveText('Russvern Drive');
    await page.keyboard.down('w');
    await expect(page.locator('#speed')).not.toHaveText('0');
    await page.keyboard.down('d');
    await expect(page.locator('#branch')).toHaveText('Michelangelo Court');
    await expect(page.locator('#street')).toHaveText('Michelangelo Court', { timeout: 45000 });
    await page.keyboard.up('d');
    await page.keyboard.up('w');
    await page.keyboard.press('m');
    await page.locator('#rail-mode').click();
    await expect(sign).toBeHidden();
    await page.keyboard.press('r');
    await expect(sign).toBeHidden();
    await page.keyboard.press('m');
    await page.locator('#rail-mode').click();
    await expect(sign).toBeVisible();
    await page.keyboard.press('g');
    await page.locator('#select-opel').click();
    await expect(sign).toBeHidden();
    expect(errors).toEqual([]);
});

test('the static build drives, releases held controls on pause and recovers from context loss', async ({ page }) => {
    const errors = trackErrors(page);
    // Keep the paint sample and the initial H switch in daylight year-round.
    await page.clock.setFixedTime(new Date('2026-03-30T14:41:00Z'));
    await page.goto('/');
    const speed = async () => Number(await page.locator('#speed').textContent());
    const menu = page.getByRole('dialog');
    await waitForDrive(page);
    await expect(page.locator('#street')).toHaveText('Michelangelo Court');

    const pixels = await viewPixels(page, [34, 50, 36, 27]);
    let blue = 0;
    for (let i = 0; i < pixels.length; i += 4) {
        if (pixels[i + 2] > 126 && pixels[i + 1] > pixels[i] * 1.6 && pixels[i + 2] > pixels[i] * 2) blue++;
    }
    expect(blue).toBeGreaterThan(50);
    await page.keyboard.down('w');
    await expect.poll(speed).toBeGreaterThan(10);
    await page.keyboard.press('Escape');
    await expect(menu).toBeVisible();
    const paused = await speed();
    await page.getByRole('button', { name: 'Resume drive' }).click();
    // A stuck throttle can also drop the speed to zero by hitting a wall later.
    // Inspect the first change after resuming, while the key is still down.
    const changed = await page.waitForFunction(before => {
        const value = document.querySelector('#speed')!.textContent;
        return Number(value) !== before && value;
    }, paused);
    expect(Number(await changed.jsonValue())).toBeLessThan(paused);
    await page.keyboard.up('w');

    await page.keyboard.down('ArrowDown');
    await expect(page.locator('#gear')).toHaveText('R');
    await page.keyboard.up('ArrowDown');
    await page.keyboard.down('Space');
    await expect(page.locator('#gear')).toHaveText('N');
    await page.keyboard.up('Space');
    await page.keyboard.press('c');
    await expect(page.locator('#toast')).toHaveText('Hood view');
    await page.keyboard.press('h');
    await expect(page.locator('#beams')).toBeVisible();

    await page.locator('#view').evaluate((canvas: HTMLCanvasElement) => {
        canvas.getContext('webgl2')!.getExtension('WEBGL_lose_context')!.loseContext();
    });
    const retry = page.getByRole('button', { name: 'Try again' });
    await expect(retry).toBeVisible();
    await page.keyboard.press('m');
    await expect(menu).not.toBeVisible();
    await retry.click();
    await waitForDrive(page);
    expect(errors).toEqual([]);
});

test('the destination picker updates the street and panorama links after a jump', async ({ page }) => {
    const errors = trackErrors(page);
    await page.goto('/');
    await waitForDrive(page);
    const menu = page.getByRole('dialog');
    const radar = () => page.locator('#radar').evaluate((canvas: HTMLCanvasElement) => {
        const { width, height } = canvas;
        const { data } = canvas.getContext('2d')!.getImageData(0, 0, width, height);
        let water = 0, paths = 0;
        for (let i = 0; i < data.length; i += 4) {
            const rgb = (data[i] << 16) | (data[i + 1] << 8) | data[i + 2];
            if (rgb === 0x449fb6) water++;
            if (rgb === 0x8ccebd) paths++;
        }
        return { water, paths };
    });
    const start = await radar();
    expect(start.paths).toBeGreaterThan(0);
    await page.keyboard.press('m');
    const destinations = page.getByLabel('Choose a destination');
    // The menu shortcut must not intercept native type-ahead in the picker.
    await destinations.press('m');
    await expect(menu).not.toBeVisible();
    // WebKit can deliver a final pointerleave after the dialog closes.
    await page.locator('#map').dispatchEvent('pointerleave');
    await expect(page.locator('#street')).toHaveText('Mulligan’s Grocery');
    await page.keyboard.press('m');
    await destinations.selectOption('Roger Stevens & Fourth Line');
    await expect(page.locator('#street')).toHaveText('Fourth Line Road');
    await page.keyboard.press('m');
    const link = page.getByRole('link', { name: /Street View/ });
    const panorama = new URL((await link.getAttribute('href'))!);
    expect(panorama.origin + panorama.pathname).toBe('https://www.google.com/maps/@');
    expect(panorama.searchParams.get('map_action')).toBe('pano');
    // The lights are southwest of the court. The car faces southeast here.
    const [lat, lon] = panorama.searchParams.get('viewpoint')!.split(',').map(Number);
    expect(lat).toBeCloseTo(45.13167, 4);
    expect(lon).toBeCloseTo(-75.71639, 4);
    expect(Number(panorama.searchParams.get('heading'))).toBeCloseTo(139, 0);
    await expect(link).toHaveAttribute('target', '_blank');
    const apple = page.getByRole('link', { name: /Look Around/ });
    const lookAround = new URL((await apple.getAttribute('href'))!);
    expect(lookAround.origin + lookAround.pathname).toBe('https://maps.apple.com/look-around');
    expect(lookAround.searchParams.get('coordinate')).toBe(panorama.searchParams.get('viewpoint'));
    await expect(apple).toHaveAttribute('rel', 'noopener noreferrer');
    await destinations.selectOption('North Gower/Marlborough Public School');
    await expect(page.locator('#street')).toHaveText('North Gower P.S.');
    await page.keyboard.press('m');
    await expect(apple).not.toHaveAttribute('href', lookAround.href);
    await destinations.selectOption('Alfred Taylor Recreation Centre');
    await expect(page.locator('#street')).toHaveText('Alfred Taylor Recreation Centre');
    // The smallest desktop widths with the keys visible have the least room.
    await page.setViewportSize({ width: 1052, height: 660 });
    const place = (await page.locator('#street').boundingBox())!;
    const keys = (await page.locator('#hints').boundingBox())!;
    expect(place.x + place.width).toBeLessThan(keys.x);
    await page.keyboard.press('m');
    await destinations.selectOption('Stevens Creek');
    await expect(page.locator('#street')).toHaveText('Stevens Creek');
    expect((await radar()).water).toBeGreaterThan(start.water * 2);
    await page.keyboard.press('m');
    await destinations.selectOption('Russvern Drive');
    await expect(menu).not.toBeVisible();
    await expect(page.locator('#street')).toHaveText('Russvern Drive');
    await page.keyboard.press('r');
    await expect(page.locator('#street')).toHaveText('Michelangelo Court');
    // A leaked round line cap on the next tile would close the gaps
    // between sidewalk dashes. Check the same street after several jumps.
    expect(await radar()).toEqual(start);
    expect(errors).toEqual([]);
});

test('wet pavement and Stevens Creek render without floating-point colour attachments', async ({ page }) => {
    const errors = trackErrors(page);
    // Mobile WebGL 2 contexts can expose float textures for sampling but
    // reject them as render targets for the car or water reflections.
    await page.addInitScript(() => {
        const gl = WebGL2RenderingContext.prototype;
        const get: (this: WebGL2RenderingContext, name: string) => unknown = Reflect.get(gl, 'getExtension');
        Object.defineProperty(gl, 'getExtension', {
            value(this: WebGL2RenderingContext, name: string) {
                if (name === 'EXT_color_buffer_float' || name === 'EXT_color_buffer_half_float') return null;
                return get.call(this, name);
            },
        });
    });
    const view = page.locator('#view');
    const error = () => view.evaluate((canvas: HTMLCanvasElement) => canvas.getContext('webgl2')!.getError());
    await page.goto('/');
    await waitForDrive(page);
    expect(await error()).toBe(0);
    await page.keyboard.press('t');
    await page.getByRole('radio', { name: 'Night' }).check();
    await page.getByRole('radio', { name: 'Rain', exact: true }).check();
    await page.keyboard.press('t');
    // Tyre spray first draws at 3 m/s. A parked rain preview exercises
    // the falling drops but leaves the spray program uncompiled.
    await page.keyboard.down('w');
    await expect.poll(async () => Number(await page.locator('#speed').textContent())).toBeGreaterThan(12);
    await page.keyboard.up('w');
    expect(await error()).toBe(0);
    await page.keyboard.press('m');
    await page.getByLabel('Choose a destination').selectOption('Stevens Creek');
    await expect(page.locator('#street')).toHaveText('Stevens Creek');
    expect(await error()).toBe(0);
    await page.keyboard.press('t');
    await expect(page.getByRole('radio', { name: 'Rain', exact: true })).toBeChecked();
    await page.getByRole('radio', { name: 'After rain' }).check();
    await page.getByRole('radio', { name: 'Clear' }).check();
    await page.keyboard.press('t');
    await expect(page.getByRole('dialog')).toBeHidden();
    expect(await error()).toBe(0);
    expect(errors).toEqual([]);
});

test('a failed first model allocation keeps the current drive and can be retried', async ({ page }) => {
    const errors: string[] = [];
    page.on('pageerror', error => errors.push(error.message));
    await page.goto('/');
    await waitForDrive(page);
    await page.keyboard.press('g');
    await page.evaluate(() => {
        const original: HTMLCanvasElement['getContext'] = Reflect.get(HTMLCanvasElement.prototype, 'getContext');
        HTMLCanvasElement.prototype.getContext = new Proxy(original, {
            apply(target, canvas: HTMLCanvasElement, args: [string]): unknown {
                if (args[0] === '2d' && canvas.width === 512 && canvas.height === 768) {
                    HTMLCanvasElement.prototype.getContext = original;
                    return null;
                }
                return Reflect.apply(target, canvas, args);
            },
        });
    });
    const train = page.getByRole('button', { name: /R68/ });
    await train.click();
    await expect(page.locator('#toast')).toContainText('Try switching again');
    await expect(page.locator('#vehicle')).toHaveAccessibleName(/Opel GT/);
    await page.keyboard.down('w');
    await expect(page.locator('#gear')).toHaveText('1');
    await page.keyboard.up('w');
    await page.keyboard.press('g');
    await train.click();
    await expect(page.locator('#vehicle')).toHaveAccessibleName(/R68/);
    await expect(page.locator('#route')).toBeVisible();
    expect(errors).toEqual([]);
});

test('O opens the curb doors from rest and only a closed tram can depart', async ({ page }) => {
    const errors = trackErrors(page);
    await page.clock.setFixedTime(new Date('2026-06-21T14:00:00Z'));
    await page.goto('/');
    await waitForDrive(page);
    const doors = page.locator('#doors');
    await expect(doors).toBeHidden();
    await page.keyboard.press('g');
    await page.getByRole('button', { name: /Siemens/ }).click();
    await expect(doors).toHaveAccessibleName('Open doors on the right');
    const closed = await viewPixels(page, [18, 32, 64, 42]);
    await page.keyboard.down('o');
    await page.keyboard.down('o');
    await page.keyboard.up('o');
    await expect(doors).toHaveAccessibleName('Close doors on the right');
    // A parked scene normally sleeps. Confirm the panels actually move.
    await expect.poll(async () => {
        const image = await viewPixels(page, [18, 32, 64, 42]);
        return image.filter((v, i) => Math.abs(v - closed[i]) > 42).length;
    }).toBeGreaterThan(70);
    await page.keyboard.press('Escape');
    await expect(page.locator('#door-help')).toBeVisible();
    await page.keyboard.press('o');
    await page.getByRole('button', { name: 'Resume drive' }).click();
    await expect(doors).toHaveAccessibleName('Close doors on the right');
    await page.setViewportSize({ width: 420, height: 740 });
    await page.keyboard.down('w');
    const toast = page.locator('#toast');
    await expect(toast).toHaveText('Close doors to drive');
    const button = await doors.boundingBox();
    const notice = await toast.boundingBox();
    expect(button && notice && button.x + button.width < notice.x).toBe(true);
    await expect(page.locator('#speed')).toHaveText('0');
    await doors.click();
    await expect(page.locator('#toast')).toBeHidden();
    await expect(doors).toBeDisabled();
    await page.keyboard.press('o');
    await expect.poll(async () => Number(await page.locator('#speed').textContent())).toBeGreaterThan(5);
    await page.keyboard.up('w');
    await page.keyboard.press('r');
    await expect(doors).toBeEnabled();
    await expect(doors).toHaveAccessibleName('Open doors on the right');
    expect(errors).toEqual([]);
});

test('door sound follows the live slide across pause, reversal and reset', async ({ page }) => {
    const errors = trackErrors(page);
    const morning = new Date('2026-06-21T14:00:00Z');
    await page.clock.install({ time: morning });
    await page.addInitScript(() => {
        const start: AudioBufferSourceNode['start'] = Reflect.get(AudioBufferSourceNode.prototype, 'start');
        const stop: AudioBufferSourceNode['stop'] = Reflect.get(AudioBufferSourceNode.prototype, 'stop');
        AudioBufferSourceNode.prototype.start = function (this: AudioBufferSourceNode, ...args: Parameters<typeof start>) {
            if (!this.loop) {
                document.body.dataset.slide = String(args[1] ?? 0);
            }
            start.apply(this, args);
        };
        AudioBufferSourceNode.prototype.stop = function (this: AudioBufferSourceNode, ...args: Parameters<typeof stop>) {
            if (!this.loop) delete document.body.dataset.slide;
            stop.apply(this, args);
        };
    });
    await page.goto('/');
    await waitForDrive(page);
    await page.keyboard.press('g');
    await page.getByRole('button', { name: /R68/ }).click();
    const sound = page.getByRole('button', { name: 'Vehicle sound' });
    await sound.click();
    await expect(sound).toHaveAttribute('aria-pressed', 'true');
    await page.clock.pauseAt(new Date(+morning + 120000));
    const offset = async () => Number(await page.locator('body').getAttribute('data-slide') ?? NaN);
    await page.keyboard.press('o');
    await page.clock.runFor(16);
    expect(await offset()).toBeLessThan(0.1);
    await page.clock.runFor(404);
    await page.keyboard.press('m');
    await expect(page.locator('body')).not.toHaveAttribute('data-slide');
    await page.keyboard.press('m');
    await page.clock.runFor(32);
    expect(await offset()).toBeGreaterThan(0.3);
    await page.keyboard.press('o');
    await page.clock.runFor(32);
    expect(await offset()).toBeGreaterThan(0.85);
    await page.keyboard.press('r');
    await expect(page.locator('body')).not.toHaveAttribute('data-slide');
    expect(errors).toEqual([]);
});

test('Powell–Hyde rings on demand while moving and never opens doors', async ({ page }) => {
    const errors = trackErrors(page);
    await countBells(page);
    await page.goto('/');
    await waitForDrive(page);
    const bell = page.getByRole('button', { name: 'Ring bell' });
    await expect(bell).toBeHidden();
    await page.keyboard.press('g');
    await page.getByRole('button', { name: /Powell–Hyde/ }).click();
    await expect(page.locator('#view')).toHaveAccessibleName(/Fisherman’s Wharf/);
    await expect(page.locator('#route')).toHaveText('PH');
    await expect(bell).toBeVisible();
    await expect(page.locator('#doors')).toBeHidden();

    // A tap can start decoding the sample. Pausing before the download
    // finishes must not let that request ring later on resume.
    const download = Promise.withResolvers<void>();
    await page.route('**/sounds/cablebell.wav', async route => {
        await download.promise;
        await route.continue();
    });
    await page.keyboard.press('e');
    await expect(page.locator('#audio')).toBeDisabled();
    await page.keyboard.press('p');
    await expect(page.locator('#bell-help')).toBeVisible();
    download.resolve();
    await expect(page.locator('#audio')).toHaveAttribute('aria-pressed', 'true');
    await page.keyboard.press('p');
    await page.keyboard.press('o');
    await page.keyboard.down('w');
    await expect(page.locator('#speed')).toHaveText('15');
    await expect(page.locator('body')).not.toHaveAttribute('data-bells');
    await page.keyboard.press('e');
    await expect(page.locator('body')).toHaveAttribute('data-bells', '1');
    await bell.click();
    await expect(page.locator('body')).toHaveAttribute('data-bells', '2');
    await page.keyboard.up('w');

    await page.keyboard.press('g');
    await page.locator('#select-r68').click();
    await expect(bell).toBeHidden();
    await expect(page.locator('#doors')).toBeVisible();
    await page.keyboard.press('e');
    await expect(page.locator('body')).toHaveAttribute('data-bells', '2');
    expect(errors).toEqual([]);
});

test('the three generations of Muni retain their own line, destination and cab controls', async ({ page }) => {
    const errors = trackErrors(page);
    await page.goto('/');
    await waitForDrive(page);
    const chooser = page.getByRole('dialog', { name: 'Choose a vehicle' });
    for (const [name, line, destination] of [
        ['Boeing', 'J', 'Church to 30th St'],
        ['Breda', 'N', 'Judah to Ocean Beach'],
        ['Siemens', 'T', 'Third to Chinatown'],
    ]) {
        await page.keyboard.press('g');
        await chooser.getByRole('button', { name: new RegExp(name) }).click();
        await expect(page.locator('#vehicle')).toHaveAccessibleName(
            'Change vehicle, Muni ' + name + ' tram, ' + line + ' ' + destination);
        await expect(page.locator('#route')).toHaveText(line);
        await expect(page.locator('#speed')).toHaveText('0');
        await page.keyboard.press('c');
        await expect(page.locator('#toast')).toHaveText('Cab view');
        await page.keyboard.down('w');
        await expect.poll(async () => Number(await page.locator('#speed').textContent())).toBeGreaterThan(5);
        await page.keyboard.up('w');
        await page.keyboard.press('c');
        await page.keyboard.press('c');
    }
    expect(errors).toEqual([]);
});

test('the garage swaps a moving GT for the 1 train, retains the trip and restores the GT', async ({ page }) => {
    const errors = trackErrors(page);
    await page.clock.setFixedTime(new Date('2026-06-21T14:00:00Z'));
    await page.goto('/');
    await waitForDrive(page);
    await page.keyboard.down('w');
    await expect.poll(async () => Number(await page.locator('#speed').textContent())).toBeGreaterThan(35);
    await page.keyboard.press('m');
    await page.keyboard.up('w');
    const distance = await page.locator('#trip').innerText();
    expect(distance).not.toBe('0.00 km');
    await page.getByRole('button', { name: 'Change vehicle', exact: true }).click();
    const chooser = page.getByRole('dialog', { name: 'Choose a vehicle' });
    await expect(chooser.getByRole('button', { name: /Opel GT/ })).toHaveAttribute('aria-pressed', 'true');
    await chooser.getByRole('button', { name: /R68/ }).click();
    await expect(page.locator('#speed')).toHaveText('0');
    await expect(page.locator('#route')).toBeVisible();
    await expect(page.locator('#route')).toHaveText('1');
    await page.keyboard.press('m');
    await expect(page.locator('#trip')).toHaveText(distance);
    await page.keyboard.press('Escape');
    await page.keyboard.press('r');
    await page.keyboard.press('c');
    await expect(page.locator('#toast')).toHaveText('Cab view');
    await page.keyboard.press('c');
    await page.keyboard.press('c');
    await expect(page.locator('#toast')).toHaveText('Chase view');
    // The rear rollsign must be visible on the mesh with the HUD hidden.
    await page.keyboard.press('v');
    const pixels = await viewPixels(page, [48, 56, 12, 20]);
    let red = 0;
    for (let i = 0; i < pixels.length; i += 4) {
        if (pixels[i] > 104 && pixels[i] > 1.8 * Math.max(pixels[i + 1], pixels[i + 2])) red++;
    }
    expect(red).toBeGreaterThan(6);
    // At the Michelangelo Court reset, the tree to the right of the cab
    // sits between the chase camera and the midpoint of the train.
    const tree = await viewPixels(page, [77, 22, 11, 22]);
    let green = 0;
    for (let i = 0; i < tree.length; i += 4) {
        if (tree[i + 1] > tree[i] * 1.2 && tree[i + 1] > tree[i + 2] * 1.25) green++;
    }
    expect(green).toBeGreaterThan(120);
    await page.keyboard.press('v');
    await page.keyboard.down('w');
    await expect(page.locator('#gear')).toHaveText('F');
    await page.keyboard.press('g');
    await page.keyboard.up('w');
    await expect(chooser.getByRole('button', { name: /R68/ })).toHaveAttribute('aria-pressed', 'true');
    await chooser.getByRole('button', { name: /Opel GT/ }).click();
    await expect(page.locator('#route')).toBeHidden();
    await expect(page.locator('#gear')).toHaveText('N');
    await page.keyboard.press('c');
    await expect(page.locator('#toast')).toHaveText('Hood view');
    expect(errors).toEqual([]);
});
