import { execFileSync } from 'node:child_process';
import { resolve } from 'node:path';
import { buildFiles, serveSite } from '../../../../Tools/Web/Tests/browser-site.mjs';
import { fixture, capturePNG } from './fixture.ts';

function images(width, height) {
    return {
        light: capturePNG(false, width, height),
        dark: capturePNG(true, width, height),
    };
}

export default function setup() {
    const files = buildFiles(directory => {
        execFileSync('python3', ['-B', '-m', 'Tools.Flyover.flyover_site', 'build', directory], {
            cwd: resolve(import.meta.dirname, '../../../..'), stdio: 'inherit',
        });
    });
    files.set('manifest.json', Buffer.from(JSON.stringify(fixture())));
    const captures = images();
    const thumbnails = images(134, 867);
    const large = new Map([128, 256, 512, 1024].map(height =>
        [height, images(Math.round(471 * height / 1024), height)]));
    return serveSite('/atlas/', name => {
        if (!name.startsWith('images/')) return files.get(name);
        const theme = name.includes('phone-dark') ? 'dark' : 'light';
        const thumbnail = /-thumbnail(?:-(128|256|512))?\.png$/.exec(name);
        if (name.startsWith('images/large/') && thumbnail) {
            return large.get(Number(thumbnail[1] || 1024))[theme];
        }
        return (name.endsWith('-thumbnail.png') ? thumbnails : captures)[theme];
    });
}
