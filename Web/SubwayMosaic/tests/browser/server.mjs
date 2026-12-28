import { execFileSync } from 'node:child_process';
import { resolve } from 'node:path';
import { buildFiles, serveSite } from '../../../../Tools/Web/Tests/browser-site.mjs';

const site = new URL('https://kyleve.github.io/Stuff/subway-tile/');

export default function setup() {
    if (!process.env.CI && process.env.MOSAIC_URL) {
        // Without a trailing slash, page.goto('./') would open the parent directory.
        const preview = URL.parse(process.env.MOSAIC_URL);
        if (!preview || !['http:', 'https:'].includes(preview.protocol) || !preview.pathname.endsWith('/')) {
            throw new Error('MOSAIC_URL must be an HTTP or HTTPS directory URL ending in /');
        }
        process.env.PLAYWRIGHT_TEST_BASE_URL = preview.href;
        return;
    }
    const files = buildFiles(output => {
        execFileSync('python3', [
            '-B', '-m', 'Tools.SubwayMosaic.site', '--site-url', site.href, '--output', output,
        ], { cwd: resolve(import.meta.dirname, '../../../..'), stdio: 'inherit' });
    });
    return serveSite(site.pathname, name => files.get(name));
}
