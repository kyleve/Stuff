import { defineConfig } from 'astro/config';
import { fileURLToPath } from 'node:url';

export default defineConfig({
    output: 'static',
    devToolbar: { enabled: false },
    vite: {
        cacheDir: './node_modules/.vite',
        server: {
            strictPort: true,
            fs: { allow: [
                fileURLToPath(new URL('.', import.meta.url)),
                fileURLToPath(new URL('../node_modules/', import.meta.url)),
            ] },
        },
    },
});
