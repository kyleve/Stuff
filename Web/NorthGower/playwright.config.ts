import { defineConfig } from '@playwright/test';

const baseURL = 'http://127.0.0.1:4373/';

export default defineConfig({
    testDir: './tests/browser',
    // Some scenarios compile the village twice (recovery after context loss).
    timeout: 150_000,
    expect: { timeout: 20_000 },
    webServer: {
        command: 'cd ../.. && ./prototype build Web/NorthGower && node Web/NorthGower/serve.mjs',
        url: baseURL,
        env: { NORTH_GOWER_PORT: new URL(baseURL).port, NORTH_GOWER_BASE: '/' },
        reuseExistingServer: false,
    },
    use: {
        baseURL,
        trace: 'retain-on-failure',
        browserName: 'chromium',
        // Run the real-time controls against the Mac's GPU. SwiftShader
        // can spend several seconds on a single frame of the lit street.
        launchOptions: {
            args: process.platform === 'darwin'
                ? ['--use-angle=metal']
                : ['--use-angle=swiftshader', '--disable-accelerated-2d-canvas'],
        },
    },
    projects: [
        { name: 'keyboard', testMatch: '**/keyboard.spec.ts', use: { viewport: { width: 956, height: 596 } } },
        { name: 'touch', testMatch: '**/touch.spec.ts', use: { viewport: { width: 390, height: 844 }, hasTouch: true } },
    ],
});
