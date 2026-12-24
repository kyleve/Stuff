import { plantings } from '../world/crops.ts';
import type { PipeMouth } from '../world/drainage.ts';
import { farmland, landCover } from '../world/ground.ts';
import { laneSurface } from '../world/laneSurface.ts';
import { Archive } from './geometry.ts';

export async function terrainMaps(grid: Int16Array, pipes: PipeMouth[]) {
    const archive = new Archive();
    function image(element: HTMLCanvasElement) {
        const data = element.getContext('2d')!.getImageData(0, 0, element.width, element.height);
        return archive.append(data.data.buffer);
    }

    const span = 3584;
    const height = await archive.append(grid.buffer as ArrayBuffer);
    const fields = await image(farmland(span).image);
    const far = landCover(2048, span, pipes);
    far.draw({ x: 0, z: 0 });
    const region = await image(far.texture.image);
    const { laneIndex, laneGeometry, paintRow } = laneSurface(span);
    const lanes = await archive.append(laneIndex.image.data!.buffer as ArrayBuffer);
    const records = await archive.append(laneGeometry.image.data!.buffer as ArrayBuffer);

    // The one-metre gutter lets bilinear samples straddle a tile seam.
    // Only the nine tiles around the GT need to reside in video memory.
    const side = 128, resolution = 4 * (side + 2);
    const patch = landCover(resolution, side + 2, pipes);
    const patches = [];
    for (let z = -span / 2; z < span / 2; z += side) {
        for (let x = -span / 2; x < span / 2; x += side) {
            patch.draw({ x: x + side / 2, z: z + side / 2 });
            patches.push(await image(patch.texture.image));
        }
    }
    // Store a row segment once. Metal repeats a short stand of corn or
    // soy along it instead of serializing every individual leaf card.
    const crops = new Float32Array(plantings().flatMap(p =>
        [p.x, p.z, p.dx, p.dz, p.length, Number(p.corn)]));
    const rows = await archive.append(crops.buffer);
    return {
        archive,
        maps: { span, height, fields, region, lanes, records, paintRow, rows, columns: laneGeometry.image.width,
            side, resolution, patches },
    };
}
