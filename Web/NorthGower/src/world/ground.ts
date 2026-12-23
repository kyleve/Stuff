import {
    CanvasTexture, Mesh, MeshLambertMaterial, PlaneGeometry, Vector2,
} from 'three';
import { lots, trees } from './neighbourhood.ts';
import { bulbRadius, bulbs, distance, roads, type Point } from './roads.ts';
import { canvas, type Textures } from './textures.ts';
import pavement from './pavement.glsl?raw';

// Draw the road network into two masks. R is paving, G is ambient occlusion,
// B is the gravel shoulder. A high resolution patch follows the player so
// kerbs stay sharp without allocating a street-level texture for 10 km².
function landCover(size: number, span: number) {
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
        for (const overhang of [0.79, 0]) {
            ctx.strokeStyle = ctx.fillStyle = overhang ? '#00ffff' : '#ffff00';
            for (const road of roads) {
                path(road.points);
                ctx.lineWidth = road.width + overhang;
                ctx.stroke();
            }
            for (const end of bulbs) {
                ctx.beginPath();
                ctx.arc(end.x, end.z, bulbRadius + overhang / 2, 0, 2 * Math.PI);
                ctx.fill();
            }
        }
        for (const h of lots) {
            if (!visible(h, 96)) continue;
            if (h.drive) {
                const { front, kerb, width } = h.drive;
                path([front, kerb]);
                ctx.lineWidth = width;
                ctx.strokeStyle = '#f1ed00';
                ctx.stroke();
            }
            ctx.save();
            ctx.translate(h.x, h.z);
            ctx.rotate(-h.yaw);
            ctx.globalCompositeOperation = 'multiply';
            ctx.fillStyle = '#ffdaff';
            for (let inset = 0; inset < 12; inset++) {
                const margin = 0.025 * inset ** 2;
                ctx.fillRect(-h.width / 2 - margin, -h.depth / 2 - margin,
                    h.width + margin * 2, h.depth + margin * 2);
            }
            ctx.restore();
        }
        ctx.globalCompositeOperation = 'multiply';
        for (const t of trees) {
            if (!visible(t, 14)) continue;
            const radius = t.height * 0.54;
            const shade = ctx.createRadialGradient(t.x, t.z, 0, t.x, t.z, radius);
            shade.addColorStop(0, '#ff13ff');
            shade.addColorStop(0.18, '#ff6eff');
            shade.addColorStop(0.54, '#ffc2ff');
            shade.addColorStop(1, '#ffffff');
            ctx.fillStyle = shade;
            ctx.fillRect(t.x - radius, t.z - radius, 2 * radius, 2 * radius);
        }
        ctx.globalCompositeOperation = 'source-over';
        texture.needsUpdate = true;
    }
    return { texture, centre, draw, span };
}

export function ground(textures: Textures) {
    const far = landCover(2048, 3800);
    const near = landCover(1536, 150);
    far.draw({ x: 0, z: 0 });
    const material = new MeshLambertMaterial();
    material.onBeforeCompile = shader => {
        for (const [name, value] of Object.entries({
            ...textures, localMap: near.texture, regionMap: far.texture,
            localOrigin: near.centre, localSpan: near.span, regionSpan: far.span,
        })) shader.uniforms[name] = { value };
        shader.vertexShader = 'varying vec2 groundPoint;\n' + shader.vertexShader.replace(
            '#include <begin_vertex>', '#include <begin_vertex>\n groundPoint = (modelMatrix * vec4(position, 1.0)).xz;');
        shader.fragmentShader = pavement + shader.fragmentShader.replace(
            '#include <map_fragment>', 'diffuseColor.rgb = surfaceColor(groundPoint);');
    };
    const plane = new Mesh(new PlaneGeometry(920, 920, 64, 64), material);
    plane.rotation.x = -Math.PI / 2;
    plane.receiveShadow = true;
    let last = { x: Infinity, z: Infinity };
    return {
        plane,
        follow(p: Point) {
            if (distance(last, p) < 34) return;
            // Snap the sample grid to texels so refreshing the patch can't move the edge.
            const snap = (v: number) => Math.round(v * 1536 / near.span) * near.span / 1536;
            last = { x: snap(p.x), z: snap(p.z) };
            plane.position.set(last.x, 0, last.z);
            near.draw(last);
        },
        dispose() {
            near.texture.dispose();
            far.texture.dispose();
        },
    };
}
