import { noise } from './grain.ts';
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

export async function coat(plate: Plate, sign: StreetSign, scale: number, obsolete?: () => boolean): Promise<PlateTexture | null> {
    const width = Math.max(1, Math.round(plate.width * scale));
    const height = Math.max(1, Math.round(plate.height * scale));
    const color = surface(width, height);
    const blue = sign.era === 'blue' || sign.era === 'humpback', stamped = sign.era === 'embossed' || sign.era === 'highway';
    color.fillStyle = blue ? '#111942' : '#fff';
    color.fillRect(0, 0, width, height);
    try {
        await drawSvg(color, `<svg xmlns="http://www.w3.org/2000/svg" width="${width}" height="${height}" viewBox="0 0 ${plate.width} ${plate.height}" preserveAspectRatio="none">${plate.face}</svg>`);
    } catch (error) {
        color.canvas.width = 0;
        throw error;
    }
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
    weather(image, plate, scale, {
        wear: sign.wear, ny: sign.city === 'nyc', oxidation: blue || sign.era === 'borough', steel: blue || stamped,
    });
    color.putImageData(image, 0, 0);
    return { ...plate, color: color.canvas, relief: relief.canvas };
}

// Keep the pixel loop independent of the async decode and the varying
// shapes of street designs. Both faces can contain hundreds of thousands
// of pixels, even on a phone.
function weather(
    image: ImageData, plate: Plate, scale: number,
    { wear, ny, oxidation, steel }: { wear: number; ny: boolean; oxidation: boolean; steel: boolean },
) {
    const { width, height, data: rgb } = image;
    for (let row = 0, i = 0; row < height; row++) {
        const y = (row + .5) / scale;
        for (let col = 0; col < width; col++, i += 4) {
            const x = (col + .5) / scale;
            const edge = Math.min(x, y, plate.width - x, plate.height - y);
            const dirt = noise(x * 1.7, y * 1.7);
            const fleck = noise(x * 27, y * 27);
            const speck = noise(x * 7, y * 7);
            const mottling = (dirt * 9 + fleck * 16 + speck * 8) * wear;
            // The weighted noise never exceeds one. Only the narrow band
            // near the edge can expose metal through a chip.
            const chip = edge * 1.5 >= wear + .32 ? 0
                : (dirt * .4 + fleck * .34 + noise(x * 9, y * 9) * .26) * (wear + .32) - edge * 1.5;
            let r = rgb[i], g = rgb[i + 1], b = rgb[i + 2];
            if (ny) {
                // Larger pits along the rolled seams of the older sheet
                // metal. Broken enamel exposes the rusted iron beneath.
                const seam = Math.min(y, plate.height - y);
                const bite = Math.max(0, 1 - Math.min(edge * 2.7, Math.abs(seam - .8) * 4));
                const pit = dirt * .37 + fleck * .37 + speck * .26 + bite * .17;
                const contrast = (fleck - .5) * 16 + (dirt - .52) * 8;
                const loss = .58 * mottling + wear * 46 * Math.max(0, pit - .52);
                const speckle = Math.max(0, (pit - .77) * 8) * wear;
                const shine = contrast * (.4 + wear) - (chip > .32 ? 19 : 0);
                const exposed = pit > 1.08 - wear * .28;
                if (exposed) {
                    r = (oxidation ? 66 : 113) + dirt * 66;
                    g = r * (oxidation ? .61 : .94);
                    b = r * (oxidation ? .37 : .96);
                } else {
                    const stain = 1 - loss / 255 - speckle * .55;
                    r = r * stain + shine;
                    g = g * stain + shine - loss * .08;
                    b = b * stain + shine - loss * .28;
                }
            } else if (chip > .42 || (wear > .1 && fleck + dirt * .3 > 1.284 - wear * .057)) {
                r = 95 + dirt * 54;
                g = r * (steel ? .63 : .95);
                b = r * (steel ? .39 : .91);
            } else {
                const stain = Math.max(0, chip - .23) * 220;
                const loss = (mottling + stain * wear) * (r / 255);
                r -= loss;
                g -= loss * 1.22;
                b -= loss * 1.48;
            }
            const glint = (fleck - .5) * 5 + wear * dirt * 6;
            rgb[i] = r + glint;
            rgb[i + 1] = g + glint;
            rgb[i + 2] = b + glint;
        }
    }
}
