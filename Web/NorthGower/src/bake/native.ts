import { Mesh, MeshLambertMaterial, Vector3, type Material, type Object3D } from 'three';
import { mergeVertices } from 'three/addons/utils/BufferGeometryUtils.js';
import { SlidingDoor } from '../car/doors.ts';
import { buildVehicle } from '../car/model.ts';
import type { Vehicle } from '../car/vehicles.ts';
import { mapMuni } from '../muni/dimensions.ts';
import type { Finishes as MuniFinishes } from '../muni/finish.ts';
import type { Finishes as CableFinishes } from '../cable/finish.ts';
import type { Finishes } from '../r68/finish.ts';
import type { Finishes as TramFinishes } from '../tram/finish.ts';
import { switchLights } from '../rail/guide.ts';
import { trackwork } from '../rail/trackwork.ts';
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

// The app only needs roles that change how Metal shades the surface.
// Colour, textures, metalness and roughness are already part of the mesh.
const subwayFinish = {
    steel: 'alloy', alloy: 'alloy', roof: 'alloy', spring: 'alloy', chrome: 'chrome', sill: 'alloy', glass: 'glass',
    black: 'black', iron: 'detail', rubber: 'detail', oxide: 'detail', marker: 'detail',
    tangerine: 'interior', yellow: 'interior', liner: 'interior', tube: 'illuminated',
    rollsign: 'illuminated', destination: 'illuminated', red: 'tail', beam: 'beam',
    number: 'detail', roundel: 'detail', flag: 'detail',
} satisfies Record<keyof Finishes, string>;

const tramFinish = {
    white: 'paint', blue: 'paint', surround: 'paint', glass: 'glass',
    black: 'black', iron: 'detail', seal: 'detail', metal: 'alloy',
    liner: 'interior', seat: 'interior', priority: 'interior', rail: 'interior', access: 'detail',
    desk: 'illuminated', mirror: 'chrome', green: 'interior', stop: 'interior',
    tube: 'illuminated', amber: 'detail',
    beam: 'beam', red: 'tail', operator: 'detail', inverse: 'detail', number: 'detail', fleet: 'detail',
    sign: 'illuminated', sideSign: 'illuminated',
} satisfies Record<keyof TramFinishes, string>;

const muniFinish = {
    skin: 'paint', belt: 'paint', stripe: 'paint', mask: 'paint', skirt: 'detail',
    steel: 'alloy', bright: 'chrome', iron: 'detail', seal: 'black', rubber: 'detail', glass: 'glass',
    liner: 'interior', seats: 'interior', rail: 'interior', tube: 'illuminated', amber: 'detail',
    red: 'tail', beam: 'beam', sign: 'illuminated', desk: 'illuminated', worm: 'detail',
    a: 'detail', b: 'detail', sideNumber: 'detail', warning: 'detail', operator: 'detail',
} satisfies Record<keyof MuniFinishes, string>;

const cableFinish = {
    wine: 'paint', ivory: 'paint', blue: 'paint', canvas: 'detail',
    oak: 'detail', lamplit: 'lamplit', rail: 'detail', mahogany: 'detail', boards: 'interior',
    gold: 'alloy', silver: 'chrome', iron: 'detail', black: 'black', glass: 'glass',
    beam: 'beam', red: 'tail', bulb: 'globe',
    front: 'detail', rear: 'detail', line: 'detail', operator: 'detail', sideNumber: 'detail', advert: 'detail',
} satisfies Record<keyof CableFinishes, string>;

const muniRole = (name: string) => muniFinish[name as keyof MuniFinishes];

const materialRole = {
    ...mapMuni(() => muniRole),
    powell: (name: string) => cableFinish[name as keyof CableFinishes],
    opel: (name: string) => name,
    r68: (name: string) => subwayFinish[name as keyof Finishes],
    gvb15g: (name: string) => tramFinish[name as keyof TramFinishes],
} satisfies Record<Vehicle, (name: string) => string>;

async function vehicle(writer: GeometryWriter, id: Vehicle) {
    const car = buildVehicle(id);
    // Bake raised headlights and closed passenger doors. The steering wheel and lamp pivots all
    // rotate about local Z, including the inclination of their shafts.
    car.update(parked(home, id), true, 0, true);
    const roles = new Map<Material, string>(Object.entries(car.materials).map(([name, material]) =>
        [material, materialRole[id](name)]));
    const joints = new Map<string, { name: string; origin: number[]; axis: number[] }>();
    const meshes = parts(car.chassis);
    for (const part of meshes) {
        const parent = part.mesh.parent;
        if (parent instanceof SlidingDoor) part.door = parent.travel();
        let pivot: Object3D | null = part.mesh;
        while (pivot && !pivot.name) pivot = pivot.parent;
        if (!pivot || pivot === car.chassis) throw new Error('Missing moving part on ' + id);
        const m = pivot.matrixWorld.elements;
        part.joint = pivot.name;
        // Origins inherit the model scale. Rotation axes must remain unit vectors.
        const axis = new Vector3().setFromMatrixColumn(pivot.matrixWorld, 2).normalize().toArray();
        joints.set(pivot.name, { name: pivot.name, origin: m.slice(12, 15), axis });
        part.role = roles.get(part.mesh.material) ?? 'detail';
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
    const { silhouettes, ...vehicleModel } = await vehicle(writer, 'opel');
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
    // Append the train after the existing draws. Unrelated terrain and
    // village slices keep their offsets when adding a vehicle.
    const opel = { ...vehicleModel, shadow: await writer.write(silhouettes) };
    async function railVehicle(id: Exclude<Vehicle, 'opel'>) {
        const { silhouettes, ...model } = await vehicle(writer, id);
        return { ...model, shadow: await writer.write(silhouettes) };
    }
    const vehicles = {
        opel, r68: await railVehicle('r68'), gvb15g: await railVehicle('gvb15g'),
        boeing: await railVehicle('boeing'), breda: await railVehicle('breda'), siemens: await railVehicle('siemens'),
        powell: await railVehicle('powell'),
    } satisfies Record<Vehicle, typeof opel>;
    // The permanent way can be culled in tiles. The selected lights
    // change independently of the camera, even when stopped.
    const railBeds = await scenery(writer, [trackwork(surface)], []);
    const switchLamps = [];
    for (const [line, mesh] of switchLights(surface).lights) {
        const glow = parts(mesh);
        for (const part of glow) part.role = 'lens';
        switchLamps.push({ line, mesh: await writer.write(glow) });
    }
    const decals = await writer.decals(archive);
    const catalog = {
        version: 10, survey: survey(), vehicles, railBeds, switchLamps, maps, models, canopies, trees,
        heights, sites, shapes, leaf, verges: roots, blocks, stationary, lights,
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
