import { once } from 'node:events';
import { mkdtempSync, readFileSync, readdirSync, rmSync } from 'node:fs';
import { createServer } from 'node:http';
import { tmpdir } from 'node:os';
import { extname, join, relative } from 'node:path';

const types = new Map([
    ['.html', 'text/html; charset=utf-8'], ['.js', 'text/javascript'], ['.css', 'text/css'],
    ['.json', 'application/json'], ['.svg', 'image/svg+xml'], ['.png', 'image/png'],
    ['.jpg', 'image/jpeg'], ['.txt', 'text/plain; charset=utf-8'],
]);

// These suites build small static sites. Keep only their bytes while the
// browsers run so even a killed runner leaves no server directory behind.
export function buildFiles(build) {
    const staging = mkdtempSync(join(tmpdir(), 'browser-site-'));
    try {
        const root = join(staging, 'site');
        build(root);
        const files = new Map();
        for (const entry of readdirSync(root, { recursive: true, withFileTypes: true })) {
            if (entry.isDirectory()) continue;
            if (!entry.isFile()) throw new Error('Unexpected site entry: ' + entry.name);
            const file = join(entry.parentPath, entry.name);
            files.set(relative(root, file), readFileSync(file));
        }
        return files;
    } finally {
        rmSync(staging, { recursive: true, force: true });
    }
}

// Playwright owns this listener. A forced exit closes it even when the
// runner cannot call the teardown returned by globalSetup.
export async function serveSite(mount, read) {
    const server = createServer((request, response) => {
        const path = URL.parse(request.url, 'http://localhost')?.pathname;
        const name = path?.startsWith(mount) ? path.slice(mount.length) || 'index.html' : undefined;
        const data = name && read(name);
        if (!data) {
            response.writeHead(404).end();
            return;
        }
        response.setHeader('Content-Type', types.get(extname(name)) ?? 'application/octet-stream');
        response.end(data);
    });
    server.listen(0, '127.0.0.1');
    await once(server, 'listening');
    // Playwright's baseURL fixture reads this in the test workers.
    process.env.PLAYWRIGHT_TEST_BASE_URL = 'http://127.0.0.1:' + server.address().port + mount;
    return () => new Promise(resolve => server.close(resolve));
}
