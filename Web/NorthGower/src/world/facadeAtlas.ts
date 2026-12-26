// Keep each patch of light on the same quad even when a building
// changes material or a neighbouring lot is added to the batch.
// Fingerprint the four ordered corners at 1/128 m precision. The bake
// rejects collisions. An edited wall gets live lighting until rebaked.
function surfaceKey(positions: ArrayLike<number>, start: number) {
    let key = 2166136261;
    for (let i = start; i < start + 12; i++) {
        key = Math.imul(key ^ Math.round(positions[i] * 128), 16777619);
    }
    return key >>> 0;
}

export async function facadeAtlas(response: Response) {
    if (!response.ok) throw new Error('Could not load the building light map.');
    const data = new DataView(await response.arrayBuffer());
    if (!data.byteLength || data.byteLength % 20) throw new Error('Invalid building light map.');
    const patches = new Map<number, Uint16Array>();
    for (let i = 0; i < data.byteLength; i += 20) {
        const uv = new Uint16Array(8);
        for (let j = 0; j < 8; j++) uv[j] = data.getUint16(i + 4 + j * 2, true);
        patches.set(data.getUint32(i, true), uv);
    }
    return (positions: ArrayLike<number>) => {
        const uv = new Uint16Array(positions.length / 3 * 2);
        for (let i = 0; i < positions.length; i += 12) {
            const patch = patches.get(surfaceKey(positions, i));
            if (patch) uv.set(patch, i / 3 * 2);
        }
        return uv;
    };
}

export type FacadeAtlas = Awaited<ReturnType<typeof facadeAtlas>>;
