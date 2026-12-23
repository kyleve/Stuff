import { RepeatWrapping } from 'three';
import { canvas, canvasMap, type Textures } from './textures.ts';

function siding() {
    const ctx = canvas(256, 256);
    const board = ctx.createLinearGradient(0, 0, 0, 32);
    board.addColorStop(0, '#706f70');
    board.addColorStop(0.065, '#b9b9b9');
    board.addColorStop(0.25, '#e8e8e8');
    board.addColorStop(0.89, '#fafafa');
    board.addColorStop(1, '#ffffff');
    for (let i = 0; i < 8; i++) {
        ctx.fillStyle = board;
        ctx.fillRect(0, 0, 256, 32);
        ctx.translate(0, 32);
    }
    const map = canvasMap(ctx);
    map.wrapS = map.wrapT = RepeatWrapping;
    return map;
}

function garage() {
    const ctx = canvas(768, 384);
    ctx.fillStyle = '#c6c0b4';
    ctx.fillRect(0, 0, 768, 384);
    for (let j = 0; j < 5; j++) {
        for (let i = 0; i < 8; i++) {
            const x = i * 96, y = j * 77;
            ctx.fillStyle = '#f9f8f4';
            ctx.fillRect(x, y + 2, 96, 74);
            ctx.fillStyle = '#b6b3aa';
            ctx.fillRect(x + 8, y + 9, 80, 60);
            ctx.fillStyle = '#eeeae3';
            ctx.fillRect(x + 11, y + 14, 74, 55);
            ctx.fillStyle = j === 0 ? '#34424a' : '#fcfbf5';
            ctx.fillRect(x + 14, y + 16, 68, 46);
            if (j === 0) {
                ctx.fillStyle = '#222529';
                ctx.fillRect(x + 14, y + 16, 68, 12);
            }
        }
    }
    ctx.fillStyle = '#56534c';
    ctx.fillRect(365, 300, 38, 7);
    return canvasMap(ctx);
}

function windowGlass(textures: Textures) {
    const ctx = canvas(384, 384);
    const gradient = ctx.createLinearGradient(0, 0, 0, 384);
    gradient.addColorStop(0, '#111617');
    gradient.addColorStop(0.22, '#2b3844');
    gradient.addColorStop(0.84, '#71818b');
    gradient.addColorStop(1, '#3b3b39');
    ctx.fillStyle = gradient;
    ctx.fillRect(0, 0, 384, 384);
    ctx.globalAlpha = 0.36;
    ctx.drawImage(textures.maple.image, -70, 135, 356, 336);
    ctx.drawImage(textures.spruce.image, 90, 80, 389, 361);
    for (const x of [0, 304]) {
        for (let i = 0; i < 8; i++) {
            ctx.fillStyle = i % 2 ? '#cec6bb' : '#898984';
            ctx.fillRect(x + i * 10, 0, 10, 384);
        }
    }
    ctx.globalAlpha = 1;
    ctx.fillStyle = '#e7e3d6';
    ctx.fillRect(0, 174, 384, 8);
    ctx.fillRect(188, 0, 8, 384);
    return canvasMap(ctx);
}

export function facades(textures: Textures) {
    return { siding: siding(), garage: garage(), window: windowGlass(textures) };
}
