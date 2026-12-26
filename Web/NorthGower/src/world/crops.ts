import { Color, Group, Vector2, Vector3 } from 'three';
import type { Elevation } from './elevation.ts';
import { fieldRows, fields } from './fields.ts';
import { randomAt } from './random.ts';
import { distance, mix, type Point } from './roads.ts';
import type { Seasons } from './seasons.ts';
import { tiles } from './tiles.ts';
import type { Textures } from './textures.ts';

// Split a long row into short runs before indexing it. A field can
// stretch well beyond the visible tiles on the far side of the road.
export function plantings() {
    const runs = [];
    for (const field of fields) {
        const corn = field.crop === 'corn';
        for (const { a, b } of fieldRows(field)) {
            const distanceToEnd = distance(a, b);
            const length = distanceToEnd - 0.79 * randomAt(a)();
            const count = Math.ceil(length / 84);
            for (let i = 0; i < count; i++) {
                const p = mix(a, b, 0.5 + ((i + 0.5) / count - 0.5) * length / distanceToEnd);
                runs.push({ ...p, dx: field.dx, dz: field.dz, length: length / count, corn });
            }
        }
    }
    return runs;
}

export function crops(
    textures: Pick<Textures, 'maize' | 'soy'>, elevation: Elevation, season: Pick<Seasons['uniforms'], 'autumn' | 'spring'>,
) {
    const car = new Vector2();
    const sites = plantings();
    const cropRows = (short: boolean) => tiles(sites, short ? 124 : 214, (p, batch) => {
        const random = randomAt(p);
        const { dx, dz, corn, length } = p;
        const plants = batch.surface(corn ? textures.maize : textures.soy, true);
        const count = Math.max(1, Math.round(length / (corn ? 4.1 : 3.2)));
        const tint = new Color(corn ? 0xb1dfb2 : 0x90bc93).multiplyScalar(0.72 + random() * 0.56);
        const height = short ? (corn ? 0.33 : 0.18) : (corn ? 2.39 : 0.93);
        const base = (d: number) => {
            const shift = d > 0 && d < length ? (random() - 0.5) * 0.18 : 0;
            const x = p.x + dx * (d - length / 2) + shift * dz;
            const z = p.z + dz * (d - length / 2) - shift * dx;
            return new Vector3(x, elevation({ x, z }) - height * 0.094, z);
        };
        const top = (v: Vector3) => {
            const sway = (random() - 0.5) * height * 0.24;
            return new Vector3(v.x + sway * dz, v.y + height * (0.89 + random() * 0.26), v.z - sway * dx);
        };
        let a = base(0), c = top(a);
        for (let i = 1; i <= count; i++) {
            const b = base(i * length / count), d = top(b);
            plants.quad(a, b, d, c, tint, 1, short ? 0.23 : 1, 0.52);
            a = b;
            c = d;
        }
    }, material => {
        if (short) {
            // Spring and autumn share the cut height. Crop the texture at
            // the base to keep the full spacing between individual stalks.
            material.onBeforeCompile = shader => {
                shader.uniforms.autumn = season.autumn;
                shader.fragmentShader = 'uniform bool autumn;\n' + shader.fragmentShader.replace(
                    '#include <color_fragment>', `#include <color_fragment>
                    float stem = dot(diffuseColor.rgb, vec3(0.28, 0.64, 0.08));
                    diffuseColor.rgb = autumn ? (stem + 0.036) * vec3(2.34, 1.51, 0.57)
                        : (stem + 0.041) * vec3(0.68, 1.57, 0.29);`).replace(
                    '#include <normal_fragment_begin>', `#include <normal_fragment_begin>
                    normal = normalize(normal * 0.31 + viewMatrix[1].xyz);`);
            };
            return;
        }
        // Fold tall stems down along the sight line when the GT strays into
        // a field. The roots stay planted and an orbit can still see the car.
        material.onBeforeCompile = shader => {
            shader.uniforms.car = { value: car };
            shader.vertexShader = 'uniform vec2 car;\n' + shader.vertexShader.replace(
                '#include <begin_vertex>', `#include <begin_vertex>
                vec2 ray = cameraPosition.xz - car;
                float t = clamp(dot(position.xz - car, ray) / max(0.01, dot(ray, ray)), 0.0, 1.0);
                float clearance = length(position.xz - car - t * ray);
                transformed.y -= uv.y * 2.24 * (1.0 - smoothstep(2.2, 4.7, clearance));`);
        };
    });
    const tall = cropRows(false), low = cropRows(true);
    const group = new Group().add(tall.group, low.group);
    return {
        group,
        follow(p: Point) {
            car.set(p.x, p.z);
            const short = season.autumn.value || season.spring.value;
            tall.group.visible = !short;
            low.group.visible = short;
            if (short) low.follow(p);
            else tall.follow(p);
        },
    };
}
