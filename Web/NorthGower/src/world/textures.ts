import { CanvasTexture, LinearFilter, RepeatWrapping, SRGBColorSpace, TextureLoader } from 'three';

export function canvas(width: number, height: number) {
    const element = document.createElement('canvas');
    element.width = width;
    element.height = height;
    return element.getContext('2d')!;
}

export function canvasMap(ctx: CanvasRenderingContext2D) {
    const map = new CanvasTexture(ctx.canvas);
    map.colorSpace = SRGBColorSpace;
    map.anisotropy = 4;
    return map;
}

export async function loadTextures(track: <T>(request: Promise<T>) => Promise<T>) {
    const loader = new TextureLoader();
    async function load(name: string) {
        const texture = await loader.loadAsync(import.meta.env.BASE_URL + 'textures/' + name + '.webp');
        if (name === 'radiance') {
            // Each patch has a one-pixel border for bilinear filtering.
            // Mipmaps would mix the light from different buildings.
            texture.flipY = false;
            texture.generateMipmaps = false;
            texture.minFilter = LinearFilter;
            return texture;
        }
        if (name === 'daylight' || name === 'yards') {
            texture.flipY = false;
            return texture;
        }
        texture.wrapS = RepeatWrapping;
        if (name !== 'sky') texture.wrapT = RepeatWrapping;
        const data = name === 'sky' || name === 'relief' || name === 'gravel' || name === 'wear' || name.endsWith('Normal');
        if (!data) texture.colorSpace = SRGBColorSpace;
        texture.anisotropy = 4;
        return texture;
    }
    const names = [
        'sky', 'asphalt', 'concrete', 'rock', 'rockNormal', 'patches', 'wear', 'relief', 'lawn', 'lawnNormal', 'gravel', 'bark', 'brick',
        'shingles', 'maple', 'spruce', 'maize', 'soy', 'reeds', 'clover', 'daylight', 'yards',
        'limestone', 'limestoneNormal', 'brickNormal', 'shingleNormal', 'barkNormal', 'woodland', 'radiance',
        'garage', 'garageNormal', 'siding', 'sidingNormal',
    ] as const;
    const maps = await Promise.all(names.map(name => track(load(name))));
    return Object.fromEntries(names.map((name, i) => [name, maps[i]])) as Record<typeof names[number], typeof maps[number]>;
}

export type Textures = Awaited<ReturnType<typeof loadTextures>>;
