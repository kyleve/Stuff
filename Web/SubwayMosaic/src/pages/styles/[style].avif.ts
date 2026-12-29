import sharp from 'sharp';
import { initial, styles, type Style } from '../../mosaic/design.ts';
import { frameRaster } from '../../mosaic/camera.ts';
import { renderProof } from '../../mosaic/render.ts';

export function getStaticPaths() {
    return Object.keys(styles).map(style => ({ params: { style } }));
}

// These three buttons always show the same two letters. Paint them
// with the proof renderer at build time, leaving the editor workers
// available for the user's first edits.
export async function GET({ params }: { params: { style: Style } }) {
    const design = { ...initial, style: params.style, text: 'NY' };
    const { mosaic, grid } = frameRaster({ design, width: 390, wall: false }, 'proof');
    const { pixels, width, height } = renderProof(mosaic, grid, false);
    const bytes = await sharp(pixels, { raw: { width, height, channels: 4 } }).avif().toBuffer();
    return new Response(bytes, { headers: { 'Content-Type': 'image/avif' } });
}
