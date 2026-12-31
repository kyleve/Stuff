import {
    DataUtils, Matrix4, Mesh, MeshBasicMaterial, MeshStandardMaterial, RepeatWrapping,
    type BufferGeometry, type Material, type Object3D, type Texture,
} from 'three';
import type { Textures } from '../world/textures.ts';

// Independently compressed slices let the app map the files without
// keeping a second copy of the decoded village in system memory.
export class Archive {
    private readonly parts: Blob[] = [];
    private bytes = 0;

    async append(input: ArrayBuffer) {
        const blob = new Blob([input]);
        const compressed = await new Response(blob.stream().pipeThrough(new CompressionStream('deflate-raw'))).blob();
        const location = { offset: this.bytes, length: compressed.size, size: input.byteLength };
        this.parts.push(compressed);
        this.bytes += compressed.size;
        return location;
    }

    get file() { return new Blob(this.parts); }
}

interface Articulation {
    joint?: string;
    door?: { clearance: number; slide: number };
    aspect?: string;
}

interface Draw extends Articulation {
    first: number;
    count: number;
    surface: number;
}

interface Finish {
    role: string;
    map?: string;
    normal?: string;
    cutout: number;
    repeat: boolean;
    metal: number;
    roughness: number;
    color: number[];
}

function finish(material: Material, role: string, image: (t: Texture) => string): Finish {
    const map = 'map' in material ? material.map as Texture | null : null;
    const normal = 'normalMap' in material ? material.normalMap as Texture | null : null;
    const physical = material instanceof MeshStandardMaterial;
    const tint: number[] = physical || material instanceof MeshBasicMaterial ? material.color.toArray() : [1, 1, 1];
    return {
        role: role || map?.name || 'solid', color: [...tint, material.opacity],
        map: map ? image(map) : undefined, normal: normal ? image(normal) : undefined,
        cutout: map?.name === 'chainLink' ? 0.43 : material.alphaTest,
        repeat: map?.wrapS === RepeatWrapping, metal: physical ? material.metalness : 0,
        roughness: physical ? material.roughness : 1,
    };
}

export interface Part extends Articulation {
    mesh: Mesh<BufferGeometry, Material>;
    role?: string;
}

export function parts(group: Object3D): Part[] {
    const result: Part[] = [];
    group.updateMatrixWorld();
    group.traverse(child => {
        if (!(child instanceof Mesh)) return;
        if (Array.isArray(child.material)) throw new Error('Split multi-material meshes before baking.');
        result.push({ mesh: child as Part['mesh'] });
    });
    return result;
}

// Keep positions as metres. Millimetres matter for trim, stop bars and the
// lamp lenses. The two UV sets serve the surface and light map independently.
// Layout shared with Vertex in the app's Metal shaders, 28 bytes per vertex.
function encode(part: Part, vertices: DataView, start: number, indices: Uint32Array, first: number) {
    const mesh = part.mesh;
    const geometry = mesh.matrixWorld.equals(identity) ? mesh.geometry : mesh.geometry.clone().applyMatrix4(mesh.matrixWorld);
    const p = geometry.getAttribute('position'), uv = geometry.getAttribute('uv');
    const n = geometry.getAttribute('normal'), color = geometry.getAttribute('color'), patch = geometry.getAttribute('patchUV');
    for (let i = 0; i < p.count; i++) {
        const base = (i + start) * 28;
        vertices.setFloat32(base, p.getX(i), true);
        vertices.setFloat32(base + 4, p.getY(i), true);
        vertices.setFloat32(base + 8, p.getZ(i), true);
        vertices.setInt8(base + 12, Math.round((n?.getX(i) ?? 0) * 127));
        vertices.setInt8(base + 13, Math.round((n?.getY(i) ?? 1) * 127));
        vertices.setInt8(base + 14, Math.round((n?.getZ(i) ?? 0) * 127));
        // Tints can exceed 1.0. Allocate extra precision near black.
        for (let c = 0; c < 3; c++) {
            const linear = color?.getComponent(i, c) ?? 1;
            vertices.setUint8(base + 16 + c, Math.min(255, Math.round(Math.sqrt(linear) * 127)));
        }
        vertices.setUint16(base + 20, DataUtils.toHalfFloat(uv?.getX(i) ?? 0), true);
        vertices.setUint16(base + 22, DataUtils.toHalfFloat(1 - (uv?.getY(i) ?? 0)), true);
        vertices.setUint16(base + 24, Math.round((patch?.getX(i) ?? 0) * 65535), true);
        vertices.setUint16(base + 26, Math.round((patch?.getY(i) ?? 0) * 65535), true);
    }
    const count = geometry.index?.count ?? p.count;
    for (let i = 0; i < count; i++) indices[first + i] = start + (geometry.index?.getX(i) ?? i);
    return { vertices: p.count, count };
}

const identity = new Matrix4();

export class GeometryWriter {
    private readonly paintings = new Map<Texture, string>();
    private readonly surfaceIDs = new Map<string, number>();
    readonly surfaces: Finish[] = [];
    readonly archive = new Archive();

    constructor(textures: Textures) {
        for (const [key, texture] of Object.entries(textures)) texture.name = key;
    }

    image(texture: Texture) {
        const existing = this.paintings.get(texture);
        if (existing) return existing;
        if (texture.image instanceof HTMLImageElement) return texture.name;
        if (!(texture.image instanceof HTMLCanvasElement)) throw new Error('Unsupported material ' + texture.name);
        const name = 'decal' + this.paintings.size;
        this.paintings.set(texture, name);
        return name;
    }

    async decals(archive: Archive) {
        const images = [];
        for (const [texture, name] of this.paintings) {
            const canvas = texture.image as HTMLCanvasElement;
            const ctx = canvas.getContext('2d')!;
            const data = ctx.getImageData(0, 0, canvas.width, canvas.height);
            images.push({ name, width: data.width, height: data.height, data: await archive.append(data.data.buffer) });
        }
        return images;
    }

    async write(batch: Part[]) {
        const vertexCount = batch.reduce((sum, { mesh }) => sum + mesh.geometry.getAttribute('position').count, 0);
        const indexCount = batch.reduce((sum, { mesh }) => sum + (mesh.geometry.index?.count ?? mesh.geometry.getAttribute('position').count), 0);
        const storage = new ArrayBuffer(vertexCount * 28 + indexCount * 4);
        const vertices = new DataView(storage, 0, vertexCount * 28);
        const indices = new Uint32Array(storage, vertexCount * 28);
        const draws: Draw[] = [];
        let start = 0, first = 0;
        for (const part of batch) {
            const value = finish(part.mesh.material, part.role ?? '', t => this.image(t));
            const key = JSON.stringify(value);
            let surface = this.surfaceIDs.get(key);
            if (surface === undefined) {
                surface = this.surfaces.length;
                this.surfaceIDs.set(key, surface);
                this.surfaces.push(value);
            }
            const result = encode(part, vertices, start, indices, first);
            draws.push({ first, count: result.count, surface, joint: part.joint, door: part.door, aspect: part.aspect });
            first += result.count;
            start += result.vertices;
        }
        return { data: await this.archive.append(storage), vertexCount, draws };
    }
}
