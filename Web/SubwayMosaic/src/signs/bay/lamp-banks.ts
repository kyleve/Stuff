const count = 6;

// A point light per LED would shade every pixel in the scene thousands of
// times. Group nearby lamps for lighting the surroundings, while keeping
// individual lenses and their glow on the display.
export function lampBanks(mask: Float32Array, columns: number) {
    const banks = Array.from({ length: count }, () => ({ power: 0, x: 0, y: 0 }));
    for (let i = 0; i < mask.length; i++) {
        const x = i % columns;
        const bank = banks[Math.floor(x * banks.length / columns)];
        const power = mask[i];
        bank.power += power;
        bank.x += (x + .5) * power;
        bank.y += (Math.floor(i / columns) + .5) * power;
    }
    // A changing light count recompiles the shaders as the user types.
    // Keep empty banks at zero intensity and avoid dividing by zero.
    for (const bank of banks) {
        if (!bank.power) continue;
        bank.x /= bank.power;
        bank.y /= bank.power;
    }
    return banks;
}

// A color LCD has no binary lamp mask. Average the light in each region
// of the emission map and place its reflection under the brightest strokes.
export function colorBanks(pixels: Uint8ClampedArray, columns: number) {
    const banks = Array.from({ length: count }, () => ({ red: 0, green: 0, blue: 0, x: 0 }));
    const scale = count / (pixels.length / 4 * 255);
    for (let i = 0; i < pixels.length; i += 4) {
        const x = i / 4 % columns;
        const bank = banks[Math.floor(x * count / columns)];
        const red = pixels[i] * scale, green = pixels[i + 1] * scale, blue = pixels[i + 2] * scale;
        bank.red += red;
        bank.green += green;
        bank.blue += blue;
        bank.x += (x + .5) * (red + green + blue);
    }
    for (const bank of banks) {
        const power = bank.red + bank.green + bank.blue;
        if (power) bank.x /= power;
    }
    return banks;
}
