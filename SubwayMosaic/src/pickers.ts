import { colorsFor, type Design, type Motif } from './design.ts';
import { placeMotif } from './motifs.ts';
import { byId, draw, raster } from './painting.ts';
import { stations } from './stations.ts';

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
    if (id === 'art') paintArtwork(design);
}

export function setupPickers(getDesign: () => Design, load: (design: Design) => void) {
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
    const dialog = byId<HTMLDialogElement>('library');
    const cards = dialog.querySelectorAll<HTMLButtonElement>('button[data-station]');
    for (const card of cards) {
        card.onclick = () => {
            const selected = stations[Number(card.dataset.station)].design;
            dialog.close();
            load(selected);
        };
    }
    // Submit thumbnails one at a time so closing the picker never puts a
    // whole library's worth of work in front of the chosen design.
    let loading = false;
    async function thumbnails() {
        if (loading) return;
        loading = true;
        try {
            for (const card of cards) {
                if (!dialog.open) break;
                const canvas = card.querySelector('canvas')!;
                if (canvas.hasAttribute('data-loaded')) continue;
                const { design } = stations[Number(card.dataset.station)];
                const image = await raster(design, 620, true, 'wide');
                if (image) {
                    draw(canvas, image);
                    canvas.dataset.loaded = '';
                }
            }
        } finally {
            loading = false;
        }
    }
    byId('library-button').onclick = () => {
        dialog.showModal();
        void thumbnails();
    };
}
