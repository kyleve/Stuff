import { selectDesigns } from '../archive/designs.ts';
import { stopByCode } from '../archive/index.ts';
import { bullets, routePicker } from '../archive/routes.ts';
import type { Library } from './library.ts';
import { previews } from './previews.ts';
import { byId } from '../rendering/painting.ts';
import { systems, renderExample, type DesignFamily, type Rendering } from '../signs/agencies.ts';
import type { Artwork } from '../signs/signs.ts';
import { catalog, collections, series, type Collection, type Entry } from './catalog.ts';

const storageKey = 'station-type.favorites';

function favorites() {
    try {
        const ids: unknown = JSON.parse(localStorage.getItem(storageKey) ?? '[]');
        if (Array.isArray(ids)) return new Set(ids.filter((id): id is string => typeof id === 'string'));
    } catch {
        // Private browsing can disable storage. Keep stars for this page.
    }
    return new Set<string>();
}

export function setupGallery({ load, rendering, currentName }: Library) {
    const gallery = byId('gallery');
    const template = byId<HTMLTemplateElement>('library-card');
    const grid = byId('library-grid');
    const results = byId('library-results');
    const images = previews(results);
    const query = byId<HTMLInputElement>('library-query');
    const family = byId<HTMLSelectElement>('library-family');
    const collection = byId<HTMLSelectElement>('library-collection');
    const feature = byId<HTMLSelectElement>('library-feature');
    const routes = byId('library-routes');
    const resetButton = byId<HTMLButtonElement>('library-reset');
    const trains = routePicker(routes, browse);
    const mode = byId<HTMLSelectElement>('library-view');
    const render = (design: Artwork) => renderExample(design, mode.value as Rendering, rendering().look);
    const custom = byId<HTMLInputElement>('library-try');
    const text = byId<HTMLInputElement>('library-text');
    const saved = byId<HTMLButtonElement>('library-saved');
    const empty = byId('library-empty');
    let stars = favorites();
    window.addEventListener('storage', event => {
        if (event.key !== storageKey && event.key !== null) return;
        stars = favorites();
        if (gallery.hidden) return;
        if (onlySaved()) browse();
        else for (const [entry, { star }] of visible) star.setAttribute('aria-pressed', String(stars.has(entry.id)));
    });
    const groups = [...collections, ...series];
    const onlySaved = () => saved.getAttribute('aria-pressed') === 'true';

    function card(entry: Entry, design: Artwork) {
        const node = template.content.firstElementChild!.cloneNode(true) as HTMLElement;
        const button = node.querySelector('button')!;
        button.querySelector('span')!.textContent = entry.name;
        button.setAttribute('aria-label', 'Use ' + entry.name + ' · ' + entry.detail);
        button.onclick = () => load(design, entry);
        const star = node.querySelector<HTMLButtonElement>('.station-star')!;
        star.setAttribute('aria-label', 'Favorite ' + entry.name + ' · ' + entry.detail);
        star.setAttribute('aria-pressed', String(stars.has(entry.id)));
        star.onclick = () => {
            if (!stars.delete(entry.id)) stars.add(entry.id);
            star.setAttribute('aria-pressed', String(stars.has(entry.id)));
            try {
                localStorage.setItem(storageKey, JSON.stringify([...stars]));
            } catch {
                saved.title = 'Favorites are available for this visit only.';
            }
            if (onlySaved()) {
                const index = Array.from(grid.children).indexOf(node);
                browse();
                const next = grid.children[Math.min(index, grid.childElementCount - 1)];
                (next?.querySelector<HTMLButtonElement>('.station-star') ?? saved).focus();
            }
        };
        const badge = node.querySelector('b')!;
        const stop = entry.stop && stopByCode.get(entry.stop);
        if (stop && stop.routes.length) badge.replaceWith(bullets(stop.routes));
        else {
            badge.textContent = stop && stop.closed ? 'Closed' : systems[entry.system];
            badge.dataset.network = entry.system;
        }
        const detail = node.querySelector('.station-detail')!;
        detail.textContent = entry.detail;
        const link = node.querySelector('a')!;
        if (entry.source) {
            link.href = entry.source;
            link.setAttribute('aria-label', 'Photo of ' + entry.name + ' · ' + entry.detail);
        } else {
            link.replaceWith('Imagined design');
        }
        const canvas = node.querySelector('canvas')!;
        images.watch(canvas, design);
        return { node, star, canvas };
    }

    let visible = new Map<Entry, ReturnType<typeof card>>();
    let presentation: string;
    let batch = 0;

    function clearCards() {
        cancelAnimationFrame(batch);
        images.clear();
        visible.clear();
        grid.replaceChildren();
    }

    let position = 0;
    results.onscroll = () => {
        if (!gallery.hidden && results.clientHeight) position = results.scrollTop;
    };

    function display(choices: ReturnType<typeof selectDesigns>['choices'], group: Collection | undefined, restorePosition: number) {
        // Mount enough for the first viewport, then yield between rows of
        // thumbnails. A new search or a closed dialog cancels the rest.
        cancelAnimationFrame(batch);
        const previous = visible;
        visible = new Map();
        const sequence = group?.sequence;
        grid.classList.toggle('collection', Boolean(group && collections.includes(group)));
        let at = 0;
        function append() {
            const first = at === 0;
            const end = restorePosition ? choices.length : Math.min(choices.length, at + (first ? 24 : 48));
            const nodes = [];
            for (; at < end; at++) {
                const { entry, design } = choices[at];
                const existing = previous.get(entry);
                if (existing?.canvas.isConnected) {
                    visible.set(entry, existing);
                    nodes.push(existing.node);
                    continue;
                }
                const item = card(entry, render(design));
                if (group?.history && entry.note) {
                    const caption = document.createElement('p');
                    caption.className = 'station-history';
                    caption.textContent = entry.note;
                    item.node.append(caption);
                } else if (sequence) {
                    const stop = sequence.indexOf(entry.name) + 1;
                    item.node.querySelector('.station-detail')!.textContent = 'Stop ' + stop + ' of ' + sequence.length;
                }
                visible.set(entry, item);
                nodes.push(item.node);
            }
            if (first) {
                for (const [entry, { canvas }] of previous) {
                    if (!visible.has(entry)) images.unwatch(canvas);
                }
                grid.replaceChildren(...nodes);
                previous.clear();
            } else grid.append(...nodes);
            if (at < choices.length) batch = requestAnimationFrame(append);
        }
        append();
    }

    function browse() {
        renderResults(0);
    }

    function renderResults(restorePosition: number) {
        const group = groups.find(item => item.name === collection.value);
        const mosaics = family.value === 'mosaic';
        mode.parentElement!.hidden = mosaics;
        feature.parentElement!.hidden = !mosaics;
        if (mosaics) mode.value = '3d';
        else feature.value = '';
        routes.hidden = !['all', 'mta', 'mosaic', 'station', 'wayfinding'].includes(family.value)
            || !!group && !catalog.some(entry => entry.stop && group.includes(entry));
        if (routes.hidden && trains.value) trains.value = '';
        const route = trains.value;
        const lettering = custom.checked ? text.value.trim() : '';
        const { choices, skipped, flatUnavailable } = selectDesigns({
            family: family.value, group, query: query.value, route, feature: feature.value, mode: mode.value,
            lettering, stars: onlySaved() ? stars : undefined,
        });
        // Search and favorites can reuse cards. Lettering and collection
        // captions change their contents.
        const next = JSON.stringify([lettering, mode.value, rendering().look, collection.value]);
        if (presentation !== next) clearCards();
        presentation = next;
        display(choices, group, restorePosition);
        results.scrollTop = restorePosition;
        const count = choices.length + (mosaics ? ' mosaic' : ' design') + (choices.length === 1 ? '' : 's');
        byId('library-title').textContent = ['street', 'sf'].includes(family.value) ? 'Street library' : 'Station library';
        const note = flatUnavailable ? 'Switch to 3D to see all sign types.'
            : skipped ? skipped + ' hidden because the lettering doesn’t fit.'
            : group?.note;
        const heading = document.createElement('strong');
        heading.textContent = group ? group.name + ' · ' + count : count;
        byId('library-count').replaceChildren(heading, note ?? '');
        resetButton.hidden = !query.value && !group && !route && !feature.value && !onlySaved()
            && mode.value === '3d' && family.value === 'all';
        empty.hidden = Boolean(choices.length);
        empty.querySelector('p')!.textContent = onlySaved() && !stars.size
            ? 'Tap a star to keep a favorite on this device.' : skipped
                ? 'Try a shorter name or simpler characters.' : 'No designs match your filters.';
    }

    function clearFilters(filter: string) {
        family.value = filter;
        mode.value = '3d';
        query.value = collection.value = feature.value = '';
        trains.value = '';
        saved.setAttribute('aria-pressed', 'false');
    }

    query.oninput = family.onchange = mode.onchange = feature.onchange = browse;
    collection.onchange = () => {
        // Collections may span agencies and sign types.
        family.value = 'all';
        query.value = '';
        browse();
    };
    custom.onchange = () => {
        text.hidden = !custom.checked;
        if (custom.checked) {
            text.value ||= currentName();
            text.focus();
            text.select();
        }
        browse();
    };
    text.oninput = browse;
    saved.onclick = () => {
        if (onlySaved()) saved.setAttribute('aria-pressed', 'false');
        else {
            clearFilters('all');
            saved.setAttribute('aria-pressed', 'true');
        }
        browse();
    };
    resetButton.onclick = () => {
        clearFilters('all');
        browse();
        query.focus();
    };
    empty.querySelector('button')!.onclick = () => {
        custom.checked = false;
        text.hidden = true;
        resetButton.click();
    };

    let lastFamily: DesignFamily | undefined;
    return {
        show(current: DesignFamily) {
            gallery.hidden = saved.hidden = false;
            if (current !== lastFamily) {
                clearFilters(current);
                mode.value = rendering().mode;
                position = 0;
            }
            lastFamily = current;
            renderResults(position);
            if (matchMedia('(pointer: fine)').matches) query.focus({ preventScroll: true });
        },
        hide: () => {
            if (results.clientHeight) position = results.scrollTop;
            gallery.hidden = saved.hidden = true;
            clearCards();
        },
        finish() {
            // The editor may supply different lettering next time.
            text.value = '';
            custom.checked = false;
            text.hidden = true;
        },
    };
}
