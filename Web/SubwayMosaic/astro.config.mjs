import { defineConfig } from 'astro/config';
import { fileURLToPath } from 'node:url';

// Published links and asset paths share one URL. Keep the dev server at /
// while rendering the production link preview during local development.
const published = process.env.SUBWAY_TILE_URL ? new URL(process.env.SUBWAY_TILE_URL) : undefined;

export default defineConfig({
    output: 'static',
    srcDir: fileURLToPath(new URL('./src/', import.meta.url)),
    publicDir: fileURLToPath(new URL('./public/', import.meta.url)),
    cacheDir: process.env.SUBWAY_TILE_CACHE ?? './node_modules/.astro',
    site: published?.href ?? 'https://kyleve.github.io/Stuff/subway-tile/',
    base: published?.pathname ?? process.env.SUBWAY_TILE_BASE ?? '/',
    trailingSlash: 'always',
    devToolbar: { enabled: false },
    vite: {
        // Vite otherwise discovers the optional renderer on first use and
        // reloads the editor, losing the draft that just requested the scene.
        optimizeDeps: {
            include: ['three', 'three/addons/environments/RoomEnvironment.js', 'three/addons/geometries/RoundedBoxGeometry.js'],
        },
        cacheDir: process.env.SUBWAY_TILE_CACHE ? process.env.SUBWAY_TILE_CACHE + '/vite' : './node_modules/.vite',
        server: {
            strictPort: true,
            fs: { allow: [
                fileURLToPath(new URL('.', import.meta.url)),
                fileURLToPath(new URL('../../node_modules/', import.meta.url)),
            ] },
        },
    },
});
