import { expect, test, type Page } from '@playwright/test';
import { countBells, trackErrors, viewPixels, waitForDrive } from './start.ts';

async function brightness(page: Page) {
    const pixels = await viewPixels(page, [0, 0, 100, 100]);
    let sum = 0;
    for (let i = 0; i < pixels.length; i += 4) sum += pixels[i] + pixels[i + 1] + pixels[i + 2];
    return sum / (100 * 100 * 3);
}

test('the door control fits above the phone map and clears when switching vehicles', async ({ page }) => {
    const errors = trackErrors(page);
    await page.goto('/');
    await waitForDrive(page);
    const badge = page.getByRole('button', { name: /Change vehicle/ });
    const chooser = page.getByRole('dialog', { name: 'Choose a vehicle' });
    const doors = page.locator('#doors');
    await badge.tap();
    await chooser.getByRole('button', { name: /GVB 15G/ }).tap();
    for (const [width, height] of [[568, 320], [390, 844]]) {
        await page.setViewportSize({ width, height });
        await expect(doors).toBeInViewport({ ratio: 1 });
        const button = (await doors.boundingBox())!;
        const map = (await page.locator('#location').boundingBox())!;
        expect(button.y + button.height).toBeLessThan(map.y);
        await doors.tap();
        await expect(doors).toHaveAccessibleName('Close doors on the right');
        await doors.tap();
        await expect(doors).toHaveAccessibleName('Open doors on the right');
    }
    await doors.tap();
    const pause = page.getByRole('button', { name: 'Pause and show map' });
    const hint = page.locator('#door-touch');
    await pause.tap();
    await expect(hint).toBeVisible();
    await page.getByRole('button', { name: 'Resume drive' }).tap();
    await badge.tap();
    await chooser.getByRole('button', { name: /R68/ }).tap();
    await expect(doors).toHaveAccessibleName('Open doors on the right');
    await doors.tap();
    await badge.tap();
    await chooser.getByRole('button', { name: /Opel GT/ }).tap();
    await expect(doors).toBeHidden();
    await pause.tap();
    await expect(hint).toBeHidden();
    expect(errors).toEqual([]);
});

test.describe('a driver outside Ontario', () => {
    test.use({ timezoneId: 'Asia/Tokyo' });

    test('the preview changes the street lighting in place and returns to village time', async ({ page }) => {
        const errors = trackErrors(page);
        await page.clock.setFixedTime(new Date('2026-12-24T21:25:00Z'));
        await page.goto('/');
        await waitForDrive(page);
        await expect(page.locator('#beams')).toBeVisible();
        const conditions = page.getByRole('button', { name: 'Driving conditions' });
        await conditions.tap();
        const panel = page.getByRole('dialog', { name: 'Conditions' });
        await expect(panel.getByRole('radio', { name: /Local time.*4:25/ })).toBeChecked();
        await panel.getByRole('radio', { name: 'Day' }).tap();
        const day = await brightness(page);
        await panel.getByRole('radio', { name: 'Night' }).tap();
        const night = await brightness(page);
        expect(night).toBeGreaterThan(5);
        expect(day).toBeGreaterThan(night * 1.5);
        await panel.getByRole('button', { name: 'Drive', exact: true }).tap();
        await expect(page.locator('#beams')).toBeVisible();
        await expect(page.locator('#street')).toHaveText('Michelangelo Court');
        await page.clock.setFixedTime(new Date('2026-06-21T16:05:00Z'));
        await conditions.tap();
        await panel.getByRole('radio', { name: /Local time/ }).tap();
        await expect(panel.getByRole('radio', { name: /Local time.*12:05/ })).toBeChecked();
        await page.keyboard.press('Escape');
        await expect(page.locator('#beams')).toBeHidden();
        await expect(page.getByRole('button', { name: 'Accelerate' })).toBeInViewport({ ratio: 1 });
        expect(errors).toEqual([]);
    });
});

test('winter remains after the shower and a landscape driver can choose a thaw', async ({ page }) => {
    const errors = trackErrors(page);
    await page.goto('/');
    await waitForDrive(page);
    const conditions = page.getByRole('button', { name: 'Driving conditions' });
    const choose = (name: string) => page.getByRole('radio', { name, exact: true });
    const drive = page.getByRole('button', { name: 'Drive', exact: true });
    await conditions.tap();
    await choose('Day').tap();
    const summer = await brightness(page);
    await choose('Snow').tap();
    await expect(choose('Winter')).toBeChecked();
    await choose('Clear').tap();
    await expect(choose('Winter')).toBeChecked();
    expect(await brightness(page)).toBeGreaterThan(summer + 17);
    await choose('Snow').tap();
    await drive.tap();
    await expect(page.locator('#beams')).toBeVisible();
    await page.setViewportSize({ width: 844, height: 390 });
    await conditions.tap();
    await expect(choose('Snow')).toBeChecked();
    await expect(choose('Autumn')).toBeInViewport({ ratio: 1 });
    await expect(drive).toBeInViewport({ ratio: 1 });
    await choose('Autumn').tap();
    await expect(choose('Clear')).toBeChecked();
    await drive.tap();
    await expect(page.locator('#beams')).toBeHidden();
    await expect(page.locator('#street')).toHaveText('Michelangelo Court');
    expect(errors).toEqual([]);
});

test('scenery downloads advance the meter while a missing survey leaves a retry', async ({ page }) => {
    const textures = Promise.withResolvers<void>();
    const survey = Promise.withResolvers<void>();
    await page.route('**/textures/*.webp', route => textures.promise.then(() => route.continue()));
    await page.route('**/*.bin', route => survey.promise.then(() => route.fulfill({ status: 503 })));
    try {
        await page.goto('/', { waitUntil: 'domcontentloaded' });
        const meter = page.getByRole('progressbar', { name: 'Loading North Gower' });
        const value = () => meter.evaluate((element: HTMLProgressElement) => element.value);
        await expect(page.locator('#status')).toHaveText('Loading scenery');
        const start = await value();
        textures.resolve();
        await expect.poll(value).toBeGreaterThan(start);
        expect(await value()).toBeLessThan(100);
        await expect(page.locator('#dashboard')).toBeHidden();
        await page.setViewportSize({ width: 568, height: 220 });
        survey.resolve();
        await expect(page.getByRole('button', { name: 'Try again' })).toBeInViewport({ ratio: 1 });
        await expect(meter).toBeHidden();
        await expect(page.locator('#percent')).toBeHidden();
        await expect(page.locator('#status')).toContainText('Could not load North Gower');
    } finally {
        textures.resolve();
        survey.resolve();
        await page.unrouteAll({ behavior: 'wait' });
    }
});

test('the last loading frame can rotate before the parked car is drawn', async ({ page }) => {
    // A real rotation is difficult to time between two consecutive paints.
    // Resize the drawing surface once, while the lighting pass is complete.
    await page.addInitScript(() => {
        const status = new MutationObserver(() => {
            if (document.querySelector('#status')?.textContent !== 'Rendering Michelangelo Court') return;
            status.disconnect();
            const canvas = document.querySelector<HTMLCanvasElement>('#view')!;
            canvas.style.width = '340px';
            canvas.style.height = '185px';
            window.dispatchEvent(new Event('resize'));
        });
        status.observe(document, { subtree: true, childList: true });
    });
    await page.goto('/');
    await waitForDrive(page);
    await expect(page.locator('#loading')).toBeHidden();
    await expect(page.locator('#loading progress')).toHaveJSProperty('value', 100);
    const size = await page.locator('#view').evaluate((canvas: HTMLCanvasElement) => [canvas.width, canvas.height]);
    expect(size).toEqual([340, 185]);
});

test('rapid accelerator taps drive without triggering browser gestures', async ({ page }) => {
    await page.goto('/');
    await waitForDrive(page);
    const gas = page.getByRole('button', { name: 'Accelerate' });
    await expect(gas).toBeVisible();
    // Desktop emulation can leave the viewport unchanged even when the browser
    // is free to zoom. Check the native touch defaults as well as the scale.
    const taps = await gas.evaluateHandle(button => {
        const counts = { directHits: 0, presses: 0, releases: 0, canceled: 0 };
        button.addEventListener('pointerdown', event => {
            if (event.target === button) counts.directHits++;
            if (button.classList.contains('held')) counts.presses++;
        });
        button.addEventListener('lostpointercapture', () => {
            if (!button.classList.contains('held')) counts.releases++;
        });
        button.addEventListener('touchstart', event => {
            if (event.defaultPrevented) counts.canceled++;
        }, { passive: true });
        return counts;
    });
    const scale = () => page.evaluate(() => window.visualViewport!.scale);
    const before = await scale();
    const rect = (await gas.boundingBox())!;
    for (let i = 0; i < 3; i++) await page.touchscreen.tap(rect.x + rect.width / 2, rect.y + rect.height / 2);
    expect(await taps.jsonValue()).toEqual({ directHits: 3, presses: 3, releases: 3, canceled: 3 });
    expect(await scale()).toBe(before);
    await page.getByRole('button', { name: 'Open map' }).tap();
    await expect(page.getByRole('dialog')).toBeVisible();
});

test('a cable car can switch lines with a second finger on the approach', async ({ page }) => {
    const errors = trackErrors(page);
    await page.goto('/');
    await waitForDrive(page);
    await page.locator('#vehicle').tap();
    await page.locator('#select-powell').tap();
    await page.locator('#pause').tap();
    await page.locator('#destinations').selectOption({ label: 'Russvern Drive' });
    const exit = page.locator('#branch');
    await expect(exit).toHaveText('Russvern Drive');
    const gas = page.getByRole('button', { name: 'Accelerate' });
    const left = page.getByRole('button', { name: 'Switch left' });
    const sign = page.locator('#switch');
    const [throttle, change, previous] = await Promise.all([gas, sign, left].map(async (button, id) => {
        const rect = (await button.boundingBox())!;
        return { id, x: rect.x + rect.width / 2, y: rect.y + rect.height / 2 };
    }));
    const client = await page.context().newCDPSession(page);
    await client.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [throttle] });
    await client.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [throttle, change] });
    await client.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [change] });
    await expect(exit).toHaveText('Michelangelo Court');
    await expect(gas).toHaveClass(/held/);
    await client.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [throttle, previous] });
    await expect(exit).toHaveText('Russvern Drive');
    await expect(gas).toHaveClass(/held/);
    await client.send('Input.dispatchTouchEvent', { type: 'touchCancel', touchPoints: [] });
    await expect(gas).not.toHaveClass(/held/);
    await page.getByRole('button', { name: 'Switch right' }).press('Enter');
    await expect(exit).toHaveText('Michelangelo Court');
    expect(errors).toEqual([]);
});

test('a steering finger and pedal finger can drive together and cancel safely', async ({ page }) => {
    const errors: string[] = [];
    page.on('pageerror', error => errors.push(error.message));
    await page.goto('/');
    await waitForDrive(page);
    const gas = page.getByRole('button', { name: 'Accelerate' });
    const left = page.getByRole('button', { name: 'Steer left' });
    await expect(gas).toBeVisible();
    const client = await page.context().newCDPSession(page);
    // Use browser contacts so pointer capture and cancellation are real.
    const touchPoints = await Promise.all([gas, left].map(async (button, id) => {
        const rect = (await button.boundingBox())!;
        return { id, x: rect.x + rect.width / 2, y: rect.y + rect.height / 2 };
    }));
    // The orange marker starts pointing just east of north. A left turn must
    // move its tip into the northwest quadrant while the other finger keeps driving.
    const pointingLeft = () => page.locator('#radar').evaluate((canvas: HTMLCanvasElement) => {
        const middle = canvas.width / 2;
        const pixels = canvas.getContext('2d')!.getImageData(middle - 18, middle - 22, 8, 6).data;
        for (let i = 0; i < pixels.length; i += 4) {
            if (pixels[i] > 225 && pixels[i + 1] < 145 && pixels[i + 2] < 60) return true;
        }
        return false;
    });
    expect(await pointingLeft()).toBe(false);
    await client.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints });
    await expect(gas).toHaveClass(/held/);
    await expect(left).toHaveClass(/held/);
    await expect(page.locator('#gear')).toHaveText('1');
    await expect.poll(pointingLeft).toBe(true);
    await client.send('Input.dispatchTouchEvent', { type: 'touchCancel', touchPoints: [] });
    await expect(gas).not.toHaveClass(/held/);
    await expect(left).not.toHaveClass(/held/);
    await page.getByRole('button', { name: 'Open map' }).tap();
    await page.setViewportSize({ width: 844, height: 390 });
    await page.getByRole('button', { name: 'Return to start' }).tap();
    await expect(page.locator('#gear')).toHaveText('N');
    await expect(gas).toBeInViewport();
    await expect(left).toBeInViewport();
    expect(errors).toEqual([]);
});

test('a late audio acknowledgement cannot play through an interruption', async ({ page }) => {
    await page.addInitScript(() => {
        const gate = new Promise<void>(resolve => window.addEventListener('allow-sound', () => resolve()));
        window.AudioContext = class extends AudioContext {
            override createGain() {
                const gain = super.createGain();
                gain.connect = new Proxy(gain.connect.bind(gain), {
                    apply(target, receiver: unknown, args: [AudioNode]): unknown {
                        if (args[0] === gain.context.destination) {
                            // A headless host can accept the automation without advancing the
                            // audio clock. Record every scheduled change, including brief leaks.
                            const targets: number[] = [];
                            Object.defineProperty(window, 'outputTargets', { value: targets });
                            const schedule = gain.gain.setTargetAtTime.bind(gain.gain);
                            gain.gain.setTargetAtTime = (level, start, duration) => {
                                const result = schedule(level, start, duration);
                                targets.push(level);
                                return result;
                            };
                        }
                        return Reflect.apply(target, receiver, args);
                    },
                });
                return gain;
            }
            override async resume() {
                await super.resume();
                await gate;
            }
        };
    });
    await page.goto('/');
    await waitForDrive(page);
    const audio = page.getByRole('button', { name: 'Vehicle sound' });
    await audio.tap();
    await expect(audio).toBeDisabled();
    await page.evaluate(() => {
        window.dispatchEvent(new Event('blur'));
        window.dispatchEvent(new Event('allow-sound'));
    });
    await expect(page.getByRole('dialog')).toBeVisible();
    await expect(page.locator('#audio')).toHaveAttribute('aria-pressed', 'true');
    const targets = () => page.evaluate(() => (window as Window & { outputTargets?: number[] }).outputTargets ?? []);
    expect(await targets()).toEqual([0]);
    await page.getByRole('button', { name: 'Resume drive' }).tap();
    await expect(page.getByRole('dialog')).not.toBeVisible();
    expect((await targets()).at(-1)).toBeGreaterThan(0);
    await audio.tap();
    await expect(audio).toHaveAttribute('aria-pressed', 'false');
    expect((await targets()).at(-1)).toBe(0);
});

test('sound waits for the driver and can retry a missed sample without restarting the game', async ({ page }) => {
    let requests = 0;
    await page.route('**/sounds/run.wav', route => {
        requests++;
        return requests === 1 ? route.abort() : route.continue();
    });
    await page.goto('/');
    await waitForDrive(page);
    const audio = page.getByRole('button', { name: 'Vehicle sound' });
    await expect(audio).toBeVisible();
    expect(requests).toBe(0);
    await audio.tap();
    await expect(page.locator('#toast')).toHaveText('Sound unavailable');
    await expect(audio).toHaveAttribute('aria-pressed', 'false');
    await audio.tap();
    await expect(audio).toHaveAttribute('aria-pressed', 'true');
    expect(requests).toBe(2);
});

test('two fingers zoom into the R68 without rotating the car or zooming the page', async ({ page }) => {
    const errors = trackErrors(page);
    await page.setViewportSize({ width: 844, height: 390 });
    await page.clock.setFixedTime(new Date('2026-05-21T15:15:00Z'));
    await page.goto('/');
    await waitForDrive(page);
    await page.getByRole('button', { name: /Change vehicle/ }).tap();
    await page.getByRole('button', { name: /R68/ }).tap();
    await expect(page.getByRole('button', { name: /Change vehicle, R68/ })).toBeVisible();
    const client = await page.context().newCDPSession(page);
    const touch = (type: 'touchStart' | 'touchMove' | 'touchEnd', ...xs: number[]) =>
        client.send('Input.dispatchTouchEvent', { type, touchPoints: xs.map((x, id) => ({ x, y: 185, id })) });
    // Look straight at the end, then keep the first finger still while
    // spreading the second one. The red 1 should grow in the right pane.
    await client.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x: 323, y: 270, id: 0 }] });
    await touch('touchMove', 414);
    await touch('touchEnd');
    const signArea = async () => {
        const pixels = await viewPixels(page, [50, 20, 22, 43]);
        let red = 0;
        for (let i = 0; i < pixels.length; i += 4) {
            if (pixels[i] > 158 && pixels[i] > pixels[i + 1] * 1.6 && pixels[i] > pixels[i + 2] * 1.35) red++;
        }
        return red;
    };
    const distant = await signArea();
    expect(distant).toBeGreaterThan(3);
    await touch('touchStart', 320, 430);
    await touch('touchMove', 320, 570);
    await touch('touchEnd');
    await expect.poll(signArea).toBeGreaterThan(distant * 2);
    expect(await page.evaluate(() => visualViewport?.scale)).toBe(1);
    expect(errors).toEqual([]);
});

test('holding the round camera looks through the opposite cab until the finger lifts', async ({ page }) => {
    const errors = trackErrors(page);
    await page.clock.setFixedTime(new Date('2026-06-21T14:00:00Z'));
    await page.goto('/');
    await waitForDrive(page);
    await page.getByRole('button', { name: /Change vehicle/ }).tap();
    await page.getByRole('button', { name: /R68/ }).tap();
    await page.getByRole('button', { name: 'Change camera' }).tap();
    await expect(page.locator('#toast')).toHaveText('Cab view');
    const back = page.getByRole('button', { name: 'Look back' });
    await expect(back).toBeInViewport({ ratio: 1 });
    const hit = (await back.boundingBox())!;
    expect(Math.min(hit.width, hit.height)).toBeGreaterThanOrEqual(44);
    const sample = () => viewPixels(page, [20, 29, 60, 32]);
    const forward = await sample();
    const difference = async () => {
        const current = await sample();
        return current.reduce((sum, value, i) => sum + Math.abs(value - forward[i]), 0) / current.length;
    };
    const client = await page.context().newCDPSession(page);
    await client.send('Input.dispatchTouchEvent', {
        type: 'touchStart', touchPoints: [{ x: hit.x + hit.width / 2, y: hit.y + hit.height / 2 }],
    });
    await expect(back).toHaveClass(/held/);
    await expect.poll(difference).toBeGreaterThan(12);
    await client.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
    await expect(back).not.toHaveClass(/held/);
    await expect.poll(difference).toBeLessThan(6);
    expect(errors).toEqual([]);
});

test('the cable car gives the curb control to the bell, even on a small phone', async ({ page }) => {
    const errors = trackErrors(page);
    await countBells(page);
    await page.setViewportSize({ width: 320, height: 568 });
    await page.goto('/');
    await waitForDrive(page);
    await page.locator('#vehicle').tap();
    await page.locator('#select-powell').tap();
    const bell = page.getByRole('button', { name: 'Ring bell' });
    await expect(bell).toBeInViewport({ ratio: 1 });
    await expect(page.locator('#doors')).toBeHidden();
    const client = await page.context().newCDPSession(page);
    const gas = page.getByRole('button', { name: 'Accelerate' });
    const [pedal, strike] = await Promise.all([gas, bell].map(async (button, id) => {
        const rect = (await button.boundingBox())!;
        return { id, x: rect.x + rect.width / 2, y: rect.y + rect.height / 2 };
    }));
    await client.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [pedal] });
    await expect(page.locator('#gear')).toHaveText('F');
    await client.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [pedal, strike] });
    await client.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [strike] });
    await expect(page.locator('#audio')).toHaveAttribute('aria-pressed', 'true');
    await expect(page.locator('body')).toHaveAttribute('data-bells', '1');
    await expect(gas).toHaveClass(/held/);
    await client.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
    await bell.tap();
    await expect(page.locator('body')).toHaveAttribute('data-bells', '2');
    await page.locator('#vehicle').tap();
    await page.locator('#select-opel').tap();
    await expect(bell).toBeHidden();
    await expect(page.locator('#doors')).toBeHidden();
    expect(errors).toEqual([]);
});

test('line 5 fits the phone chooser and plays the gong once per departure', async ({ page }) => {
    const errors = trackErrors(page);
    await countBells(page);
    await page.goto('/');
    await waitForDrive(page);
    const badge = page.getByRole('button', { name: /Change vehicle/ });
    await badge.tap();
    const chooser = page.getByRole('dialog', { name: 'Choose a vehicle' });
    const tram = chooser.getByRole('button', { name: /GVB 15G/ });
    const cards = chooser.locator('.fleet').getByRole('button');
    await expect(cards).toHaveCount(7);
    for (const [width, height] of [[390, 844], [320, 568], [1024, 600], [568, 320]]) {
        await page.setViewportSize({ width, height });
        for (const card of await cards.all()) await expect(card).toBeInViewport({ ratio: 1 });
    }
    await tram.tap();
    await expect(badge).toHaveAccessibleName(/GVB 15G/);
    await expect(page.locator('#view')).toHaveAccessibleName(/Westergasfabriek/);
    await expect(page.locator('#route')).toHaveText('5');
    await page.setViewportSize({ width: 390, height: 844 });
    const speaker = page.getByRole('button', { name: 'Vehicle sound' });
    // The first trip can begin while the samples are still loading.
    const samples = Promise.withResolvers<void>();
    await page.route('**/sounds/gong.wav', async route => {
        await samples.promise;
        await route.continue();
    });
    await speaker.tap();
    await expect(speaker).toBeDisabled();
    await expect(page.locator('body')).not.toHaveAttribute('data-bells');
    const hit = (await page.getByRole('button', { name: 'Accelerate' }).boundingBox())!;
    const client = await page.context().newCDPSession(page);
    for (const count of [1, 2]) {
        await client.send('Input.dispatchTouchEvent', {
            type: 'touchStart', touchPoints: [{ x: hit.x + hit.width / 2, y: hit.y + hit.height / 2 }],
        });
        await expect(page.locator('#gear')).toHaveText('F');
        await expect.poll(async () => Number(await page.locator('#speed').textContent())).toBeGreaterThan(8);
        if (count === 1) samples.resolve();
        await expect(speaker).toHaveAttribute('aria-pressed', 'true');
        await expect(page.locator('body')).toHaveAttribute('data-bells', String(count));
        await client.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
        if (count === 1) {
            await page.getByRole('button', { name: 'Pause and show map' }).tap();
            await page.getByRole('button', { name: 'Return to start' }).tap();
            await expect(page.locator('#gear')).toHaveText('N');
        }
    }
    // Switching sound back on in motion is not another departure.
    await speaker.tap();
    await expect(speaker).toHaveAttribute('aria-pressed', 'false');
    await page.keyboard.down('w');
    await speaker.tap();
    await expect(speaker).toHaveAttribute('aria-pressed', 'true');
    const speed = async () => Number(await page.locator('#speed').textContent());
    await expect.poll(speed).toBeGreaterThan(await speed() + 2);
    await page.keyboard.up('w');
    await expect(page.locator('body')).toHaveAttribute('data-bells', '2');
    await badge.tap();
    await expect(tram).toHaveAttribute('aria-pressed', 'true');
    await chooser.getByRole('button', { name: /Opel GT/ }).tap();
    await expect(speaker).toHaveAttribute('aria-pressed', 'true');
    await expect(page.locator('#route')).toBeHidden();
    expect(errors).toEqual([]);
});

test('a touch driver can retry train audio after switching with sound enabled', async ({ page }) => {
    let attempts = 0;
    await page.route('**/sounds/airbrake.wav', route => {
        attempts++;
        return attempts === 1 ? route.abort() : route.continue();
    });
    await page.goto('/');
    await waitForDrive(page);
    const audio = page.getByRole('button', { name: 'Vehicle sound' });
    await audio.tap();
    await expect(audio).toHaveAttribute('aria-pressed', 'true');
    expect(attempts).toBe(0);
    const badge = page.getByRole('button', { name: /Change vehicle/ });
    await badge.tap();
    const chooser = page.getByRole('dialog', { name: 'Choose a vehicle' });
    const train = chooser.getByRole('button', { name: /R68/ });
    await expect(train).toBeInViewport({ ratio: 1 });
    await train.tap();
    await expect(page.locator('#toast')).toHaveText('Sound unavailable');
    await expect(audio).toHaveAttribute('aria-pressed', 'false');
    await audio.tap();
    await expect(audio).toHaveAttribute('aria-pressed', 'true');
    expect(attempts).toBe(2);
    await badge.tap();
    await page.setViewportSize({ width: 844, height: 390 });
    await expect(train).toBeInViewport({ ratio: 1 });
    await expect(train).toHaveAttribute('aria-pressed', 'true');
    await chooser.getByRole('button', { name: /Opel GT/ }).tap();
    await expect(audio).toBeEnabled();
    await expect(audio).toHaveAttribute('aria-pressed', 'true');
    await expect(page.getByRole('button', { name: 'Accelerate' })).toBeInViewport({ ratio: 1 });
});
