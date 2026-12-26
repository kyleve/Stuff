import { DoubleSide, Float32BufferAttribute, MathUtils, Mesh, MeshPhysicalMaterial, MeshStandardMaterial, RepeatWrapping, type BufferGeometry, type Group } from 'three';
import { randomAt } from '../world/random.ts';
import { label } from '../car/parts.ts';
import { rail } from './dimensions.ts';

// Draw the mylar artwork in its own coordinate system. Keeping the red disc in
// the sign texture means that the running lights can never change its colour.
function bullet(ctx: CanvasRenderingContext2D, x: number, y: number, radius: number) {
    ctx.save();
    ctx.translate(x, y);
    ctx.scale(radius, radius);
    ctx.fillStyle = '#ec2136';
    ctx.beginPath();
    ctx.arc(0, 0, 1, 0, 2 * Math.PI);
    ctx.fill();
    ctx.fillStyle = '#fffef5';
    ctx.beginPath();
    ctx.moveTo(-0.33, -0.354);
    ctx.quadraticCurveTo(-0.076, -0.355, -0.053, -0.57);
    ctx.lineTo(0.156, -0.57);
    ctx.lineTo(0.156, 0.573);
    ctx.lineTo(-0.104, 0.573);
    ctx.lineTo(-0.104, -0.17);
    ctx.lineTo(-0.33, -0.17);
    ctx.fill();
    ctx.restore();
}

function rollsign(end: boolean) {
    const material = label(end ? 512 : 1024, end ? 768 : 256, ctx => {
        ctx.fillStyle = '#0d1015';
        ctx.fillRect(0, 0, ctx.canvas.width, ctx.canvas.height);
        if (end) {
            bullet(ctx, 256, 358, 195);
        } else {
            // Both destinations and their boroughs share the small upper
            // pane, with a separate compartment for the route at its right.
            ctx.fillStyle = '#fffbe9';
            ctx.font = '55px Helvetica, Arial, sans-serif';
            ctx.fillText('Van Cortlandt Park–242 St', 32, 60, 697);
            ctx.fillText('Bronx', 32, 111);
            ctx.fillText('South Ferry', 32, 183);
            ctx.fillText('Manhattan', 32, 234);
            ctx.fillStyle = '#444545';
            ctx.fillRect(765, 0, 4, 256);
            bullet(ctx, 889, 128, 99);
        }
        const sheen = ctx.createLinearGradient(0, 0, 0, ctx.canvas.height);
        sheen.addColorStop(0, '#0007');
        sheen.addColorStop(0.2, '#fee9bc10');
        sheen.addColorStop(0.6, '#ffffff00');
        sheen.addColorStop(1, '#0006');
        ctx.fillStyle = sheen;
        ctx.fillRect(0, 0, ctx.canvas.width, ctx.canvas.height);
    });
    material.emissiveMap = material.map;
    material.emissive.setRGB(0.95, 0.95, 0.95);
    return material;
}

// Project the grain in car coordinates after welding. Box UVs would
// stretch one brush stroke over the whole roof or turn it up each door.
export function brushedSteel(body: Group, m: Finishes) {
    const { map } = label(512, 512, ctx => {
        const random = randomAt({ x: 68, z: 2924 });
        ctx.fillStyle = '#fafafa';
        ctx.fillRect(0, 0, 512, 512);
        for (let i = 0; i < 2200; i++) {
            ctx.fillStyle = 'rgba(51,42,33,' + random() * 0.062 + ')';
            const x = random() * 512, y = random() * 512, width = 24 + random() * 195;
            ctx.fillRect(x, y, width, 1);
            ctx.fillRect(x - 512, y, width, 1);
        }
        for (let i = 0; i < 84; i++) {
            ctx.fillStyle = 'rgba(78,65,48,' + random() * 0.065 + ')';
            const x = random() * 512, y = random() * 512, height = 16 + random() * 220;
            ctx.fillRect(x, y, 1 + random() * 5, height);
            ctx.fillRect(x, y - 512, 2, height);
        }
    });
    map!.wrapS = map!.wrapT = RepeatWrapping;
    m.steel.map = m.alloy.map = map;
    m.steel.vertexColors = true;
    for (const child of body.children) {
        if (!(child instanceof Mesh) || (child.material !== m.steel && child.material !== m.alloy)) continue;
        const g = (child.geometry as BufferGeometry);
        const p = g.getAttribute('position'), uv = g.getAttribute('uv');
        const normal = g.getAttribute('normal');
        const tint = child.material === m.steel ? new Float32BufferAttribute(new Float32Array(p.count * 3).fill(1), 3) : undefined;
        for (let i = 0; i < p.count; i++) {
            const x = p.getX(i), y = p.getY(i), z = p.getZ(i);
            const end = Math.abs(normal.getZ(i)) > 0.55;
            const top = y > rail.eave && Math.abs(normal.getY(i)) > 0.65;
            uv.setXY(i, (end && !top ? x : z) / 3.2, (top ? x : y) / 1.66);
            // The recess sees very little sky near the jambs or lintel.
            // Bake this soft falloff into the steel for both renderers.
            if (tint && Math.abs(x) <= rail.jamb + 0.001 && Math.abs(Math.abs(z) - (rail.endWall - rail.recess)) < 0.03) {
                const edge = Math.min(rail.jamb - Math.abs(x), rail.lintel - y, y - rail.floor);
                const light = 0.36 + 0.64 * MathUtils.clamp(edge / 0.215, 0, 1);
                tint.setXYZ(i, light * 0.84, light * 0.975, light);
            }
        }
        if (tint) g.setAttribute('color', tint);
    }
}

export function finishes() {
    const solid = (color: number, roughness: number, metalness = 0) =>
        new MeshStandardMaterial({ color, roughness, metalness, side: DoubleSide });
    // A fluorescent wash on the fibreglass and wall linings keeps the
    // passenger space lit without adding a row of dynamic point lights.
    const cabin = (color: number) => {
        const material = solid(color, 0.42);
        material.emissive.copy(material.color).multiplyScalar(0.66);
        return material;
    };
    const glass = new MeshPhysicalMaterial({
        color: 0x4d6871, metalness: 0.25, roughness: 0.12, transparent: true, depthWrite: false,
        opacity: 0.28, side: DoubleSide, clearcoat: 0.81, clearcoatRoughness: 0.08,
    });
    glass.forceSinglePass = true;
    const light = (color: number, emissive: number) =>
        new MeshStandardMaterial({ color, emissive, metalness: 0.34, roughness: 0.24 });
    return {
        steel: solid(0xc7cbce, 0.36, 0.72), alloy: solid(0xb4b5b5, 0.37, 0.81),
        roof: solid(0xdce1e4, 0.46, 0.53), spring: solid(0x97705a, 0.45, 0.71),
        chrome: solid(0xf1f0ed, 0.171, 0.94), sill: solid(0x73757a, 0.39, 0.84),
        black: solid(0x141518, 0.57), iron: solid(0x343335, 0.59, 0.43),
        rubber: solid(0x242327, 0.64), oxide: solid(0x645143, 0.68, 0.38),
        liner: cabin(0xc4bbaa), tangerine: cabin(0xe66523), yellow: cabin(0xf9ac40),
        glass, marker: solid(0xbd150e, 0.22, 0.21), beam: light(0xc7c6b8, 0xffe9c7), red: light(0x9e0404, 0x8e1108),
        tube: light(0xfffce8, 0xfff6dc), rollsign: rollsign(true), destination: rollsign(false),
        number: label(384, 160, ctx => {
            ctx.fillStyle = '#111319';
            ctx.fillRect(0, 0, 384, 160);
            ctx.fillStyle = '#fffff8';
            ctx.font = '146px Helvetica, Arial, sans-serif';
            ctx.textAlign = 'center';
            ctx.fillText('2924', 192, 134, 357);
        }),
        roundel: label(384, 384, ctx => {
            ctx.beginPath();
            ctx.arc(192, 192, 190, 0, Math.PI * 2);
            ctx.fillStyle = '#eeeae0';
            ctx.fill();
            ctx.beginPath();
            ctx.arc(192, 116, 83, 0, Math.PI * 2);
            ctx.fillStyle = '#163e84';
            ctx.fill();
            ctx.textAlign = 'center';
            ctx.fillStyle = '#fff';
            ctx.font = 'bold 81px Helvetica, Arial, sans-serif';
            ctx.fillText('MTA', 192, 145, 149);
            ctx.fillStyle = '#162e5f';
            ctx.font = 'bold 50px Helvetica, Arial, sans-serif';
            ctx.fillText('New York City', 192, 253, 312);
            ctx.fillText('Subway', 192, 308);
        }),
        flag: label(384, 200, ctx => {
            for (let i = 0; i < 13; i++) {
                ctx.fillStyle = i % 2 ? '#fcfbf3' : '#b31c30';
                ctx.fillRect(0, i * 200 / 13, 384, 16);
            }
            ctx.fillStyle = '#263c69';
            ctx.fillRect(0, 0, 154, 108);
            ctx.fillStyle = '#fff';
            for (let y = 0; y < 9; y++) {
                for (let x = 0; x < 6 - y % 2; x++) ctx.fillRect(10 + 25 * x + (y % 2) * 12, 6 + y * 11, 6, 6);
            }
        }),
    };
}
export type Finishes = ReturnType<typeof finishes>;
