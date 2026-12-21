// A point light per LED would shade every pixel in the scene thousands of
// times. Group nearby lamps for lighting the surroundings, while keeping
// individual lenses and their glow on the display.
export function lampBanks(mask: Float32Array, columns: number, count = 6) {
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
