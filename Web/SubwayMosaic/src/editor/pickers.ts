import { colorsFor, initial, type Design, type Motif } from '../mosaic/design.ts';
import { placeMotif } from '../mosaic/motifs.ts';
import { stations } from '../mosaic/stations.ts';
import { backgroundFor, backgrounds, hasFullPlatform, plaqueLimit, plaqueText, type Background } from '../mosaic/walls/catalog.ts';
import { matchesStation, namesFirst, stationTerms, stationWords } from '../archive/search.ts';
import { bullets } from '../archive/bullets.ts';
import type { WallIndex } from '../archive/walls.ts';
import { previews } from './previews.ts';
import { byId } from '../rendering/painting.ts';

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

function setupWalls(container: HTMLElement, index: WallIndex, change: (wall: Background) => void) {
    const choices = new Map<Background, HTMLInputElement>();
    const thumbs = previews(null);
    const search = byId<HTMLInputElement>('wall-search');
    const template = byId<HTMLTemplateElement>('wall-choice');
    const examples = new Map<Background, Design>();
    for (const { design } of stations) {
        const key = design.background;
        if (key && design.tablet !== 'panel' && !examples.has(key)) examples.set(key, design);
    }
    const walls = (Object.keys(backgrounds) as Background[]).map(id => {
        const wall = backgrounds[id];
        const label = template.content.firstElementChild!.cloneNode(true) as HTMLLabelElement;
        const radio = label.querySelector('input')!;
        radio.value = id;
        radio.onchange = () => change(id);
        choices.set(id, radio);
        label.lastElementChild!.textContent = wall.title;
        const canvas = label.querySelector('canvas')!;
        canvas.dataset.wall = id;
        thumbs.watch(canvas, examples.get(id) ?? initial);
        const entry = index[id];
        const names = entry?.platforms.map(p => p.name).join(' ');
        const terms = stationTerms([wall.title, 'alias' in wall ? wall.alias : '', entry?.aliases, names, plaqueText(id)].join(' '));
        return { name: wall.title, label, terms };
    });
    const filter = () => {
        const words = stationWords(search.value);
        const results = namesFirst(walls.filter(wall => matchesStation(wall.terms, words)), words);
        // Browsers can skip the entire radio group when a previously
        // focused wall is hidden. Keep only the matching labels in the
        // group, in reading order, and reuse their canvases.
        container.replaceChildren(...results.map(wall => wall.label));
        container.scrollTop = 0;
        const matches = results.length;
        byId('wall-count').textContent = matches === 0 ? 'No matching walls' : matches === 1 ? '1 wall' : matches + ' walls';
    };
    search.oninput = filter;
    filter();

    let selectedWall: HTMLInputElement | undefined;
    return { selectWall, revealWall };

    function revealWall() {
        // Scope the scroll to the gallery. Scrolling the page as well
        // would move the preview or the user's active tool out of reach.
        const label = selectedWall?.parentElement;
        if (!label || !label.isConnected) return;
        const first = container.firstElementChild as HTMLElement;
        container.scrollTop = label.offsetTop - first.offsetTop;
    }

    function selectWall(key: Background) {
        // A search can detach the previous choice from its radio group.
        // Clear it even then so it cannot reclaim the selection on return.
        const radio = choices.get(key)!;
        if (selectedWall && selectedWall !== radio) selectedWall.checked = false;
        radio.checked = true;
        selectedWall = radio;
    }
}

export function setupPickers(getDesign: () => Design, change: (wall: Background) => void) {
    const container = byId('walls').querySelector<HTMLElement>('.choices')!;
    const index = JSON.parse(container.dataset.stations!) as WallIndex;
    const map = byId('wall-map');
    const station = byId('wall-station');
    let walls: ReturnType<typeof setupWalls> | undefined;
    const tabs = Array.from(document.querySelectorAll<HTMLButtonElement>('[role="tab"]'));
    tabs.forEach((tab, i) => {
        tab.onclick = () => selectPanel(tab.getAttribute('aria-controls')!);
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
    return { selectPanel, updateWall, sharedWallStop };

    // Only shared walls need a station hint in the draft or its link.
    // Ignore stale or unrelated platform codes in a pasted address.
    function sharedWallStop(design: Design, code?: string) {
        const platforms = index[backgroundFor(design)]?.platforms ?? [];
        if (platforms.length > 1 && platforms.some(p => p.gtfs === code)) return code;
    }

    function selectPanel(id: string) {
        byId('fields').scrollTop = 0;
        for (const tab of tabs) {
            const panel = byId(tab.getAttribute('aria-controls')!);
            const selected = panel.id === id;
            tab.setAttribute('aria-selected', String(selected));
            tab.tabIndex = selected ? 0 : -1;
            panel.hidden = !selected;
        }
        const search = byId<HTMLInputElement>('wall-search');
        if (id === 'walls') {
            walls ??= setupWalls(container, index, change);
            walls.selectWall(backgroundFor(getDesign()));
            walls.revealWall();
        }
        if (id !== 'walls' && search.value) {
            search.value = '';
            search.dispatchEvent(new Event('input'));
        }
        if (id === 'art') paintArtwork(getDesign());
        // The tabs can stay pinned while the previous panel scrolls past
        // them. Bring the new panel's first field back under the tabs.
        const top = byId('fields').getBoundingClientRect().top;
        const edge = byId('mosaic-tabs').getBoundingClientRect().bottom;
        if (top < edge) window.scrollBy(0, top - edge - 1);
    }

    function updateWall(source?: string) {
        const design = getDesign();
        const key = backgroundFor(design);
        const { title, photo } = backgrounds[key];
        // A wall may serve several stops. Its edited lettering can name
        // an unrelated place or point to a different station entirely.
        const platforms = index[key]?.platforms ?? [];
        const stop = platforms.length === 1 ? platforms[0] : platforms.find(p => p.gtfs === source);
        const name = stop?.name ?? title;
        if (map.dataset.stop !== stop?.gtfs || station.textContent !== name) {
            station.textContent = name;
            map.querySelector('.route-bullets')?.remove();
            if (stop?.routes.length) map.prepend(bullets(stop.routes));
            if (stop) map.dataset.stop = stop.gtfs;
            else delete map.dataset.stop;
            map.title = stop ? 'Show ' + name + ' on the NYC map' : 'Open NYC map';
            map.setAttribute('aria-label', map.title);
        }
        const platform = hasFullPlatform(key);
        byId('platform-picker').hidden = !platform;
        byId<HTMLInputElement>('full-platform').checked = !!design.fullPlatform;
        const badge = plaqueText(key);
        byId('plaque-tools').hidden = !badge;
        byId('plaque-platform').hidden = !platform || !!design.fullPlatform;
        const field = byId<HTMLInputElement>('plaque');
        field.maxLength = plaqueLimit(key);
        byId('plaque-limit').textContent = String(field.maxLength);
        field.placeholder = badge ?? '';
        if (field.value !== (design.badge ?? '')) field.value = design.badge ?? '';
        walls?.selectWall(key);
        const link = byId<HTMLAnchorElement>('wall-photo');
        link.hidden = !photo;
        link.href = photo;
        link.title = title + ' photo';
    }
}
