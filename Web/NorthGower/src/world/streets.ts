import { Color, Group, Vector3 } from 'three';
import type { Elevation } from './elevation.ts';
import { Faces } from './geometry.ts';
import { randomAt } from './random.ts';
import { driveEntrances } from './buildings.ts';
import { onWalkway } from './walkways.ts';
import { cableSag, hydro, lamps, radioTower } from './neighbourhood.ts';
import { onStreet } from './margins.ts';
import { barriers, bearing, junctions, nearestRoad, offset, roads, type Point } from './roads.ts';
import { canvas, canvasMap } from './textures.ts';
import { bracket, schoolPlaque, type Fixture } from './streetLights.ts';
import { tiles } from './tiles.ts';
import { roadsideRails } from './spans.ts';
import { highwaySigns } from './highwaySigns.ts';
import { signsAt } from './traffic.ts';

const metal = new Color(0x969b9c), night = new Color(0x252a2d);
const white = new Color(0xf8f7eb), wood = new Color(0x8b7358);
const red = new Color(0xd33a20);

function at(p: Point, y: number) {
    return new Vector3(p.x, y, p.z);
}

function local(p: Point, angle: number, elevation: Elevation) {
    const base = elevation(p);
    return (x: number, y: number, z: number) => at(offset(p, angle, x, z), base + y);
}

function powerLines(elevation: Elevation) {
    const pole = new Color(0x675343), wire = new Color(0x333230), ceramic = new Color(0x53625c);
    const zone = [schoolPlaque(false), schoolPlaque(false, true)];
    const crossing = [schoolPlaque(true), schoolPlaque(true, true)];
    return tiles(hydro, 290, (p, batch) => {
        const geom = batch.surface();
        const v = local(p, p.heading, elevation);
        const { height, light, style } = p;
        const timber = pole.clone().lerp(wood, randomAt(p)());
        const phone = style === 'phone';
        const branch = style === 'service';
        const deep = style === 'distribution';
        const crossarm = deep || style === 'primary';
        const half = deep ? light ? 0.87 : 1.38 : 0.69;
        const drop = deep ? 0.73 : 1.11;
        const arm = height - drop;
        geom.beam(v(0, -0.17, 0), v(0, height, 0), phone ? 0.136 : 0.173, 0.099, timber, 9);
        if (crossarm) {
            geom.beam(v(-half, arm, 0), v(half, arm, 0), 0.078, 0.078, timber, 4);
            for (const side of [-1, 1]) {
                geom.beam(v(0, arm - 0.54, 0), v(0.67 * half * side, arm, 0), 0.025, 0.025, metal, 4);
            }
        }
        if (light) {
            // Hanging arms always reach over the pavement, even if the
            // wire has just crossed to the other side of the road.
            const frame = local(p, bearing(p, nearestRoad(p)) - Math.PI / 2, elevation);
            batch.fixtures.push(bracket(geom, frame, light));
            if (light.sign) {
                const faces = light.sign === 'zone' ? zone : crossing;
                const top = light.sign === 'zone' ? 3.08 : 3.44;
                for (const [i, texture] of faces.entries()) {
                    const z = i ? 0.19 : 0.205;
                    batch.surface(texture, true).quad(v(0.39, 2.27, z), v(-0.39, 2.27, z),
                        v(-0.39, top, z), v(0.39, top, z), white);
                }
            }
        }
        const cans = p.cans ?? (deep && randomAt(p)() < 0.16 ? 1 : 0);
        for (let i = 0; i < cans; i++) {
            const x = i ? 0.42 : -0.42;
            const y = height - (light ? 3.44 : 2.71);
            geom.beam(v(0, y + 0.49, 0), v(x, y + 0.49, 0), 0.065, 0.065, metal);
            geom.beam(v(x, y, 0), v(x, y + 0.74, 0), 0.24, 0.25, metal, 10);
            geom.beam(v(x, y + 0.74, 0), v(x, y + 0.81, 0), 0.27, 0.27, ceramic, 10);
            geom.beam(v(x, y + 0.81, 0), v(x, y + 0.97, 0), 0.073, 0.046, ceramic);
        }
        const last = p.previous;
        const prev = last && local(last, last.heading, elevation);
        function cable(x: number, drop: number, slack: number, radius: number) {
            if (!last || !prev) return;
            const start = v(x, height - drop, 0);
            const end = prev(x, last.height - drop, 0);
            const sag = slack * cableSag(p, last);
            let a = start;
            for (let i = 1; i <= 10; i++) {
                const t = i / 10;
                const b = start.clone().lerp(end, t);
                b.y -= 4 * sag * t * (1 - t);
                geom.beam(a, b, radius, radius, wire, 3);
                a = b;
            }
        }
        if (crossarm) {
            for (const side of [-1, 0, 1]) {
                const x = side * (half - 0.16);
                const y = side ? arm + 0.24 : height + 0.19;
                geom.beam(v(x, y - 0.25, 0), v(x, y, 0), 0.078, 0.046, ceramic, 6);
                cable(x, height - y, 0.81, 0.015);
            }
        } else {
            // The shorter second row beside Roger Stevens has a pair
            // of heavy lines on the side of the pole and no top arm.
            for (const drop of [0.42, phone || branch ? 1.43 : 1.98]) {
                geom.beam(v(0, height - drop, 0), v(0.25, height - drop, 0), 0.049, 0.061, metal);
                cable(0.24, drop, 1.07, phone ? 0.031 : 0.022);
            }
        }
        if (deep) {
            const low = height - 3.54;
            geom.beam(v(-0.59, low, 0), v(0.59, low, 0), 0.068, 0.068, timber, 4);
            for (const side of [-0.42, 0.42]) cable(side, 3.47, 0.88, 0.022);
            cable(0, 4.2, 1, 0.034);
        }
    });
}

function mailboxes(elevation: Elevation) {
    return tiles(driveEntrances, 174, (h, batch) => {
        const { kerb, paths, width, door } = h.drive;
        const angle = bearing(kerb, paths[0][1]);
        const post = offset(kerb, angle, (width / 2 + 0.91) * (door < 0 ? 1 : -1), 1.19);
        if (onStreet(post, 0.49) || onWalkway(post)) return;
        const v = local(post, angle, elevation);
        const geom = batch.surface();
        const tint = randomAt(h)() < 0.77 ? night : metal;
        geom.beam(v(0, 0, 0), v(0, 1.09, 0), 0.078, 0.076, wood, 4);
        geom.beam(v(0, 0.72, 0), v(0, 1.04, -0.34), 0.05, 0.048, wood, 4);
        geom.beam(v(0, 1.05, 0.1), v(0, 1.05, -0.58), 0.079, 0.079, wood, 4);
        geom.beam(v(0, 1.246, -0.53), v(0, 1.246, 0.034), 0.139, 0.139, tint, 14);
        for (const side of [-1, 1]) {
            const x = side * 0.137;
            geom.quad(v(x, 1.104, -0.53), v(x, 1.104, 0.034), v(x, 1.25, 0.034), v(x, 1.25, -0.53), tint);
        }
        for (const z of [-0.53, 0.034]) {
            geom.quad(v(-0.137, 1.104, z), v(0.137, 1.104, z), v(0.137, 1.25, z), v(-0.137, 1.25, z), night);
            for (let j = 0; j < 8; j++) {
                const tip = (a: number) => v(Math.cos(a) * 0.137, 1.25 + Math.sin(a) * 0.137, z);
                geom.quad(v(0, 1.25, z), tip(j * Math.PI / 8), tip((j + 1) * Math.PI / 8), v(0, 1.25, z), night);
            }
        }
        geom.beam(v(0.15, 1.2, -0.25), v(0.15, 1.52, -0.25), 0.015, 0.015, red, 4);
        geom.quad(v(0.15, 1.43, -0.25), v(0.15, 1.43, -0.36), v(0.15, 1.52, -0.36), v(0.15, 1.52, -0.25), red);
        geom.beam(v(0, 1.38, -0.56), v(0, 1.38, -0.48), 0.018, 0.018, metal, 4);
    });
}

function regulatorySign(giveWay: boolean, back = false) {
    const ctx = canvas(256, 256);
    ctx.translate(128, giveWay ? 90 : 128);
    const sides = giveWay ? 3 : 8;
    const layers = giveWay ? [['#bd2014', 145], ['white', 99]] as const : [['white', 134], ['#bd2014', 125]] as const;
    for (const [color, radius] of layers) {
        ctx.fillStyle = back ? '#9d9e9d' : color;
        ctx.beginPath();
        for (let i = 0; i < sides; i++) {
            const angle = giveWay ? Math.PI / 2 + 2 * Math.PI * i / 3 : (i + 0.5) * Math.PI / 4;
            ctx.lineTo(Math.cos(angle) * radius, Math.sin(angle) * radius);
        }
        ctx.fill();
    }
    if (!giveWay && !back) {
        ctx.textAlign = 'center';
        ctx.fillStyle = 'white';
        ctx.font = 'bold 78px Arial';
        ctx.fillText('STOP', 0, 26, 219);
    }
    return canvasMap(ctx);
}

function allWayPlaque() {
    const ctx = canvas(384, 148);
    ctx.fillStyle = 'white';
    ctx.fillRect(0, 0, 384, 148);
    ctx.fillStyle = '#bb2114';
    ctx.fillRect(5, 5, 374, 138);
    ctx.textAlign = 'center';
    ctx.fillStyle = 'white';
    ctx.font = 'bold 66px Arial';
    ctx.fillText('ALL WAY', 192, 72, 340);
    ctx.font = 'bold 40px Arial';
    ctx.fillText('TOUTES DIRECTIONS', 192, 123, 340);
    return canvasMap(ctx);
}

export function blade(name: string) {
    const ctx = canvas(512, 80);
    ctx.fillStyle = '#12448b';
    ctx.fillRect(0, 0, 512, 80);
    ctx.strokeStyle = ctx.fillStyle = 'white';
    ctx.lineWidth = 3;
    ctx.strokeRect(4, 4, 504, 72);
    ctx.font = 'bold 49px Arial';
    ctx.textAlign = 'center';
    ctx.fillText(name, 256, 57, 472);
    return canvasMap(ctx);
}

function signs(elevation: Elevation) {
    const names = new Map([...new Set(roads.map(r => r.name))].map(name => [name, blade(name)]));
    const stop = regulatorySign(false), giveWay = regulatorySign(true);
    const back = regulatorySign(false, true), triangle = regulatorySign(true, true);
    const plaque = allWayPlaque();
    return tiles(junctions, 213, (node, batch) => {
        const geom = batch.surface();
        const approach = node.approaches;
        if (barriers.includes(node)) {
            const v = local(node, approach[0].outward, elevation);
            for (const x of [-4, -1, 1, 4]) geom.beam(v(x, 0, 0), v(x, 1.14, 0), 0.08, 0.08, metal, 6);
            for (let i = -12; i < 12; i++) {
                const x = i * 0.4;
                geom.quad(v(x, 0.5, 0), v(x + 0.4, 0.5, 0), v(x + 0.7, 1.08, 0), v(x + 0.3, 1.08, 0),
                    i % 2 ? white : red);
            }
        }
        let named = false;
        for (const { kind, post, outward } of signsAt(node)) {
            const v = local(post, outward, elevation);
            geom.beam(v(0, 0, 0), v(0, named ? 2.4 : 3.22, 0), 0.044, 0.044, metal);
            const yieldSign = kind === 'yield';
            for (const side of [1, -1]) {
                const face = yieldSign ? giveWay : stop;
                const z = 0.065 + side * 0.012;
                batch.surface(side === 1 ? face : yieldSign ? triangle : back, true).quad(
                    v(0.39, 1.76, z), v(-0.39, 1.76, z), v(-0.39, 2.54, z), v(0.39, 2.54, z), white);
            }
            if (kind === 'allWay') {
                batch.surface(plaque).quad(v(0.32, 1.5, 0.06), v(-0.32, 1.5, 0.06),
                    v(-0.32, 1.74, 0.06), v(0.32, 1.74, 0.06), white);
            }
            if (named) continue;
            named = true;
            const blades = new Set<string>();
            for (const a of approach) {
                if (blades.has(a.road.name)) continue;
                const y = 2.64 + blades.size * 0.32;
                blades.add(a.road.name);
                for (const side of [-1, 1]) {
                    const plane = local(post, a.outward + side * Math.PI / 2, elevation);
                    batch.surface(names.get(a.road.name)).quad(
                        plane(0.95, y, 0.021), plane(-0.95, y, 0.021), plane(-0.95, y + 0.292, 0.021), plane(0.95, y + 0.292, 0.021), white);
                }
            }
        }
    });
}

function mast(elevation: Elevation) {
    const { x, z, height } = radioTower;
    const base = elevation(radioTower);
    const tower = new Faces();
    const edge = (i: number, y: number) => {
        const angle = i * Math.PI * 2 / 3;
        const r = 1.68 - y * 0.011;
        return new Vector3(x + Math.cos(angle) * r, base + y, z + Math.sin(angle) * r);
    };
    for (let side = 0; side < 3; side++) {
        tower.beam(edge(side, -0.5), edge(side, height), 0.147, 0.085, metal, 5);
        for (let level = 0; level < 28; level++) {
            const y = level * height / 28, next = (level + 1) * height / 28;
            tower.beam(edge(side, y), edge(side + 1, next), 0.064, 0.064, metal, 3);
            tower.beam(edge(side, next), edge(side + 1, next), 0.054, 0.054, metal, 3);
        }
        for (const y of [height - 2.6, height - 8.1]) {
            tower.beam(edge(side, y), edge(side, y + 2.38), 0.41, 0.42, white, 4);
        }
    }
    return tower.mesh();
}

function lampPosts(elevation: Elevation, fixtures: Set<Fixture>) {
    const poles = new Faces();
    const timber = new Color(0x70533f);
    for (const p of lamps) {
        const heading = bearing(p, nearestRoad(p)) - Math.PI / 2;
        const v = local(p, heading, elevation);
        if (p.wood) poles.beam(v(0, 0, 0), v(0, p.height + 0.19, 0), 0.159, 0.104, timber, 8);
        else poles.beam(v(0, 0, 0), v(0, p.height, 0), 0.128, 0.066, metal, 8);
        fixtures.add(bracket(poles, v, p));
    }
    return poles.mesh();
}

export function streets(elevation: Elevation) {
    const group = new Group();
    const power = powerLines(elevation);
    const details = [
        mailboxes(elevation), signs(elevation), highwaySigns(elevation), power, roadsideRails(elevation),
    ];
    group.add(mast(elevation), lampPosts(elevation, power.fixtures), ...details.map(item => item.group));
    return {
        group, details, fixtures: power.fixtures,
        follow(p: Point) {
            for (const item of details) item.follow(p);
        },
    };
}
