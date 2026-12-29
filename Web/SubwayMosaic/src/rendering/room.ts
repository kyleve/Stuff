import { CompressedCubeTexture, DataUtils, HalfFloatType, LinearSRGBColorSpace, MathUtils } from 'three';
import light from './room.bin?url&inline';
import { roomFormat } from './room-format.ts';

// The room stays fixed across cameras and edits. scripts/bake-room.mjs
// stores six roughness levels per face, with one log intensity per texel.
export function roomLight() {
    const { levels, maxSide, logScale } = roomFormat;
    const raw = atob(light.slice(light.indexOf(',') + 1));
    const samples = Float32Array.from(raw, char => Math.expm1(char.charCodeAt(0) / logScale));
    let start = 0;
    const faces = Array.from({ length: 6 }, () => ({
        width: levels[0], height: levels[0],
        mipmaps: levels.map(width => {
            const side = Math.min(width, maxSide);
            const image = expand(samples.subarray(start, start + side * side), side, width);
            start += side * side;
            return image;
        }),
    }));
    if (start !== samples.length) throw new Error('The studio reflection map has the wrong size');
    // CompressedCubeTexture also accepts raw RGBA with an explicit base
    // level. Mark it as prefiltered so Three.js uses the recorded roughness.
    const texture = new CompressedCubeTexture(faces, undefined, HalfFloatType);
    texture.colorSpace = LinearSRGBColorSpace;
    texture.isPMREMTexture = true;
    texture.needsUpdate = true;
    return texture;
}

// The room is blurred before filtering. Store its smooth highlights on
// a small grid, then restore the dimensions Three.js samples.
function expand(samples: Float32Array, side: number, width: number) {
    const data = new Uint16Array(width * width * 4);
    const coordinate = (i: number) => MathUtils.clamp((i + .5) * side / width - .5, 0, side - 1);
    const alpha = DataUtils.toHalfFloat(1);
    for (let y = 0; y < width; y++) {
        const v = coordinate(y);
        const above = Math.floor(v) * side, below = Math.ceil(v) * side;
        const blend = v - Math.floor(v);
        for (let x = 0; x < width; x++) {
            const u = coordinate(x);
            const left = Math.floor(u), right = Math.ceil(u);
            const a = MathUtils.lerp(samples[above + left], samples[above + right], u - left);
            const b = MathUtils.lerp(samples[below + left], samples[below + right], u - left);
            const i = 4 * (y * width + x);
            data[i] = data[i + 1] = data[i + 2] = DataUtils.toHalfFloat(MathUtils.lerp(a, b, blend));
            data[i + 3] = alpha;
        }
    }
    return { width, height: width, data };
}
