import type { Lighting } from '../../rendering/lighting.ts';

interface LedGrid {
    columns: number;
    rows: number;
    levels: Float32Array;
    route: string;
}

const scale = 2;
const radius = 5 * scale;

function lens(color?: string) {
    const spot = document.createElement('canvas');
    spot.width = spot.height = radius * 2;
    const lamp = spot.getContext('2d')!;
    const glow = lamp.createRadialGradient(radius, radius, 0, radius, radius, radius);
    glow.addColorStop(0, (color || '#ff8114') + '25');
    glow.addColorStop(.2, (color || '#ff7905') + '1a');
    glow.addColorStop(.4, (color || '#ff7800') + '08');
    glow.addColorStop(.7, (color || '#ff7200') + '03');
    glow.addColorStop(1, (color || '#ff7200') + '00');
    lamp.fillStyle = glow;
    lamp.fillRect(0, 0, spot.width, spot.height);
    return spot;
}

const exposure: Record<Lighting, number> = { station: .52, daylight: .16, sunset: .35, night: .78, studio: .26 };

// Each lit lens scatters light across the cover glass. Stamp the falloff
// in LED spacings so a larger export doesn't change the reach of the light.
export function ledSpill(grid: LedGrid, light: Lighting = 'station', margin = 0) {
    const { columns, rows, levels, route } = grid;
    const amber = lens();
    const badge = route ? lens(route) : undefined;
    const glass = document.createElement('canvas');
    glass.width = (columns + 2 * margin) * scale;
    glass.height = (rows + 2 * margin) * scale;
    const ctx = glass.getContext('2d')!;
    ctx.globalCompositeOperation = 'lighter';
    for (let i = 0; i < levels.length; i++) {
        const column = i % columns;
        const tile = column < rows && badge;
        // BART samples partial coverage at the edge of each stroke.
        // A faint edge should contribute less light than a full lamp.
        const power = tile ? .78 : levels[i];
        if (!power) continue;
        ctx.globalAlpha = exposure[light] * power;
        const x = (column + margin + .5) * scale;
        const y = (Math.floor(i / columns) + margin + .5) * scale;
        ctx.drawImage(tile || amber, x - radius, y - radius);
    }
    return glass;
}
