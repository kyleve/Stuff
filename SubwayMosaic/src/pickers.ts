import { colorsFor, type Design, type Motif } from './design.ts';
import { placeMotif } from './motifs.ts';
import { byId, draw, raster } from './painting.ts';
import { signExamples } from './sign-library.ts';
import { families, type Artwork, type Family } from './signs.ts';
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

export function setupPickers(getDesign: () => Design, load: (design: Artwork) => void, currentFamily: () => Family) {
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
    const filter = byId<HTMLSelectElement>('library-family');
    const grid = byId('library-grid');
    type Card = { element: Element; canvas: HTMLCanvasElement; design: Artwork };
    const groups = new Map<Family, Card[]>();
    for (const family of Object.keys(families) as Family[]) {
        const examples = family === 'mosaic' ? stations : signExamples[family];
        const template = byId<HTMLTemplateElement>('library-' + family);
        groups.set(family, Array.from(template.content.children, (element, index) => {
            const { design } = examples[index];
            element.querySelector('button')!.onclick = () => {
                dialog.close();
                load(design);
            };
            return { element, canvas: element.querySelector('canvas')!, design };
        }));
    }
    // Switching families replaces the queue. Only the thumbnail already in
    // the worker can delay the new set, and it paints into its original card.
    let pending: Card[] = [];
    let loading = false;
    async function thumbnails() {
        if (loading) return;
        loading = true;
        try {
            while (dialog.open && pending.length) {
                const { canvas, design } = pending.shift()!;
                if (canvas.hasAttribute('data-loaded')) continue;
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
    function browse(family: Family) {
        filter.value = family;
        pending = groups.get(family)!.slice();
        grid.replaceChildren(...pending.map(card => card.element));
        dialog.scrollTop = 0;
        void thumbnails();
    }
    filter.onchange = () => browse(filter.value as Family);
    byId('library-button').onclick = () => {
        dialog.showModal();
        browse(currentFamily());
    };
}
