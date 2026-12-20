import { random } from '../rendering/geometry.ts';
import { drawSvg } from '../signs/sign-render.ts';
import type { Plate } from './plates.ts';
import type { StreetSign } from './street.ts';
import type { PlateTexture } from './street-model.ts';

function surface(width: number, height: number) {
    const canvas = document.createElement('canvas');
    canvas.width = width;
    canvas.height = height;
    return canvas.getContext('2d', { willReadFrequently: true })!;
}

// Keep corrosion tied to physical positions on the plate as the resolution
// changes. Use a finer field over the same patches for broken enamel edges.
const seed = random(1946);
const grain = Float32Array.from({ length: 256 * 256 }, seed);
function noise(x: number, y: number) {
    const col = Math.floor(x), row = Math.floor(y);
    const a = col & 255, b = (col + 1) & 255;
    const top = (row & 255) * 256, bottom = ((row + 1) & 255) * 256;
    const u = x - col, v = y - row;
    return (grain[top + a] * (1 - u) + grain[top + b] * u) * (1 - v) +
        (grain[bottom + a] * (1 - u) + grain[bottom + b] * u) * v;
}

// A low-pass copy of the die gives the shoulders a constant physical width.
// Sample the slopes on each side separately from the sharp painted artwork.
function shoulders(relief: HTMLCanvasElement, plate: Plate) {
    const width = Math.round(plate.width * 10), height = Math.round(plate.height * 10);
    const small = surface(width, height);
    small.imageSmoothingQuality = 'high';
    small.drawImage(relief, 0, 0, width, height);
    const data = small.getImageData(0, 0, width, height).data;
    small.canvas.width = 0;
    return (x: number, y: number) => {
        const u = x * 10 - .5, v = y * 10 - .5;
        const a = Math.floor(u), b = Math.floor(v);
        if (a < 0 || b < 0 || a >= width - 1 || b >= height - 1) return 0;
        const p = (b * width + a) * 4, q = p + width * 4;
        const dx = u - a, dy = v - b;
        return ((data[p] * (1 - dx) + data[p + 4] * dx) * (1 - dy) +
            (data[q] * (1 - dx) + data[q + 4] * dx) * dy) / 255;
    };
}

export async function coat(plate: Plate, sign: StreetSign, scale: number, obsolete?: () => boolean): Promise<PlateTexture | null> {
    const width = Math.max(1, Math.round(plate.width * scale));
    const height = Math.max(1, Math.round(plate.height * scale));
    const color = surface(width, height);
    const blue = sign.era === 'blue', stamped = sign.era === 'embossed' || sign.era === 'highway';
    color.fillStyle = blue ? '#111942' : '#fff';
    color.fillRect(0, 0, width, height);
    await drawSvg(color, `<svg xmlns="http://www.w3.org/2000/svg" width="${width}" height="${height}" viewBox="0 0 ${plate.width} ${plate.height}" preserveAspectRatio="none">${plate.face}</svg>`);
    if (obsolete?.()) {
        color.canvas.width = 0;
        return null;
    }
    const image = color.getImageData(0, 0, width, height);
    const rgb = image.data;
    const relief = surface(stamped ? width : 1, stamped ? height : 1);
    if (stamped) {
        const die = relief.createImageData(width, height);
        for (let i = 0; i < rgb.length; i += 4) {
            die.data[i] = die.data[i + 1] = die.data[i + 2] = (255 - rgb[i]) * (255 / 235);
            die.data[i + 3] = 255;
        }
        relief.putImageData(die, 0, 0);
    }
    const sample = stamped && !sign.view ? shoulders(relief.canvas, plate) : undefined;
    const sunset = sign.lighting === 'sunset', night = sign.lighting === 'night';
    const studio = sign.lighting === 'studio', day = sign.lighting === 'daylight';
    const { wear } = sign;
    const sun = sunset ? -.14 : .067, drop = sunset ? .05 : .093;
    const polish = (blue || stamped ? 1 : .4) * (1 - wear * .62);
    for (let row = 0, i = 0; row < height; row++) {
        const y = (row + .5) / scale;
        for (let col = 0; col < width; col++, i += 4) {
            const x = (col + .5) / scale;
            const edge = Math.min(x, y, plate.width - x, plate.height - y);
            const dirt = noise(x * 1.7, y * 1.7);
            const fleck = noise(x * 27, y * 27);
            const mottling = (dirt * 9 + fleck * 16 + noise(x * 7, y * 7) * 8) * wear;
            const chip = (dirt * .4 + fleck * .34 + noise(x * 9, y * 9) * .26) * (wear + .32) - edge * 1.5;
            let r = rgb[i], g = rgb[i + 1], b = rgb[i + 2];
            const paper = r / 255;
            if (chip > .42 || (wear > .1 && fleck + dirt * .3 > 1.284 - wear * .057)) {
                const steel = blue || stamped;
                r = 95 + dirt * 54;
                g = r * (steel ? .63 : .95);
                b = r * (steel ? .39 : .91);
            } else {
                const stain = Math.max(0, chip - .23) * 220;
                const loss = (mottling + stain * wear) * paper;
                r -= loss;
                g -= loss * 1.22;
                b -= loss * 1.48;
            }
            let glint = (fleck - .5) * 5 + wear * dirt * 6;
            let light = 1;
            if (!sign.view) {
                const u = sunset ? 1 - x / plate.width : x / plate.width;
                const v = y / plate.height;
                const band = v - .31 + .21 * u + .016 * dirt;
                glint += polish * (17 / (1 + 70 * band * band) + (band < 0 ? 9 : 0));
                light = .938 - .094 * v - .035 * u + (day ? .06 : 0);
                if (sample) {
                    const here = sample(x, y);
                    const facing = sample(x + sun * .6, y + drop * .6) - sample(x - sun * .6, y - drop * .6);
                    const shade = Math.max(0, sample(x - sun, y - drop) - here);
                    light -= (studio ? .22 : day || sunset ? .61 : .44) * shade;
                    glint += Math.max(0, facing) * (39 + 82 * polish) + Math.min(0, facing) * 48;
                }
                if (edge < .066) light *= y < .066 || x < .066 ? 1.08 : .55;
            }
            const red = light * r + glint, green = light * g + glint, blueLight = light * b + glint;
            rgb[i] = sign.view ? red : night ? red * .49 : sunset ? red * 1.15 : red * 1.02;
            rgb[i + 1] = sign.view ? green : night ? green * .59 : sunset ? green * .87 : green * 1.01;
            rgb[i + 2] = sign.view ? blueLight : night ? blueLight * .76 : sunset ? blueLight * .64 : blueLight * .987;
        }
    }
    color.putImageData(image, 0, 0);
    return { ...plate, color: color.canvas, relief: relief.canvas };
}
