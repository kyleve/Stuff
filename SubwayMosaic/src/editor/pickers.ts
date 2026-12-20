import { colorsFor, initial, type Design, type Motif } from '../mosaic/design.ts';
import { placeMotif } from '../mosaic/motifs.ts';
import { stations } from '../mosaic/stations.ts';
import { backgroundFor, backgrounds } from '../mosaic/walls/catalog.ts';
import { byId, drawSample } from '../rendering/painting.ts';

export function updateWall(design: Design) {
    const key = backgroundFor(design);
    const { title, photo } = backgrounds[key];
    document.querySelector<HTMLInputElement>('[name="background"][value="' + key + '"]')!.checked = true;
    const link = byId<HTMLAnchorElement>('wall-photo');
    link.hidden = !photo;
    link.href = photo;
    link.textContent = title + ' photo ↗';
}

// Render a single thumbnail at a time so a new edit never has to wait
// for an entire gallery of station walls on the paint worker.
let paintingWalls = false;
async function paintWalls() {
    if (paintingWalls) return;
    paintingWalls = true;
    try {
        for (const canvas of document.querySelectorAll<HTMLCanvasElement>('[data-wall]')) {
            if (byId('walls').hidden) break;
            if (canvas.dataset.loaded) continue;
            const design = stations.find(s => s.design.background === canvas.dataset.wall && s.design.tablet !== 'panel')?.design ?? initial;
            const { width, height } = canvas;
            await drawSample(canvas, { design, width, wall: true, frame: { exact: { width, height } } });
            canvas.dataset.loaded = 'true';
        }
    } finally {
        paintingWalls = false;
    }
}

function paintArtwork(design: Design) {
    const colors = colorsFor(design);
    for (const canvas of document.querySelectorAll<HTMLCanvasElement>('[data-art]')) {
        const context = canvas.getContext('2d')!;
        context.clearRect(0, 0, canvas.width, canvas.height);
        placeMotif(canvas.dataset.art as Motif, 128, 128, 244, (polygon, material) => {
            context.beginPath();
            for (const [x, y] of polygon) context.lineTo(x, y);
            context.closePath();
            context.fillStyle = colors[material];
            context.fill();
            context.strokeStyle = '#17150040';
            context.stroke();
        }, [design.text, design.line2].join(' '));
    }
}

export function selectPanel(id: string, design: Design) {
    for (const tab of document.querySelectorAll<HTMLButtonElement>('[role="tab"]')) {
        const panel = byId(tab.getAttribute('aria-controls')!);
        const selected = panel.id === id;
        tab.setAttribute('aria-selected', String(selected));
        tab.tabIndex = selected ? 0 : -1;
        panel.hidden = !selected;
    }
    if (id === 'walls') void paintWalls();
    if (id === 'art') paintArtwork(design);
}

export function setupPickers(getDesign: () => Design) {
    const tabs = Array.from(document.querySelectorAll<HTMLButtonElement>('[role="tab"]'));
    tabs.forEach((tab, i) => {
        tab.onclick = () => selectPanel(tab.getAttribute('aria-controls')!, getDesign());
        tab.onkeydown = event => {
            const index = new Map([
                ['ArrowLeft', (i + tabs.length - 1) % tabs.length], ['ArrowRight', (i + 1) % tabs.length],
                ['Home', 0], ['End', tabs.length - 1],
            ]).get(event.key);
            if (index === undefined) return;
            event.preventDefault();
            tabs[index].focus();
            tabs[index].click();
        };
    });
}
