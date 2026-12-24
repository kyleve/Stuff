import { Mesh, MeshLambertMaterial, type Object3D } from 'three';
import { mergeVertices } from 'three/addons/utils/BufferGeometryUtils.js';
import { opel } from '../car/opel.ts';
import { castShadows } from '../car/shadows.ts';
import { parked } from '../drive/car.ts';
import { brush } from '../world/brush.ts';
import { campers } from '../world/campers.ts';
import { culverts } from '../world/drainage.ts';
import { terrain } from '../world/elevation.ts';
import { facadeAtlas } from '../world/facadeAtlas.ts';
import { forest } from '../world/forest.ts';
import { houses } from '../world/houses.ts';
import { shadowLayer } from '../world/layers.ts';
import { seasons } from '../world/seasons.ts';
import { sidewalks } from '../world/sidewalks.ts';
import { signals } from '../world/signals.ts';
import { skyline } from '../world/skyline.ts';
import { snowbanks } from '../world/snowbanks.ts';
import { spans } from '../world/spans.ts';
import { home } from '../world/starts.ts';
import { streets } from '../world/streets.ts';
import type { Fixture } from '../world/streetLights.ts';
import { loadTextures } from '../world/textures.ts';
import type { tiles } from '../world/tiles.ts';
import { verges } from '../world/verges.ts';
import { waterSurface } from '../world/water.ts';
import { woodlandSprites } from '../world/woodland.ts';
import { groves } from './groves.ts';
import { GeometryWriter, parts } from './geometry.ts';
import { survey } from './survey.ts';
import { terrainMaps } from './terrain.ts';

async function vehicle(writer: GeometryWriter) {
    const car = opel();
    castShadows(car.chassis, shadowLayer);
    // Bake the open position. The steering wheel and lamp pivots all
    // rotate about local Z, including the inclination of their shafts.
    car.update(parked(home), true, 0, true);
    const wheels = ['Front left', 'Front right', 'Rear left', 'Rear right'];
    const joints = new Map<string, { name: string; origin: number[]; axis: number[] }>();
    const meshes = parts(car.chassis);
    for (const part of meshes) {
        let pivot: Object3D | null = part.mesh;
        while (pivot && !pivot.name) pivot = pivot.parent;
        if (!pivot || pivot === car.chassis) throw new Error('Missing moving part on the GT.');
        const m = pivot.matrixWorld.elements;
        part.joint = pivot.name;
        joints.set(pivot.name, { name: pivot.name, origin: m.slice(12, 15), axis: m.slice(8, 11) });
        part.role = Object.entries(car.materials).find(([, value]) => value === part.mesh.material)?.[0] ??
            (car.reflective.includes(part.mesh.material as typeof car.materials.paint) ? 'twoTone' : 'detail');
    }
    for (const key of [...wheels, 'Left headlight', 'Right headlight', 'Steering wheel', 'Body']) {
        if (!joints.has(key)) throw new Error('Missing GT pivot ' + key);
    }
    // Both representations use the exact same pivots. The silhouette
    // omits details smaller than a shadow texel, including wheel bolts.
    const silhouettes = meshes.filter(p => p.mesh.layers.isEnabled(shadowLayer));
    const detail = meshes.filter(p => !p.mesh.layers.isEnabled(shadowLayer));
    return { mesh: await writer.write(detail), joints: Array.from(joints.values()), silhouettes };
}

type MeshRecord = Awaited<ReturnType<GeometryWriter['write']>>;

interface Tile {
    x: number;
    z: number;
    radius: number;
    mesh: MeshRecord;
    distant?: MeshRecord;
}

type Blocks = Pick<ReturnType<typeof tiles>, 'blocks'>;

async function banks(writer: GeometryWriter, snow: Blocks) {
    const result: Tile[] = [];
    for (const block of snow.blocks()) {
        const objects = parts(block.geometry);
        if (!objects.length) continue;
        // The Metal snow material shades the ridge by slope and position.
        // Join the adjacent facets so the same ridge is stored only once.
        for (const part of objects) {
            const geometry = part.mesh.geometry;
            for (const attr of ['uv', 'color', 'normal']) geometry.deleteAttribute(attr);
            part.mesh.geometry = mergeVertices(geometry, 0.0001);
            part.mesh.geometry.computeVertexNormals();
            part.role = 'snow';
        }
        result.push({ x: block.x, z: block.z, radius: block.radius, mesh: await writer.write(objects) });
    }
    return result;
}

async function scenery(writer: GeometryWriter, sets: Blocks[], fixtures: Fixture[]) {
    const tiles: Tile[] = [];
    for (const set of sets) {
        for (const block of set.blocks()) {
            const objects = parts(block.geometry);
            if (!objects.length) continue;
            const mesh = await writer.write(objects);
            const distant = block.distant ? await writer.write(parts(block.distant)) : undefined;
            tiles.push({ x: block.x, z: block.z, radius: block.radius, mesh, distant });
            fixtures.push(...block.fixtures);
        }
    }
    return tiles;
}

export async function bake() {
    const [textures, { grid, surface, earth }, skylineData, atlas] = await Promise.all([
        loadTextures(request => request), fetch('/elevation.bin').then(terrain),
        fetch('/skyline.bin').then(skyline), fetch('/facades.bin').then(facadeAtlas),
    ]);
    const writer = new GeometryWriter(textures);
    const { silhouettes, ...vehicleModel } = await vehicle(writer);
    const pipes = culverts(surface).flat();
    const year = seasons();
    const street = streets(surface);
    const fixtures = [...street.fixtures];
    const { layers: edge, maple, plantings } = verges(textures, surface, pipes);
    const blocks = await scenery(writer, [
        houses(textures, surface, atlas, year), sidewalks(textures, surface, year), ...street.details,
        campers(surface), edge.pipes, edge.gardens, brush(textures, surface, year),
    ], fixtures);
    const deck = new MeshLambertMaterial();
    const spansMesh = parts(spans(deck, textures));
    for (const part of spansMesh) if (part.mesh.material === deck) part.role = 'deck';
    const water = new Mesh(waterSurface(), new MeshLambertMaterial());
    water.rotation.x = -Math.PI / 2;
    const creek = parts(water);
    creek[0].role = 'water';

    const signal = signals(surface);
    const hardware = parts(signal.group);
    for (const lens of signal.lenses) {
        for (const part of hardware) {
            if (part.mesh === lens.main || part.mesh === lens.side) {
                part.role = 'lens';
                part.aspect = (part.mesh === lens.main ? 'fourth.' : 'roger.') + lens.aspect;
            }
        }
    }
    for (const [street, mesh] of [['fourth.', signal.fourthWalk], ['roger.', signal.rogerWalk]] as const) {
        const sign = hardware.find(p => p.mesh === mesh)!;
        sign.role = 'walk';
        sign.aspect = street + 'wait';
        hardware.push({ ...sign, mesh: new Mesh(mesh.geometry, signal.walk), aspect: street + 'green' });
    }

    const stationary = await writer.write([...parts(street.group), ...spansMesh, ...hardware, ...creek]);
    const grove = forest(textures, surface, year);
    const models = [];
    for (const model of grove.models) {
        const trunk = parts(model.trunk), crown = parts(model.crown);
        trunk[0].role = 'trunk';
        crown[0].role = model.crown.material.map === textures.maple ? 'maple' : 'spruce';
        models.push(await writer.write([...trunk, ...crown]));
    }
    const { canopies, owners, branches } = await groves(writer, grove.canopy);
    const trees = grove.placements.map(({ tree, matrix, color, seed }) => {
        const m = matrix.elements;
        return { center: m.slice(12, 15), grove: owners.get(tree), radius: tree.radius, height: tree.height,
            axes: [m[0], m[2], m[8], m[10]], tint: color.toArray(), seed };
    });

    const snow = new GeometryWriter(textures);
    const ploughBanks = await banks(snow, snowbanks(surface, textures.rockNormal));
    const { archive, maps } = await terrainMaps(grid, pipes);
    const leaf = writer.image(maple);
    const plants = new Float32Array(plantings().flatMap(p =>
        [p.x, p.z, p.heading, 'bank' in p ? 2 : Number(p.growth === 'field')]));
    const roots = await archive.append(plants.buffer);
    const heights = await archive.append(skylineData.heights.slice().buffer);
    const woods = woodlandSprites(skylineData, earth);
    const sites = await archive.append(woods.sites.buffer);
    const shapes = await archive.append(woods.shapes.buffer);
    const lights = fixtures.map(lamp => ({ position: lamp.position.toArray(), spill: lamp.spill.toArray(), porch: lamp.porch }));
    const decals = await writer.decals(archive);
    const car = { ...vehicleModel, shadow: await writer.write(silhouettes) };
    const catalog = {
        version: 4, survey: survey(), car, maps, models, canopies, trees, heights, sites, shapes, leaf, verges: roots, blocks, stationary, lights,
        surfaces: writer.surfaces, banks: ploughBanks, snow: snow.surfaces, decals,
        textures: Object.entries(textures).map(([name, value]) => ({ name, srgb: value.colorSpace === 'srgb' })),
    };
    const raw = new TextEncoder().encode(JSON.stringify(catalog));
    const file = await new Response(new Blob([raw]).stream().pipeThrough(new CompressionStream('deflate-raw'))).blob();
    return {
        'Catalog.ng': new Blob([new Uint32Array([raw.byteLength]), file]), 'Terrain.ng': archive.file,
        'Village.ng': writer.archive.file, 'Winter.ng': snow.archive.file, 'Groves.ng': branches.file,
    };
}
