import { CanvasTexture, RepeatWrapping, SRGBColorSpace, TextureLoader } from 'three';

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

export async function loadTextures() {
    const loader = new TextureLoader();
    async function load(name: string) {
        const texture = await loader.loadAsync(import.meta.env.BASE_URL + 'textures/' + name + '.webp');
        texture.wrapS = RepeatWrapping;
        if (name !== 'sky') texture.wrapT = RepeatWrapping;
        if (name !== 'relief') texture.colorSpace = SRGBColorSpace;
        texture.anisotropy = 4;
        return texture;
    }
    const [sky, asphalt, concrete, patches, relief, lawn, gravel, bark, brick, shingles, maple, spruce, maize, soy, reeds] = await Promise.all(
        ['sky', 'asphalt', 'concrete', 'patches', 'relief', 'lawn', 'gravel', 'bark', 'brick', 'shingles', 'maple', 'spruce', 'maize', 'soy', 'reeds'].map(load),
    );
    return { sky, asphalt, concrete, patches, relief, lawn, gravel, bark, brick, shingles, maple, spruce, maize, soy, reeds };
}

export type Textures = Awaited<ReturnType<typeof loadTextures>>;
