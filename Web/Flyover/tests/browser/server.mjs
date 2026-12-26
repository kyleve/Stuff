import { execFileSync } from 'node:child_process';
import { preview } from 'vite';
import { mkdtempSync, writeFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { fixture, capturePNG } from './fixture.ts';

const root = fileURLToPath(new URL('../../../..', import.meta.url));
const directory = mkdtempSync(join(tmpdir(), 'flyover-browser-'));
process.on('exit', () => rmSync(directory, { recursive: true, force: true }));
execFileSync('python3', ['-m', 'Tools.Flyover.Sources.flyover_site', 'build', directory], { cwd: root, stdio: 'inherit' });
writeFileSync(join(directory, 'manifest.json'), JSON.stringify(fixture()));
const captures = new Map(['phone-light', 'phone-dark'].map(id => [id, capturePNG(id === 'phone-dark')]));
const thumbnails = new Map(['phone-light', 'phone-dark'].map(id => [id, capturePNG(id === 'phone-dark', 134, 867)]));
const largeThumbnails = new Map([128, 256, 512, 1024].map(height => [height,
    new Map(['phone-light', 'phone-dark'].map(id => [id, capturePNG(id === 'phone-dark', Math.round(471 * height / 1024), height)]))]));

function serveCaptures(request, response, next) {
    const path = new URL(request.url, 'http://localhost').pathname;
    if (!path.startsWith('/atlas/images/')) return next();
    response.setHeader('Content-Type', 'image/png');
    const thumbnail = /-thumbnail(?:-(128|256|512))?\.png$/.exec(path);
    if (path.includes('/images/large/') && thumbnail) {
        response.end(largeThumbnails.get(Number(thumbnail[1] || 1024)).get(path.includes('phone-dark') ? 'phone-dark' : 'phone-light'));
        return;
    }
    response.end((path.endsWith('-thumbnail.png') ? thumbnails : captures).get(path.includes('phone-dark') ? 'phone-dark' : 'phone-light'));
}

// Only serve the completed local export. Loading site configuration again
// would give the browser tests a different build from the one under test.
const server = await preview({
    root: directory, configFile: false, envFile: false, publicDir: false,
    base: '/atlas/', appType: 'mpa', build: { outDir: '.' },
    preview: { host: '127.0.0.1', port: 4329, strictPort: true },
    plugins: [{
        name: 'synthetic-captures',
        configurePreviewServer(server) { server.middlewares.use(serveCaptures); },
    }],
});
for (const signal of ['SIGINT', 'SIGTERM']) process.once(signal, () => { void server.close(); });
