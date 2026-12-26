import { Color, type WebGLProgramParametersWithUniforms } from 'three';
import { cornerInn, gambrelCottage, innSign, pairedHips } from './andrewStreet.ts';
import { archivesSigns, library, oldGarage, townHall } from './archives.ts';
import type { Elevation } from './elevation.ts';
import type { Seasons } from './seasons.ts';
import { bungalow, crossGable, dormers, hillside, saltbox, splitLevel, staggered } from './homeWings.ts';
import { portico, twoStorey } from './courtHomes.ts';
import { farmSites, isFarm } from './farmSites.ts';
import { farm, farmMaterials } from './farms.ts';
import { fireHall, stationSigns, westOffice } from './fireHall.ts';
import { kitchen, pizzaSigns, pizzeria, twinDoors } from './northCorner.ts';
import { fourthLine } from './fourthLine.ts';
import { exterior, type Exterior, type HouseTextures } from './exterior.ts';
import { churchStreet } from './churchStreet.ts';
import { serviceSigns, workshop } from './workshop.ts';
import { holyTrinity, trinityBoard } from './holyTrinity.ts';
import { unitedChurch, churchBoard } from './unitedChurch.ts';
import { buildingFrame } from './geometry.ts';
import { clubhouse, equipmentStore, porch, shelter } from './parkBuildings.ts';
import { westPark, eastPark } from './parkEquipment.ts';
import { parkBoard, recreationCentre } from './recreationCentre.ts';
import { chainLink } from './playground.ts';
import { publicSchool, schoolMaterials, schoolyard } from './school.ts';
import type { FacadeAtlas } from './facadeAtlas.ts';
import { facades, wallLight } from './facades.ts';
import { randomAt } from './random.ts';
import { buildings, facade, yard, type Building } from './buildings.ts';
import { lumberSigns, lumberYard } from './lumberYard.ts';
import { plazaSigns, shops } from './plaza.ts';
import { profile } from './roofs.ts';
import { roofline } from './roofline.ts';
import { craigHouse } from './craigHouse.ts';
import { beggs, creekHouse, kelly } from './heritageHomes.ts';
import { doubleGallery, hillHouse, whiteGable } from './villageHomes.ts';
import { shopSign, storefront } from './storefront.ts';
import { tiles, type Batch } from './tiles.ts';
import type { Textures } from './textures.ts';
import { spaceForGarden } from './walkways.ts';

const cream = new Color(0xeee8d9), soffit = new Color(0xb2a99c), shadow = new Color(0x342f2d);
const masonry = new Color(0xa09a8d);
const siding = [0xf5eddb, 0xb7c1c3, 0xd5c5b6, 0xf6f2e8, 0x858c80, 0xb7ad9f, 0xc8ced0, 0xe2d6b9];
const shingles = [0x705e55, 0x4d4e51, 0x4f433c, 0x864b3f, 0x504d48, 0x4b5358];
const shutters = [0x444d45, 0x592e2a, 0x26343d, 0x6e6862, 0x303437];

const roofColours: Record<string, number> = {
    night: 0x343638, slate: 0x404249, grey: 0x565659, silver: 0x8b8984,
    oak: 0x706054, walnut: 0x574a43, clay: 0x864637, sand: 0x927566,
};
const wallColours: Record<string, number> = {
    white: 0xf4f2ed, cream: 0xe2d6b9, pearl: 0xc6cfce, smoke: 0x878c8f, red: 0xf0e3d8, buff: 0xe7d4bd,
};

function garageDoors(house: Building, shell: Exterior, batch: Batch, materials: HouseTextures) {
    const { drive, width, depth, style } = house;
    if (!drive) return;
    const { box, v } = shell;
    const x = drive.door, z = depth / 2 + (style || house.ridge ? 0.12 : 0.48);
    const span = Math.min(drive.width, 5.28, width - 0.68);
    const doors = drive.twin ? 2 : 1;
    const w = (span + 0.36) / doors - 0.36;
    // A wide door repeats the same stamping twice. Paired doors share
    // the pattern and paint, with one handle on each opening.
    const pattern = Math.floor(randomAt(drive.front)() * 4);
    const row = pattern * 0.25;
    const paint = drive.dark ? new Color(0x363b40) : cream;
    for (let i = 0; i < doors; i++) {
        const centre = x + (i - (doors - 1) / 2) * (w + 0.36);
        const a = centre - w / 2, b = centre + w / 2;
        box(centre, -0.09, z, w + 0.21, 2.53, 0.16, shadow);
        batch.surface(materials.garage).quad(v(a, -0.08, z + 0.1), v(b, -0.08, z + 0.1),
            v(b, 2.35, z + 0.1), v(a, 2.35, z + 0.1), paint, w > 3.72 ? 2 : 1, [row, row + 0.25]);
        const grip = pattern === 2 ? 0.88 : 0.51;
        for (const side of [-1, 1]) box(centre + side * 0.086, grip, z + 0.132, 0.036, 0.061, 0.065, shadow);
        box(centre, grip + 0.018, z + 0.17, 0.204, 0.03, 0.024, shadow);
        box(centre, 2.39, z + 0.09, w + 0.36, 0.14, 0.12, cream);
        for (const side of [-1, 1]) box(centre + side * (w / 2 + 0.105), -0.12, z + 0.09, 0.14, 2.54, 0.091, cream);
    }
    for (const side of [-1, 1]) {
        const post = x + side * (span / 2 + 0.34);
        box(post, 1.71, z, 0.14, 0.23, 0.25, shadow);
        box(post, 1.75, z + 0.12, 0.11, 0.14, 0.09, soffit);
    }
}

function build(site: Building, baseY: number, batch: Batch, materials: HouseTextures) {
    // The survey rectangle includes the low porch. Set the wall back
    // from its edge while keeping the path, map and collision plan intact.
    const recess = site.style?.recess ?? 0;
    const house = recess ? { ...site, ...yard(site, 0, -recess / 2), depth: site.depth - recess } : site;
    const random = randomAt(site);
    const pick = (options: number[]) => new Color(options[Math.floor(random() * options.length)]);
    const { width, depth, height, drive, style } = house;
    const front = depth / 2;
    const half = width / 2;
    const paint = style ? new Color(wallColours[style.wall]) : pick(siding);
    const roof = style ? new Color(roofColours[style.shingles]) : pick(shingles);
    if (house.ridge?.tint) roof.setHex(house.ridge.tint);
    roof.multiplyScalar(2.15);
    const accent = pick(shutters);
    const masonryType = style?.baseWall ?? style?.wall;
    const brick = style ? masonryType === 'red' || masonryType === 'buff' : random() < 0.51;
    const pitch = profile(house);
    const { eave } = pitch;
    const storeys = eave > 5.2 ? 2 : 1;
    const shell = exterior(house, baseY, batch, materials);
    const { v, box, solid, glass, tiles: roofTiles } = shell;
    const { garageWidth, slot, bays, spacing, bay, door } = facade(house);
    const porch = style ? style.role === 'home' && !style.endEntry && style.porchGable === undefined &&
        storeys > 1 && width >= 10 : !!drive && width >= 14 && random() < 0.74 &&
            spaceForGarden(v(bay(slot), 0, front + 1.9));
    const clapboard = batch.surface(materials.siding);
    const wall = brick ? batch.surface(materials.brick) : clapboard;
    const brickColor = masonryType === 'buff' ? new Color(1.92, 2.21, 1.48) :
        style?.baseWall ? new Color(2.03, 1.09, 0.78) : new Color(0xfce7d2).multiplyScalar(0.62 + random() * 0.58);
    const color = brick ? brickColor : paint;
    const wallColor = color.clone().multiplyScalar(0.87);
    const repeat = brick ? 1.2 : 1.07;
    const overhang = 0.43;
    const edge = front + overhang;
    const garden = randomAt({ x: site.z, z: site.x });
    const bushes = batch.surface(materials.maple, true);
    const evergreen = batch.surface(materials.spruce, true);
    function shrub(x: number, z: number, yew: boolean) {
        if (!spaceForGarden(v(x, 0, z))) return;
        const foliage = yew ? evergreen : bushes;
        const h = yew ? 1.2 + garden() * 1.1 : 0.62 + garden() * 0.64;
        const tint = yew ? new Color(0x94ad93) : new Color(0xb4aa8d);
        for (let k = 0; k < 15; k++) {
            const a = k * 2.4;
            const u = x + Math.cos(a) * (yew ? 0.36 : 0.71) * garden();
            const w = z + Math.sin(a) * 0.45;
            const dx = Math.sin(a) * 0.76, dz = Math.cos(a) * 0.76;
            const top = h * (0.76 + 0.33 * garden());
            foliage.quad(v(u + dx, -0.04, w + dz), v(u - dx, -0.04, w - dz),
                v(u - dx, top, w + 0.22 - dz), v(u + dx, top, w + 0.22 + dz), tint, 1, 1, 0.12);
        }
    }
    garageDoors(house, shell, batch, materials);
    switch (style?.design) {
        case 'bungalow': return bungalow(house, shell, eave, brickColor, roof);
        case 'dormers': return dormers(house, shell, eave, brickColor, roof);
        case 'hillside': return hillside(house, shell, paint, roof);
        case 'staggered': return staggered(house, shell, eave, paint, roof);
        case 'crossGable': return crossGable(house, shell, eave, paint, roof);
        case 'saltbox': return saltbox(house, shell, eave, paint, roof);
        case 'splitLevel': return splitLevel(house, shell, eave, roof);
    }
    if (style?.role === 'home' && (style.design === 'landing' || style.design === 'veranda')) {
        twoStorey(house, shell, paint, roof);
        shrub(half - 0.43, front + 2.68, true);
        shrub(-half + 0.37, front + 2.23, false);
        return;
    }
    shell.pitched({ x: 0, z: 0, width, depth, peak: height, roof, tint: paint, overhang, ...pitch });
    box(0, -2.4, 0, width + 0.05, 2.72, depth + 0.05, masonry);
    for (const side of [-1, 1]) {
        const z = side * front, x = side * half;
        wall.quad(v(-x, 0.3, z), v(x, 0.3, z), v(x, eave, z), v(-x, eave, z),
            color, width / repeat, (eave - 0.3) / repeat, 0.76);
        wall.quad(v(x, 0.3, z), v(x, 0.3, -z), v(x, eave, -z), v(x, eave, z),
            wallColor, depth / repeat, (eave - 0.3) / repeat, 0.77);
        for (const incline of [-1, 1]) {
            box(x, 0.32, front * incline, 0.11, eave - 0.32, 0.11, soffit);
            const drain = x - 0.18 * side;
            box(drain, 0.25, edge * incline - 0.34 * incline, 0.093, eave - 0.25, 0.09, cream);
            solid.beam(v(drain, 0.28, (front + 0.09) * incline), v(drain, 0.064, (front + 0.54) * incline),
                0.064, 0.064, soffit, 4);
        }
        if (width > 7 && depth > 4 && style?.role !== 'garage') {
            const windows = Math.max(1, Math.floor(depth / 4));
            const sideShutters = garden() < 0.45;
            const landscaped = !style && garden() < 0.68;
            for (let i = 0; i < windows; i++) {
                const z0 = depth * ((i + 0.5) / windows - 0.5);
                if (landscaped) {
                    shrub(x + side, z0, false);
                    if (garden() < 0.45) shrub(x + side, z0 + 1.47, true);
                }
                for (let floor = 0; floor < storeys; floor++) {
                    const y = floor * 2.68 + 1.15;
                    box(x, y - 0.08, z0, 0.14, 1.34, 1.29, cream);
                    const wx = x + 0.076 * side;
                    if (sideShutters) for (const trim of [-1, 1])
                        box(wx, y - 0.06, z0 + trim * 0.81, 0.078, 1.29, 0.31, accent);
                    glass.quad(v(wx, y, z0 + 0.55), v(wx, y, z0 - 0.55),
                        v(wx, y + 1.19, z0 - 0.55), v(wx, y + 1.19, z0 + 0.55),
                        cream.clone().multiplyScalar(0.42 + garden() * 0.76));
                }
            }
        }
    }
    function gable(x: number, run: number, low: number, peak: number, tip: number) {
        const z = tip - 0.32;
        clapboard.quad(v(x - run, low, z), v(x + run, low, z), v(x, peak, z), v(x, peak, z),
            paint, 1, peak - low);
        for (const side of [-1, 1]) {
            const sideX = x + run * side;
            roofTiles.quad(v(sideX, low, tip), v(sideX, low, 0),
                v(x, peak, 0), v(x, peak, tip), roof, 2, tip / 2.6);
            solid.quad(v(sideX, low - 0.16, tip), v(x, peak - 0.16, tip),
                v(x, peak, tip), v(sideX, low, tip), cream);
        }
        box(x, low - 0.17, z, run * 2, 0.17, 0.67, cream);
    }

    if (drive && !style && !house.ridge) {
        const x = drive.door;
        box(x, 0.01, front + 0.21, garageWidth, 2.64, 0.51, paint);
        gable(x, garageWidth / 2 + 0.18, 2.64, Math.min(4.44, height - 0.08), front + 0.91);
    }
    if (style?.role === 'garage' && style.design === 'landing') {
        for (const z of [-1.59, 1.39]) {
            shell.sash(-half, 0.94, z, 1.11, 1.74, -Math.PI / 2);
        }
    }
    if (style?.role === 'garage' || width < 7 || depth < 4 || eave < 2.43) return;
    if (style?.design === 'portico' && style.role === 'home') {
        portico(house, shell, roof);
        for (const side of [-1, 1]) {
            shrub(door + 3.89 * side, front + 1.28, true);
            shrub(door + 4.66 * side, front + 1.07, false);
            shrub(door + 5.93 * side, front + 1.04, false);
        }
        return;
    }
    if (style?.porchGable !== undefined) {
        const run = Math.min(3.48, half - Math.abs(style.porchGable) - 0.15);
        gable(style.porchGable, run, eave, height - 0.06, front + 1.27);
    }
    if (random() > 0.39) {
        // The old fixed offset can put a chimney in the air beside
        // a steep or off-centre roof. Keep its base under the ridge.
        const end = (pitch.across ? half : front) - pitch.hip;
        const along = (random() * 2 - 1) * Math.max(0, end - 0.52);
        const x = pitch.across ? along : pitch.ridgeOffset;
        const z = pitch.across ? pitch.ridgeOffset : along;
        box(x, height - 1.8, z, 0.81, 2.61, 0.74, brick ? new Color(0x805240) : masonry);
        box(x, height + 0.8, z, 0.92, 0.13, 0.83, shadow);
    }
    const shuttersOn = random() > 0.28;
    for (let i = 0; i < bays; i++) {
        const x = bay(i);
        if (i !== slot && !style?.endEntry && random() < 0.9) {
            shrub(x, front + (recess ? recess + 0.88 : porch ? 2.36 : 0.92), random() < 0.33);
        }
        for (let floor = i === slot ? 1 : 0; floor < storeys; floor++) {
            const y = 0.95 + floor * 2.7;
            const w = Math.min(2.2, spacing * 0.565);
            box(x, y - 0.095, front, w + 0.185, 1.571, 0.19, cream);
            glass.quad(v(x - w / 2, y, front + 0.1), v(x + w / 2, y, front + 0.1),
                v(x + w / 2, y + 1.39, front + 0.1), v(x - w / 2, y + 1.39, front + 0.1), cream);
            box(x, y - 0.14, front + 0.1, w + 0.34, 0.094, 0.19, soffit);
            if (shuttersOn) for (const side of [-1, 1])
                box(x + side * (w / 2 + 0.274), y - 0.036, front + 0.07, 0.32, 1.51, 0.088, accent);
        }
    }
    if (slot < 0) return;
    box(door, 0.309, front, 1.24, 2.135, 0.25, cream);
    box(door, 0.32, front + 0.14, 1.027, 2.04, 0.066, accent);
    box(door, 1.4, front + 0.18, 0.6, 0.72, 0.03, shadow);
    box(door + 0.4, 1.21, front + 0.18, 0.072, 0.154, 0.115, new Color(0xbf9564));
    if (recess) {
        const w = style?.endEntry ? width / 3 + 0.2 : width + 0.34;
        const centre = style?.endEntry ? door : 0;
        shell.canopy(centre, 2.92, front - 0.05, w, recess + 0.35, (recess + 0.35) / 3, roof);
        box(centre, -0.81, front + recess / 2, w - 0.2, 1.14, recess, masonry);
        box(centre, 2.78, front + recess / 2, w - 0.1, 0.14, recess + 0.29, cream);
        for (const s of [-1, 1]) {
            const x = centre + s * (w / 2 - 0.34);
            box(x, 0.31, front + recess - 0.18, 0.17, 2.52, 0.17, cream);
            box(x, 0.33, front + recess - 0.18, 0.31, 0.68, 0.31, masonry);
        }
        shell.steps(door, 0.19, front + recess, 2.24);
        return;
    }
    if (porch) {
        const w = Math.min(7.4, width - garageWidth - 0.2);
        box(door, 0, front + 0.845, w, 0.32, 1.77, masonry);
        box(door, 2.56, front + 0.88, w, 0.19, 1.89, cream);
        roofTiles.quad(v(door - w / 2, 2.75, front + 1.82), v(door + w / 2, 2.75, front + 1.82),
            v(door + w / 2, 3.14, front), v(door - w / 2, 3.14, front), roof, w / 2, 0.85);
        for (const side of [-1, 1]) for (const spacing of [0.2, 0.46]) {
            const x = door + side * w * spacing;
            box(x, 0.32, front + 1.54, 0.19, 2.24, 0.19, cream);
            box(x, 0.32, front + 1.54, 0.33, 0.68, 0.33, masonry);
        }
    }
    box(door, -0.48, front + (porch ? 1.88 : 0.45), 1.86, 0.644, 0.84, soffit);
}

export function houses(
    textures: Textures, elevation: Elevation, atlas: FacadeAtlas, year: Seasons,
    glaze?: (shader: WebGLProgramParametersWithUniforms) => void,
) {
    const materials = { ...textures, ...facades() };
    const light = wallLight(atlas, textures.radiance);
    const farmSurfaces = farmMaterials(materials);
    const park = parkBoard();
    const lumber = lumberSigns(), parish = trinityBoard(), pumps = serviceSigns();
    const pizza = pizzaSigns(), inn = innSign();
    const signs = plazaSigns(), archives = archivesSigns(), station = stationSigns();
    const sign = shopSign(), board = churchBoard(), school = schoolMaterials(materials), wire = chainLink();
    return tiles(buildings, 273, (h, batch) => {
        if (h.landmark && isFarm(h.landmark)) return farm(farmSites[h.landmark], batch, elevation, farmSurfaces);
        const y = elevation(h.pad);
        switch (h.landmark) {
            case 'picnicShelter':
                eastPark(batch, elevation, wire);
                return shelter(buildingFrame(h, y, batch.surface()), batch.surface(), batch.surface(farmSurfaces.sheets));
            case 'ballHouse': return clubhouse(exterior(h, y, batch, materials), batch.surface(farmSurfaces.sheets));
            case 'ballStore': return equipmentStore(exterior(h, y, batch, materials), batch.surface(farmSurfaces.sheets));
            case 'ballPorch': return porch(buildingFrame(h, y, batch.surface()));
            case 'taylorHall':
                westPark(batch, elevation, wire);
                return recreationCentre(exterior(h, y, batch, materials), batch, park, elevation);
            case 'school':
                schoolyard(batch, elevation, wire);
                return publicSchool(exterior(h, y, batch, materials), batch, materials, school, elevation);
            case 'cornerInn': return cornerInn(exterior(h, y, batch, materials), batch, farmSurfaces.sheets, inn);
            case 'gambrelCottage': return gambrelCottage(exterior(h, y, batch, materials));
            case 'pairedHips': return pairedHips(exterior(h, y, batch, materials));
            case 'doubleGallery': return doubleGallery(exterior(h, y, batch, materials));
            case 'whiteGable': return whiteGable(exterior(h, y, batch, materials));
            case 'lumber': return lumberYard(exterior(h, y, batch, materials), batch, lumber, farmSurfaces.sheets);
            case 'fireHall': return fireHall(exterior(h, y, batch, materials), batch, station, elevation);
            case 'westOffice': return westOffice(exterior(h, y, batch, materials));
            case 'townHall': return townHall(exterior(h, y, batch, materials), batch, archives);
            case 'kelly': return kelly(exterior(h, y, batch, materials), batch.surface(farmSurfaces.sheets));
            case 'beggs': return beggs(exterior(h, y, batch, materials));
            case 'creekHouse': return creekHouse(exterior(h, y, batch, materials), batch.surface(farmSurfaces.sheets));
            case 'oldGarage': return oldGarage(exterior(h, y, batch, materials), batch, archives, farmSurfaces.sheets);
            case 'library': return library(exterior(h, y, batch, materials), batch, archives);
            case 'plaza': return shops(exterior(h, y, batch, materials), batch, elevation, signs);
            case 'hillHouse': return hillHouse(exterior(h, y, batch, materials));
            case 'grocery': return storefront(y, batch, materials, sign);
            case 'workshop': return workshop(exterior(h, y, batch, materials), batch, pumps, elevation);
            case 'redGarage': case 'serviceGarage': case 'screened': case 'veranda': case 'bay':
                return churchStreet[h.landmark](exterior(h, y, batch, materials), batch, farmSurfaces.sheets);
            case 'trinity': return holyTrinity(exterior(h, y, batch, materials), batch, farmSurfaces.sheets, parish, elevation);
            case 'church': return unitedChurch(exterior(h, y, batch, materials), batch, board);
            case 'twinDoors': return twinDoors(exterior(h, y, batch, materials));
            case 'pizzeria': return pizzeria(exterior(h, y, batch, materials), batch, pizza);
            case 'kitchen': return kitchen(exterior(h, y, batch, materials));
            case 'craigHouse': return craigHouse(h, y, batch, materials);
            case undefined: return build(h, y, batch, materials);
            default: return fourthLine[h.landmark](exterior(h, y, batch, materials));
        }
    }, material => {
        const lit = material.map === materials.garage || material.map === materials.brick ||
            material.map === materials.siding || material.map === materials.limestone ||
            material.map === materials.concrete || material.map === materials.shingles;
        if (material.map === wire) {
            // Distant wire occupies less than half a pixel. Blend coverage
            // in the colour pass but keep a cutout for the shadow pass.
            material.transparent = true;
            material.depthWrite = false;
            material.forceSinglePass = true;
            material.onBeforeCompile = shader => {
                shader.fragmentShader = shader.fragmentShader
                    .replace('#include <map_fragment>', 'diffuseColor.a *= texture2D(map, vMapUv).a;')
                    .replace('#include <alphatest_fragment>', '');
            };
        } else if (material.map === materials.shop || material.map === materials.window) {
            if (material.map === materials.shop) material.defines = { ...material.defines, SHOP_WINDOW: 1 };
            if (glaze) material.onBeforeCompile = glaze;
        } else if (material.map === materials.garage) {
            material.defines = { ...material.defines, GARAGE_DOOR: 1 };
            material.normalMap = materials.garageNormal;
            material.normalScale.setScalar(0.82);
            material.onBeforeCompile = shader => {
                light.shade(shader);
                glaze?.(shader);
            };
        } else if (lit) {
            material.onBeforeCompile = light.shade;
        }
        if (material.map === materials.siding) {
            material.normalMap = materials.sidingNormal;
            material.normalScale.setScalar(0.68);
        }
        if (material.map === materials.limestone) {
            material.normalMap = materials.limestoneNormal;
            material.normalScale.setScalar(0.77);
        }
        if (material.map === materials.brick) {
            material.normalMap = materials.brickNormal;
            material.normalScale.setScalar(0.62);
        }
        if (material.map === materials.shingles) {
            material.normalMap = materials.shingleNormal;
            material.normalScale.setScalar(0.54);
        }
        if (material.map === materials.maple) year.decorate(material, 'shrub');
        if (material.map === materials.spruce) year.decorate(material, 'fir');
        if (!material.map || material.map === materials.shingles || material.map === materials.concrete) {
            year.decorate(material, 'roof');
        }
        if (lit) return light.project;
    }, (house, faces) => roofline(house, elevation, faces));
}
