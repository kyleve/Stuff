import {
    BufferGeometry, CanvasTexture, Mesh, MeshLambertMaterial, PlaneGeometry, Vector2, Vector4,
} from 'three';
import { front, rear } from '../car/dimensions.ts';
import type { Elevation } from './elevation.ts';
import { fields as parcels } from './fields.ts';
import { buildings, structures } from './buildings.ts';
import { playAreas, schoolLot, schoolPaving } from './schoolSite.ts';
import { parkingLots } from './parking.ts';
import { reflectionLayer, viewLayer } from './layers.ts';
import { trees } from './neighbourhood.ts';
import { ditches, type PipeMouth } from './drainage.ts';
import {
    bearing, bulbRadius, bulbs, distance, merges, nearestRoad, offset, paving, type Point, type Pose,
} from './roads.ts';
import { canvas, type Textures } from './textures.ts';
import { waterways } from './waterways.ts';
import { spans } from './spans.ts';
import { bridges } from './bridges.ts';
import { keepRight, medianLines, turnApron, turnLine } from './refuges.ts';
import { approaches, crossing } from './traffic.ts';
import { turf } from './turf.ts';
import { aprons, sideStreets, turnArrows } from './turns.ts';
import { margins } from './margins.ts';
import { slabs } from './walkways.ts';
import { gravelSection, laneSurface } from './laneSurface.ts';
import indirect from './indirect.glsl?raw';
import sunlight from './sunlight.glsl?raw';
import pavement from './pavement.glsl?raw';

// Crop colours stop at the house lots. The green channel follows actual
// drainage lines, including the gaps where a driveway crosses a ditch.
function farmland(span: number) {
    const size = 2048;
    const ctx = canvas(size, size);
    const k = size / span;
    ctx.setTransform(k, 0, 0, k, size / 2, size / 2);
    for (const { rings, code, direction } of parcels) {
        ctx.fillStyle = `rgb(${code}, 0, ${direction})`;
        ctx.beginPath();
        for (const ring of rings) {
            ctx.moveTo(ring[0][0], ring[0][1]);
            for (const [x, z] of ring) ctx.lineTo(x, z);
            ctx.closePath();
        }
        ctx.fill('evenodd');
    }
    ctx.lineJoin = ctx.lineCap = 'round';
    ctx.beginPath();
    for (const { banks } of waterways) {
        for (const ring of banks) {
            ctx.moveTo(ring[0].x, ring[0].z);
            for (const p of ring) ctx.lineTo(p.x, p.z);
            ctx.closePath();
        }
    }
    for (const line of ditches) {
        ctx.moveTo(line[0].x, line[0].z);
        for (const p of line) ctx.lineTo(p.x, p.z);
    }
    for (const [width, colour] of [[4.1, '#004400'], [2.1, '#00e900']] as const) {
        ctx.lineWidth = width;
        ctx.strokeStyle = colour;
        ctx.stroke();
    }
    const texture = new CanvasTexture(ctx.canvas);
    // Preserve the field's crop and direction through partially covered
    // boundary pixels. The shader divides the stored channels by coverage.
    texture.premultiplyAlpha = true;
    texture.flipY = false;
    return texture;
}

// Draw the road network into two masks. R is paving, G is ambient occlusion,
// B is the gravel shoulder. A high resolution patch follows the player so
// kerbs stay sharp without allocating a street-level texture for 10 km².
function landCover(size: number, span: number, pipes: PipeMouth[]) {
    const ctx = canvas(size, size);
    const texture = new CanvasTexture(ctx.canvas);
    texture.flipY = false;
    texture.anisotropy = 4;
    const centre = new Vector2();
    const half = span / 2;
    const path = (points: Point[]) => {
        ctx.beginPath();
        for (const p of points) ctx.lineTo(p.x, p.z);
    };
    function draw(at: Point) {
        centre.set(at.x, at.z);
        const visible = (p: Point, r: number) => Math.abs(p.x - at.x) < half + r && Math.abs(p.z - at.z) < half + r;
        const k = size / span;
        ctx.setTransform(k, 0, 0, k, k * (half - at.x), k * (half - at.z));
        ctx.fillStyle = '#00ff00';
        ctx.fillRect(at.x - half, at.z - half, span, span);
        ctx.lineCap = 'round';
        ctx.lineJoin = 'round';
        // Narrow only the asphalt layer. Where a driveway or a side road
        // meets the highway its own paving should run right up to the lane.
        const fullWidth = ctx.createLinearGradient(0, gravelSection.north, 0, gravelSection.south);
        fullWidth.addColorStop(0, '#ffff00');
        fullWidth.addColorStop(0.012, '#ffff0000');
        fullWidth.addColorStop(0.988, '#ffff0000');
        fullWidth.addColorStop(1, '#ffff00');
        function streetLayer(shoulder: boolean) {
            ctx.strokeStyle = ctx.fillStyle = shoulder ? '#00ffff' : '#ffff00';
            for (const road of paving) {
                path(road.points);
                const highway = road.name === gravelSection.street;
                const apron = highway ? 4.58 : road.width >= 8 ? 1.2 : 0.38;
                ctx.lineWidth = shoulder ? road.width + apron : road.width;
                if (highway && !shoulder) {
                    ctx.strokeStyle = fullWidth;
                    ctx.stroke();
                    ctx.strokeStyle = '#ffff00';
                    ctx.lineWidth = gravelSection.asphalt;
                }
                ctx.stroke();
            }
            for (const strip of aprons) {
                if (!visible(strip, strip.radius)) continue;
                path(strip.edge);
                ctx.closePath();
                ctx.fill();
                if (shoulder) {
                    ctx.lineWidth = 1.95;
                    ctx.stroke();
                }
            }
            for (const end of bulbs) {
                ctx.beginPath();
                ctx.arc(end.x, end.z, bulbRadius + (shoulder ? 0.19 : 0), 0, 2 * Math.PI);
                ctx.fill();
            }
        }
        for (const p of pipes) {
            if (!visible(p, 2)) continue;
            ctx.save();
            ctx.translate(p.x, p.z);
            ctx.rotate(p.heading);
            ctx.scale(0.82, 1.26);
            const soil = ctx.createRadialGradient(0, 0, 0.04, 0, 0, 1);
            soil.addColorStop(0, '#003fc0');
            soil.addColorStop(0.48, '#00b462');
            soil.addColorStop(1, '#00f00000');
            ctx.fillStyle = soil;
            ctx.fillRect(-1, -1, 2, 2);
            ctx.restore();
        }
        streetLayer(true);
        // One fill avoids a hairline through the asphalt at each slab.
        ctx.beginPath();
        for (const strip of margins) {
            if (!visible(strip, strip.radius)) continue;
            const [a, b, c, d] = strip.edge;
            ctx.moveTo(a.x, a.z);
            ctx.lineTo(b.x, b.z);
            ctx.lineTo(c.x, c.z);
            ctx.lineTo(d.x, d.z);
            ctx.closePath();
        }
        ctx.fillStyle = '#ffff00';
        ctx.fill();
        if (visible(crossing, 42)) {
            path(turnApron);
            ctx.fillStyle = '#ffff00';
            ctx.fill();
        }
        if (visible(schoolLot.pose, 150)) {
            for (const area of playAreas) {
                path(area);
                ctx.fillStyle = '#00ffff';
                ctx.fill();
            }
            for (const area of schoolPaving) {
                path(area);
                ctx.fillStyle = '#fff4ae';
                ctx.fill();
            }
        }
        for (const lot of parkingLots) {
            if (!visible(lot.pose, 80)) continue;
            path(lot.edge);
            for (const island of lot.islands ?? []) {
                ctx.moveTo(island[0].x, island[0].z);
                for (const p of island) ctx.lineTo(p.x, p.z);
            }
            ctx.fillStyle = lot.gravel ? '#ffefe5' : '#ffed58';
            ctx.fill('evenodd');
        }
        for (const h of buildings) {
            if (!visible(h, 96)) continue;
            if (h.walk) {
                path(h.walk);
                ctx.lineWidth = 1.21;
                ctx.strokeStyle = '#ffffcd';
                ctx.stroke();
            }
        }
        for (const h of buildings) {
            if (!visible(h, 96)) continue;
            if (h.drive) {
                const { paths, width, light } = h.drive;
                ctx.lineWidth = width;
                ctx.strokeStyle = light ? '#ffee99' : '#ffdf00';
                for (const lane of paths) {
                    path(lane);
                    ctx.stroke();
                }
            }
        }
        // A lane runs just past the shoulder. Trim it to the same curved
        // edge as the road so its end cap can't reach the driving lane.
        streetLayer(false);
        // Keep grass out of the walking surface, including the low end
        // of a driveway ramp. A whole metre of turf can straddle an edge.
        ctx.beginPath();
        for (const slab of slabs) {
            if (!visible(slab, slab.radius)) continue;
            const [a, b, c, d] = slab.corners;
            ctx.moveTo(a.x, a.z);
            ctx.lineTo(b.x, b.z);
            ctx.lineTo(c.x, c.z);
            ctx.lineTo(d.x, d.z);
            ctx.closePath();
        }
        ctx.fillStyle = '#ffff00';
        ctx.fill();
        // Beneath the deck the road gives way to shaded, grassy banks.
        for (const bridge of bridges) {
            if (!visible(bridge, 35)) continue;
            const length = bridge.length / 2 - 1.1;
            path([[-bridge.left, -length], [-bridge.left, length], [bridge.right, length], [bridge.right, -length]]
                .map(([x, z]) => offset(bridge, bridge.heading, x, z)));
            ctx.fillStyle = '#009900';
            ctx.fill();
        }
        for (const h of structures) {
            if (!visible(h, 50)) continue;
            ctx.save();
            ctx.translate(h.x, h.z);
            ctx.rotate(-h.yaw);
            ctx.globalCompositeOperation = 'multiply';
            ctx.fillStyle = '#ffdaff';
            for (let inset = 0; inset < 12; inset++) {
                const margin = 0.011 * inset ** 2;
                if (h.radius !== undefined) {
                    ctx.beginPath();
                    ctx.arc(0, 0, h.radius + margin, 0, Math.PI * 2);
                    ctx.fill();
                } else {
                    ctx.fillRect(-h.width / 2 - margin, -h.depth / 2 - margin,
                        h.width + margin * 2, h.depth + margin * 2);
                }
            }
            ctx.restore();
        }
        ctx.globalCompositeOperation = 'multiply';
        // Fine grit and shade collect where the gutter meets the tar.
        ctx.beginPath();
        for (const strip of margins) {
            if (!visible(strip, strip.radius)) continue;
            const [a, b] = strip.edge;
            ctx.moveTo(a.x, a.z);
            ctx.lineTo(b.x, b.z);
        }
        ctx.lineWidth = 1.32;
        ctx.strokeStyle = '#ffeaff';
        ctx.stroke();
        ctx.lineWidth = 0.94;
        ctx.strokeStyle = '#ffacff';
        ctx.stroke();
        for (const t of trees) {
            if (!visible(t, 14)) continue;
            const radius = Math.min(2.25, t.radius * 0.74);
            const shade = ctx.createRadialGradient(t.x, t.z, 0, t.x, t.z, radius);
            shade.addColorStop(0, '#ff13ff');
            shade.addColorStop(0.18, '#ff88ff');
            shade.addColorStop(0.54, '#ffe2ff');
            shade.addColorStop(1, '#ffffff');
            ctx.fillStyle = shade;
            ctx.fillRect(t.x - radius, t.z - radius, 2 * radius, 2 * radius);
        }
        ctx.globalCompositeOperation = 'source-over';
        texture.needsUpdate = true;
    }
    return { texture, centre, draw, span };
}

// A merging lane tapers into the through lane. Mark the old shoulder
// with dashes until there is no longer room for two cars side by side.
const mergeLines = merges.map(({ name, width, points }) => {
    const outside: Point[] = [], inside: Point[] = [], divider: Point[] = [];
    for (const [i, v] of points.entries()) {
        const heading = bearing(points[i - 1] ?? v, points[i + 1] ?? v);
        const edge = offset(v, heading, width / 2 - 0.24);
        outside.push(edge);
        const centre = nearestRoad(offset(v, heading, -width / 2));
        if (centre.road.name !== name) continue;
        const border = offset(centre, centre.heading, centre.road.width / 2 - 0.39);
        inside.push(border);
        if (distance(edge, border) > 1.64) divider.push(offset(border, centre.heading, -0.39));
    }
    return { outside, inside, divider };
});

// Paint on the road's surface. A separate strip of geometry would cut
// through the hills on long straights or hover over the dips.
function roadPaint(size: number, span: number) {
    const centre = new Vector2();
    const ctx = canvas(size, size);
    const texture = new CanvasTexture(ctx.canvas);
    texture.flipY = false;
    texture.anisotropy = 4;
    function draw(p: Point) {
        centre.set(p.x, p.z);
        const k = size / span;
        ctx.setTransform(k, 0, 0, k, size / 2 - k * p.x, size / 2 - k * p.z);
        ctx.fillStyle = '#000';
        ctx.fillRect(p.x - span / 2, p.z - span / 2, span, span);
        ctx.lineJoin = 'round';
        // Red erases the longitudinal paint under a junction, green
        // adds individual stop bars, merge markings and parking bays.
        const stripe = (path: Point[], colour: string, thickness: number, dash: number[] = []) => {
            ctx.beginPath();
            for (const v of path) ctx.lineTo(v.x, v.z);
            ctx.strokeStyle = colour;
            ctx.lineWidth = thickness;
            ctx.setLineDash(dash);
            ctx.stroke();
        };
        for (const mouth of sideStreets) {
            if (distance(p, mouth.post) > span + 70) continue;
            stripe(mouth.yellow, '#0000ff', 0.12);
            if (mouth.dash.length) stripe(mouth.dash, '#00ff00', 0.14, [3.2, 2.9]);
            for (const line of mouth.white) stripe(line, '#00ff00', 0.13);
            stripe(mouth.stop, '#00ff00', 0.45);
        }
        ctx.fillStyle = '#00ff00';
        for (const arrow of turnArrows) {
            ctx.beginPath();
            for (const v of arrow) ctx.lineTo(v.x, v.z);
            ctx.fill();
        }
        for (const { inside, outside, divider } of mergeLines) {
            stripe(inside, '#ff0000', 0.64);
            stripe(divider, '#00ff00', 0.15, [3.15, 3.15]);
            stripe(outside, '#00ff00', 0.14);
        }
        // Guide the two directions around the nose of the raised median.
        // The blue channel holds yellow paint on either side of the sign.
        ctx.strokeStyle = '#ff0000';
        ctx.lineWidth = 1.08;
        ctx.beginPath();
        const start = offset(keepRight, keepRight.heading, 0, -16.3);
        ctx.moveTo(start.x, start.z);
        ctx.lineTo(keepRight.x, keepRight.z);
        ctx.stroke();
        ctx.strokeStyle = '#0000ff';
        ctx.lineWidth = 0.147;
        for (const line of medianLines) {
            ctx.beginPath();
            for (const p of line) ctx.lineTo(p.x, p.z);
            ctx.stroke();
        }
        // Clear both sets of longitudinal lines inside the lights. The
        // crossings follow each leg because Roger Stevens bends here.
        ctx.strokeStyle = '#ff0000';
        ctx.lineWidth = 10.6;
        ctx.beginPath();
        for (const { outward, stop } of approaches) {
            const end = offset(crossing, outward, 0, stop);
            ctx.moveTo(crossing.x, crossing.z);
            ctx.lineTo(end.x, end.z);
        }
        ctx.stroke();
        ctx.strokeStyle = '#00ff00';
        ctx.lineWidth = 0.17;
        ctx.beginPath();
        for (const point of turnLine) ctx.lineTo(point.x, point.z);
        ctx.stroke();
        for (const { outward, stop, width } of approaches) {
            for (const [along, thickness] of [[stop, 0.46], [stop - 1.36, 0.22], [stop - 4.1, 0.22]]) {
                const left = offset(crossing, outward, -width / 2 + 0.14, along);
                const right = offset(crossing, outward, along === stop ? 0 : width / 2 - 0.14, along);
                ctx.lineWidth = thickness;
                ctx.beginPath();
                ctx.moveTo(left.x, left.z);
                ctx.lineTo(right.x, right.z);
                ctx.stroke();
            }
        }
        for (const lot of parkingLots) {
            if (distance(p, lot.pose) > span + 80) continue;
            ctx.strokeStyle = '#ff0000';
            ctx.lineWidth = 1.55;
            for (const [a, b] of lot.gaps) {
                ctx.beginPath();
                ctx.moveTo(a.x, a.z);
                ctx.lineTo(b.x, b.z);
                ctx.stroke();
            }
            ctx.strokeStyle = '#00dc00';
            ctx.lineWidth = 0.135;
            for (const stripe of lot.stripes) {
                ctx.beginPath();
                for (const v of stripe) ctx.lineTo(v.x, v.z);
                ctx.stroke();
            }
        }
        texture.needsUpdate = true;
    }
    return { texture, centre, draw, span };
}

// Chrome and glass sample a cube with a range of 85 m per face. Reuse
// terrain vertices out to the corners of that cube plus the offset from
// the last terrain update. The 256 px reflections need fewer triangles.
function reflectedTerrain(axis: number[], geometry: PlaneGeometry) {
    const grid = new BufferGeometry();
    grid.setAttribute('position', geometry.getAttribute('position'));
    grid.setAttribute('normal', geometry.getAttribute('normal'));
    grid.setAttribute('uv', geometry.getAttribute('uv'));
    const rows = axis.flatMap((x, i) => {
        const step = Math.abs(x) <= 36 ? 2 : 4;
        return Math.abs(x) <= 160 && x % step === 0 ? [i] : [];
    });
    const index = [];
    for (let z = 1; z < rows.length; z++) {
        const back = rows[z - 1] * axis.length, front = rows[z] * axis.length;
        for (let x = 1; x < rows.length; x++) {
            const left = rows[x - 1], right = rows[x];
            index.push(back + left, front + left, back + right, front + left, front + right, back + right);
        }
    }
    grid.setIndex(index);
    return grid;
}

// Detail stays on the metre lattice as the patch moves. Shared rows
// across the entire mesh keep the outer, coarser steps free of cracks.
function terrainMesh(elevation: Elevation, distant: Elevation) {
    const east = [0];
    for (const [end, step] of [[48, 1], [96, 2], [160, 4], [288, 8], [480, 16], [672, 32], [1184, 64], [1952, 128]]) {
        for (let x = east[east.length - 1] + step; x <= end; x += step) east.push(x);
    }
    const axis = [...east.slice(1).reverse().map(x => -x), ...east];
    const geometry = new PlaneGeometry(1, 1, axis.length - 1, axis.length - 1);
    const position = geometry.getAttribute('position');
    const normal = geometry.getAttribute('normal');
    const size = axis.length;
    const last = size - 1;
    const slope = axis.map((_, i) => 1 / (axis[Math.min(i + 1, last)] - axis[Math.max(0, i - 1)]));
    for (let z = 0; z < size; z++) for (let x = 0; x < size; x++) {
        position.setXYZ(z * size + x, axis[x], 0, axis[z]);
    }
    function move(origin: Point) {
        const sample = { x: 0, z: 0 };
        let i = 0;
        for (const z of axis) {
            sample.z = origin.z + z;
            for (const x of axis) {
                sample.x = origin.x + x;
                // Only the outer rim can extend beyond the metre grid.
                const far = Math.max(Math.abs(sample.x), Math.abs(sample.z)) > 1792;
                position.setY(i++, far ? distant(sample) : elevation(sample));
            }
        }
        // The lattice is fixed. The slope on each axis gives the normal
        // directly, even on the coarse grid at the edge of the view.
        for (let z = 0; z < size; z++) for (let x = 0; x < size; x++) {
            const index = z * size + x;
            const dx = (position.getY(x ? index - 1 : index) - position.getY(x < last ? index + 1 : index)) * slope[x];
            const dz = (position.getY(z ? index - size : index) - position.getY(z < last ? index + size : index)) * slope[z];
            const n = 1 / Math.sqrt(dx * dx + 1 + dz * dz);
            normal.setXYZ(index, dx * n, n, dz * n);
        }
        position.needsUpdate = normal.needsUpdate = true;
    }
    return { geometry, reflection: reflectedTerrain(axis, geometry), move };
}

export function ground(textures: Textures, elevation: Elevation, pipes: PipeMouth[], distant: Elevation) {
    const far = landCover(2048, 3800, pipes);
    const detail = 768;
    const near = landCover(detail, 110, pipes);
    const fields = farmland(far.span);
    const lanes = laneSurface(far.span);
    const paint = roadPaint(detail * 2, 126);
    const terrain = terrainMesh(elevation, distant);
    const chassis = new Vector4();
    const wheels = new Vector4(front.track / 2, front.halfWidth, rear.track / 2, rear.halfWidth);
    far.draw({ x: 0, z: 0 });
    const material = new MeshLambertMaterial();
    const shade: MeshLambertMaterial['onBeforeCompile'] = shader => {
        for (const [name, value] of Object.entries({
            ...textures, ...lanes, fields, chassis, wheels, axle: rear.z, paint: paint.texture, paintOrigin: paint.centre, paintSpan: paint.span,
            localMap: near.texture, regionMap: far.texture,
            localOrigin: near.centre, localSpan: near.span, regionSpan: far.span,
        })) shader.uniforms[name] = { value };
        shader.vertexShader = 'varying vec2 groundPoint;\n' + shader.vertexShader.replace(
            '#include <begin_vertex>', '#include <begin_vertex>\n groundPoint = (modelMatrix * vec4(position, 1.0)).xz;');
        shader.fragmentShader = pavement + shader.fragmentShader.replace(
            '#include <map_fragment>', 'diffuseColor.rgb = surfaceColor(groundPoint);').replace(
            '#include <normal_fragment_maps>', 'normal = normalize(normal + mat3(viewMatrix) * surfaceRelief);').replace(
            '#include <aomap_fragment>', `
                #ifndef BRIDGE_DECK
                    vec3 light = texture2D(daylight, groundPoint / 3584.0 + 0.5).rgb;
                    ${indirect}
                #endif
                ${sunlight}`);
    };
    const deck = new MeshLambertMaterial();
    deck.defines = { BRIDGE_DECK: 1 };
    material.onBeforeCompile = shade;
    deck.onBeforeCompile = shade;
    // The geometry always surrounds the car. Its bounds do not need
    // recalculating when the terrain moves underneath the camera.
    const plane = new Mesh(terrain.geometry, material);
    plane.frustumCulled = false;
    plane.receiveShadow = true;
    plane.layers.set(viewLayer);
    const reflected = new Mesh(terrain.reflection, material);
    reflected.frustumCulled = false;
    reflected.receiveShadow = true;
    reflected.layers.set(reflectionLayer);
    plane.add(reflected);
    const snap = (p: Point, span: number) => {
        const step = span / detail;
        return { x: Math.round(p.x / step) * step, z: Math.round(p.z / step) * step };
    };
    let origin = { x: Infinity, z: Infinity };
    let last = origin;
    let painted = origin;
    return {
        plane, decks: spans(deck, textures), turf: turf(textures, elevation, near, fields, far.span),
        follow(p: Pose) {
            chassis.set(p.x, p.z, Math.cos(p.heading), Math.sin(p.heading));
            if (distance(origin, p) >= 24) {
                origin = { x: Math.round(p.x / 16) * 16, z: Math.round(p.z / 16) * 16 };
                terrain.move(origin);
                plane.position.set(origin.x, 0, origin.z);
            }
            // Snap both patches to texels, but refresh them at different
            // intervals so the texture uploads rarely share a frame.
            if (distance(last, p) >= 24) {
                last = snap(p, near.span);
                near.draw(last);
            }
            if (distance(painted, p) >= 18) {
                painted = snap(p, paint.span);
                paint.draw(painted);
            }
        },
    };
}
