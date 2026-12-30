// Static preview omits project Vite plugins. Astro's preview API exposes
// the listening HTTP server, including the actual port when given port zero.
import { preview } from 'astro';
import { parseArgs } from 'node:util';
import { previewHosts, sharePreview } from './preview-network.mjs';

const string = { type: 'string' };
const { values } = parseArgs({
    options: { root: string, config: string, outDir: string, host: string, port: string },
});
const port = Number(values.port);
const { server } = await preview({
    root: values.root,
    configFile: values.config,
    outDir: values.outDir,
    server: { host: values.host, port, allowedHosts: previewHosts(port) },
});
await sharePreview(server, process.env.STUFF_PREVIEW_PATH);
