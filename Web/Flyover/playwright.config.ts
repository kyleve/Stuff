import { defineConfig } from '@playwright/test';
import pkg from './package.json' with { type: 'json' };

const layouts = {
    desktop: { viewport: { width: 1280, height: 900 } },
    portrait: { viewport: { width: 390, height: 844 }, hasTouch: true },
    landscape: { viewport: { width: 844, height: 390 }, hasTouch: true },
};

export default defineConfig({
    testDir: './tests/browser',
    workers: process.env.CI ? 2 : 6,
    retries: 0,
    use: { baseURL: 'http://127.0.0.1:4329/atlas/', trace: 'retain-on-failure' },
    webServer: {
        command: 'node tests/browser/server.mjs',
        url: 'http://127.0.0.1:4329/atlas/',
        reuseExistingServer: false,
    },
    projects: pkg.browserProjects.map(({ name, browserName }) => {
        const layout = name.slice(browserName.length + 1);
        if (!Object.hasOwn(layouts, layout)) throw new Error(`Unknown viewport for ${name}`);
        return { name, use: { browserName: browserName as 'chromium' | 'webkit', ...layouts[layout as keyof typeof layouts] } };
    }),
});
