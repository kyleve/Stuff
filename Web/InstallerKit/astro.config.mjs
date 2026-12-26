import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { defineConfig } from 'astro/config';

import { input as site } from './src/site-input.mjs';

const cacheDirectory = process.env.INSTALLER_SITE_CACHE ?? './node_modules/.astro';

export default defineConfig({
  srcDir: fileURLToPath(new URL('./src/', import.meta.url)),
  output: 'static',
  site: site?.siteURL,
  base: site?.basePath ?? '/',
  trailingSlash: 'always',
  publicDir: process.env.INSTALLER_SITE_PUBLIC ?? './public',
  cacheDir: cacheDirectory,
  build: { format: 'directory' },
  vite: {
    // Each build owns its optimizer cache despite the shared node_modules symlink.
    cacheDir: join(cacheDirectory, 'vite'),
    build: { assetsInlineLimit: 0 },
    server: { fs: { allow: [fileURLToPath(new URL('.', import.meta.url))] } },
  },
});
