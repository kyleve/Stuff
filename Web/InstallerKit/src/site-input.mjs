import { readFileSync } from 'node:fs';

// Astro loads its configuration for type checks too, before a catalog exists.
const path = process.env.INSTALLER_SITE_DATA;
export const input = path ? JSON.parse(readFileSync(path, 'utf8')) : undefined;
