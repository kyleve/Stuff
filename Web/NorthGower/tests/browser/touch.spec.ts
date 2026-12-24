import { expect, test } from '@playwright/test';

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
    await expect(page.locator('#dashboard')).toBeVisible();
    await expect(page.locator('#loading')).toBeHidden();
    await expect(page.locator('#loading progress')).toHaveJSProperty('value', 100);
    const size = await page.locator('#view').evaluate((canvas: HTMLCanvasElement) => [canvas.width, canvas.height]);
    expect(size).toEqual([340, 185]);
});

test('rapid accelerator taps drive without triggering browser gestures', async ({ page }) => {
    await page.goto('/');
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

test('a steering finger and pedal finger can drive together and cancel safely', async ({ page }) => {
    const errors: string[] = [];
    page.on('pageerror', error => errors.push(error.message));
    await page.goto('/');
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
    const audio = page.getByRole('button', { name: 'Engine sound' });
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
    const audio = page.getByRole('button', { name: 'Engine sound' });
    await expect(audio).toBeVisible();
    expect(requests).toBe(0);
    await audio.tap();
    await expect(page.locator('#toast')).toHaveText('Sound unavailable');
    await expect(audio).toHaveAttribute('aria-pressed', 'false');
    await audio.tap();
    await expect(audio).toHaveAttribute('aria-pressed', 'true');
    expect(requests).toBe(2);
});
