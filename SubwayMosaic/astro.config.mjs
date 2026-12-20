import { defineConfig } from 'astro/config';
import { fileURLToPath } from 'node:url';

export default defineConfig({
    output: 'static',
    srcDir: fileURLToPath(new URL('./src/', import.meta.url)),
    publicDir: fileURLToPath(new URL('./public/', import.meta.url)),
    cacheDir: process.env.SUBWAY_TILE_CACHE ?? './node_modules/.astro',
    base: process.env.SUBWAY_TILE_BASE ?? '/',
    trailingSlash: 'always',
    devToolbar: { enabled: false },
    vite: {
        cacheDir: process.env.SUBWAY_TILE_CACHE ? process.env.SUBWAY_TILE_CACHE + '/vite' : './node_modules/.vite',
        server: {
            strictPort: true,
            fs: { allow: [
                fileURLToPath(new URL('.', import.meta.url)),
                fileURLToPath(new URL('../node_modules/', import.meta.url)),
            ] },
        },
    },
});
