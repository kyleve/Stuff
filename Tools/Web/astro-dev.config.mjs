import { mergeConfig } from 'astro/config';
import { pathToFileURL } from 'node:url';
import { resolve } from 'node:path';
import { sharePreview } from './preview-network.mjs';

// Astro starts its daemon in --root. Foreground previews run in the
// source directory even when their generated workspace is elsewhere.
const file = resolve('astro.config.mjs');
const project = await import(pathToFileURL(file).href + new URL(import.meta.url).search);

export default mergeConfig(project.default, {
    integrations: [{
        name: 'stuff-preview',
        hooks: {
            'astro:config:setup': ({ addWatchFile }) => addWatchFile(file),
            'astro:server:setup': ({ server }) => {
                const http = server.httpServer;
                http?.once('listening', () => {
                    void sharePreview(http, process.env.STUFF_PREVIEW_PATH);
                });
            },
        },
    }],
});
