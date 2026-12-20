import { colorsFor, type Design, type Motif } from '../mosaic/design.ts';
import { placeMotif } from '../mosaic/motifs.ts';
import { byId, draw, raster } from '../rendering/painting.ts';
import { agencyFor, allFamilies, examplesFor, familyKeys, renderExample, type DesignFamily, type Rendering } from '../signs/agencies.ts';
import type { Artwork } from '../signs/signs.ts';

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

export function setupPickers(
    getDesign: () => Design, load: (design: Artwork) => void,
    currentFamily: () => DesignFamily, rendering: () => Rendering,
) {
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
    const groups = new Map<DesignFamily, { mode: Rendering; cards: Card[] }>();
    function cardsFor(family: DesignFamily) {
        const mode = rendering();
        const previous = groups.get(family);
        if (previous?.mode === mode) return previous.cards;
        const examples = examplesFor(family);
        const template = byId<HTMLTemplateElement>('library-' + family);
        // A thumbnail can still finish after switching modes. Give the new
        // cards their own canvases so a slow 3D render cannot replace a 2D one.
        const content = template.content.cloneNode(true) as DocumentFragment;
        const cards = Array.from(content.children, (element, index) => {
            const design = renderExample(examples[index].design, mode);
            element.querySelector('button')!.onclick = () => {
                dialog.close();
                load(design);
            };
            return { element, canvas: element.querySelector('canvas')!, design };
        });
        groups.set(family, { mode, cards });
        return cards;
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
                const obsolete = () => !dialog.open || !canvas.isConnected;
                const preview = (sample: Artwork) => raster({
                    design: sample, width: sample.view ? 400 : 620, wall: true, preview: 'wide',
                }, obsolete);
                let image = await preview(design);
                if (!image && design.view && !obsolete()) {
                    image = await preview({ ...design, view: undefined });
                }
                if (image && !obsolete()) {
                    draw(canvas, image);
                    canvas.dataset.loaded = '';
                }
            }
        } finally {
            loading = false;
        }
    }
    function browse(family: DesignFamily) {
        filter.value = family;
        pending = cardsFor(family).slice();
        grid.replaceChildren(...pending.map(card => card.element));
        dialog.scrollTop = 0;
        void thumbnails();
    }
    filter.onchange = () => browse(filter.value as DesignFamily);
    byId('library-button').onclick = () => {
        const family = currentFamily();
        filter.replaceChildren(...familyKeys.filter(key => agencyFor(key) === agencyFor(family))
            .map(key => new Option(allFamilies[key], key)));
        dialog.showModal();
        browse(family);
    };
}
