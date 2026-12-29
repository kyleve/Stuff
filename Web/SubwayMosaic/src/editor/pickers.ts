import { colorsFor, initial, type Design, type Motif } from '../mosaic/design.ts';
import { placeMotif } from '../mosaic/motifs.ts';
import { stations } from '../mosaic/stations.ts';
import { backgroundFor, backgrounds, hasFullPlatform, plaqueLimit, plaqueText } from '../mosaic/walls/catalog.ts';
import { matchesStation, namesFirst, stationTerms, stationWords } from '../archive/search.ts';
import { previews } from './previews.ts';
import { byId } from '../rendering/painting.ts';

function selectWall(key: keyof typeof backgrounds) {
    for (const radio of document.querySelectorAll<HTMLInputElement>('[name="background"]')) {
        radio.checked = radio.value === key;
    }
}

export function updateWall(design: Design) {
    const key = backgroundFor(design);
    const { title, photo } = backgrounds[key];
    byId('platform-picker').hidden = !hasFullPlatform(key);
    byId<HTMLInputElement>('full-platform').checked = !!design.fullPlatform;
    const badge = plaqueText(key);
    byId('plaque-tools').hidden = !badge;
    const field = byId<HTMLInputElement>('plaque');
    field.maxLength = plaqueLimit(key);
    byId('plaque-limit').textContent = String(field.maxLength);
    field.placeholder = badge ?? '';
    if (field.value !== (design.badge ?? '')) field.value = design.badge ?? '';
    selectWall(key);
    const link = byId<HTMLAnchorElement>('wall-photo');
    link.hidden = !photo;
    link.href = photo;
    link.textContent = title + ' photo ↗';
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
    byId('fields').scrollTop = 0;
    for (const tab of document.querySelectorAll<HTMLButtonElement>('[role="tab"]')) {
        const panel = byId(tab.getAttribute('aria-controls')!);
        const selected = panel.id === id;
        tab.setAttribute('aria-selected', String(selected));
        tab.tabIndex = selected ? 0 : -1;
        panel.hidden = !selected;
    }
    const search = byId<HTMLInputElement>('wall-search');
    if (id !== 'walls' && search.value) {
        search.value = '';
        search.dispatchEvent(new Event('input'));
    }
    if (id === 'art') paintArtwork(design);
}

export function setupPickers(getDesign: () => Design) {
    const thumbs = previews(null);
    const search = byId<HTMLInputElement>('wall-search');
    const walls = Array.from(document.querySelectorAll<HTMLCanvasElement>('[data-wall]'), canvas => {
        const id = canvas.dataset.wall as keyof typeof backgrounds;
        const examples = stations.filter(s => s.design.background === id);
        const thumbnail = examples.find(s => s.design.tablet !== 'panel');
        thumbs.watch(canvas, thumbnail?.design ?? initial);
        const wall = backgrounds[id];
        const terms = stationTerms([wall.title, 'alias' in wall ? wall.alias : '', canvas.dataset.stations, plaqueText(id)].join(' '));
        return { name: wall.title, label: canvas.closest('label')!, terms };
    });
    const choices = byId('walls').querySelector('.choices')!;
    const filter = () => {
        const words = stationWords(search.value);
        const results = namesFirst(walls.filter(wall => matchesStation(wall.terms, words)), words);
        // Browsers can skip the entire radio group when a previously
        // focused wall is hidden. Keep only the matching labels in the
        // group, in reading order, and reuse their canvases.
        choices.replaceChildren(...results.map(wall => wall.label));
        const matches = results.length;
        selectWall(backgroundFor(getDesign()));
        byId('wall-count').textContent = matches === 0 ? 'No matching walls' : matches === 1 ? '1 wall' : matches + ' walls';
    };
    search.oninput = filter;
    filter();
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
