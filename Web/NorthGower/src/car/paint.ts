import { CanvasTexture, Mesh, SRGBColorSpace, type BufferGeometry, type Group, type MeshPhysicalMaterial } from 'three';
import { front, rear } from './dimensions.ts';

// Follow the wheel openings up over each fender, easing into a nearly
// level line between them. The rear band is broader on the flared arch.
export function paintLine(z: number) {
    const axle = z < 0 ? front : rear;
    const { base, radius, rise, band } = axle.arch;
    const t = Math.abs(z - axle.z) / (radius + band);
    const sill = 0.421 + z * 0.013;
    if (t >= 1.03) return sill;
    const join = 0.785;
    const arc = (u: number) => Math.sqrt(1 - u * u);
    if (t <= join) return base + (rise + band) * arc(t);
    // A short tangent blend rounds the four corners where the arch
    // would otherwise meet the straight stripe at a sharp angle.
    const u = (t - join) / (1.03 - join);
    const y = base + (rise + band) * arc(join);
    const slope = -(rise + band) * (1.03 - join) * join / arc(join);
    return sill + (1 - u) ** 2 * ((1 + 2 * u) * (y - sill) + slope * u);
}

// A signed distance along the body sets the paint boundary. The white
// rocker, fine dark keyline and metallic blue share the same clear coat,
// including on the return around the nose and the lower rear valance.
export function twoTone(body: Group, blue: MeshPhysicalMaterial) {
    const canvas = document.createElement('canvas');
    canvas.width = 1024;
    canvas.height = 8;
    const ctx = canvas.getContext('2d')!;
    ctx.fillStyle = '#fff9e9';
    ctx.fillRect(0, 0, 512, 8);
    ctx.fillStyle = '#19344a';
    ctx.fillRect(492, 0, 7, 8);
    ctx.fillStyle = '#' + blue.color.getHexString();
    ctx.fillRect(512, 0, 512, 8);
    const paint = blue.clone();
    paint.color.set(0xffffff);
    paint.map = new CanvasTexture(canvas);
    paint.map.colorSpace = SRGBColorSpace;
    paint.map.anisotropy = 8;
    // The rocker is a solid ivory enamel, with the flake confined to the blue.
    const flake = document.createElement('canvas');
    flake.width = 64;
    flake.height = 2;
    const mask = flake.getContext('2d')!;
    mask.fillStyle = '#111';
    mask.fillRect(0, 0, 32, 2);
    mask.fillStyle = '#fff';
    mask.fillRect(32, 0, 32, 2);
    paint.metalnessMap = new CanvasTexture(flake);
    for (const mesh of body.children) {
        if (!(mesh instanceof Mesh) || mesh.material !== blue) continue;
        const geometry = (mesh as Mesh<BufferGeometry>).geometry;
        const uv = geometry.getAttribute('uv'), pos = geometry.getAttribute('position');
        for (let i = 0; i < pos.count; i++) {
            const z = pos.getZ(i);
            const height = pos.getY(i) - paintLine(z);
            uv.setXY(i, 0.5 + height / 0.512, 0.5);
        }
        mesh.material = paint;
    }
    return paint;
}
