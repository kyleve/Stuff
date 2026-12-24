import { readdirSync, readFileSync } from 'node:fs';
import { createServer } from 'node:http';
import { extname, join, relative } from 'node:path';
import { fileURLToPath } from 'node:url';

// Keep one complete build in memory. A rebuild can't interrupt a driver who
// is still fetching textures, and no request can reach the source tree.
const directory = fileURLToPath(new URL('./dist/', import.meta.url));
const types = {
    '.html': 'text/html; charset=utf-8', '.css': 'text/css', '.js': 'text/javascript',
    '.wav': 'audio/wav',
    '.bin': 'application/octet-stream', '.webp': 'image/webp', '.svg': 'image/svg+xml', '.woff2': 'font/woff2', '.txt': 'text/plain',
};
const files = new Map();
for (const entry of readdirSync(directory, { recursive: true, withFileTypes: true })) {
    const type = types[extname(entry.name)];
    if (!entry.isFile() || !type) continue;
    const path = join(entry.parentPath, entry.name);
    files.set('/' + relative(directory, path), { type, content: readFileSync(path) });
}

const server = createServer((request, response) => {
    const path = request.url.split('?')[0];
    const asset = files.get(path === '/' ? '/index.html' : path);
    if (!asset) {
        response.writeHead(404).end();
        return;
    }
    response.setHeader('Content-Type', asset.type);
    response.setHeader('Cache-Control', 'no-cache');
    response.end(asset.content);
});
server.listen(Number(process.env.NORTH_GOWER_PORT ?? 4373), '127.0.0.1');
