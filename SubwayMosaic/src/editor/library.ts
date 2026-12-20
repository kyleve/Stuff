import { byId, draw, raster } from '../rendering/painting.ts';
import { agencies, renderExample, type DesignFamily, type Rendering } from '../signs/agencies.ts';
import type { Artwork } from '../signs/signs.ts';
import { catalog, collections, matches, searchTerms, series, tryText, type Entry } from './catalog.ts';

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

function previews(root: HTMLElement) {
    const jobs = new WeakMap<Element, Artwork>();
    const queue = new Set<HTMLCanvasElement>();
    let loading = false;
    const observer = new IntersectionObserver(entries => {
        for (const entry of entries) {
            const canvas = entry.target as HTMLCanvasElement;
            if (entry.isIntersecting && canvas.isConnected) queue.add(canvas);
            else queue.delete(canvas);
        }
        void thumbnails();
    }, { root, rootMargin: '160px 0px' });

    async function thumbnails() {
        if (loading) return;
        loading = true;
        try {
            // A scroll or a search can replace the queue while a card is in
            // flight. Only that one job can hold up the next visible card.
            for (const canvas of queue) {
                queue.delete(canvas);
                observer.unobserve(canvas);
                const design = jobs.get(canvas)!;
                const obsolete = () => !canvas.isConnected;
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

    return {
        watch(canvas: HTMLCanvasElement, design: Artwork) {
            jobs.set(canvas, design);
            observer.observe(canvas);
        },
        clear() {
            queue.clear();
            observer.disconnect();
        },
    };
}

export function setupLibrary(
    load: (design: Artwork) => void, currentFamily: () => DesignFamily,
    rendering: () => Rendering, currentName: () => string,
) {
    const dialog = byId<HTMLDialogElement>('library');
    const template = byId<HTMLTemplateElement>('library-card');
    const grid = byId('library-grid');
    const results = byId('library-results');
    const images = previews(results);
    const query = byId<HTMLInputElement>('library-query');
    const family = byId<HTMLSelectElement>('library-family');
    const collection = byId<HTMLSelectElement>('library-collection');
    const mode = byId<HTMLSelectElement>('library-view');
    const custom = byId<HTMLInputElement>('library-try');
    const text = byId<HTMLInputElement>('library-text');
    const saved = byId<HTMLButtonElement>('library-saved');
    const empty = byId('library-empty');
    let stars = favorites();
    window.addEventListener('storage', event => {
        if (event.key !== storageKey && event.key !== null) return;
        stars = favorites();
        if (dialog.open) browse();
    });
    const groups = [...collections, ...series];
    const onlySaved = () => saved.getAttribute('aria-pressed') === 'true';

    function card(entry: Entry, design: Artwork) {
        const node = template.content.firstElementChild!.cloneNode(true) as HTMLElement;
        const button = node.querySelector('button')!;
        button.querySelector('span')!.textContent = entry.name;
        button.setAttribute('aria-label', 'Use ' + entry.name + ' · ' + entry.detail);
        button.onclick = () => {
            dialog.close();
            load(design);
        };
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
        badge.textContent = agencies[entry.agency];
        badge.dataset.network = entry.agency;
        const detail = node.querySelector('.station-meta span')!;
        detail.textContent = entry.detail;
        const link = node.querySelector('a')!;
        if (entry.source) {
            link.href = entry.source;
            link.setAttribute('aria-label', 'Photo of ' + entry.name + ' · ' + entry.detail);
        } else {
            link.replaceWith('Imagined design');
        }
        images.watch(node.querySelector('canvas')!, design);
        return node;
    }

    function browse() {
        images.clear();
        const terms = searchTerms(query.value).split(' ');
        const group = groups.find(item => item.name === collection.value);
        const cards = [];
        let skipped = 0;
        let flatUnavailable = false;
        const filtered = catalog.filter(entry =>
            (family.value === 'all' || family.value === entry.agency || family.value === entry.family)
            && (!onlySaved() || stars.has(entry.id))
            && (!group || group.includes(entry)) && matches(entry, terms));
        const lettering = custom.checked ? text.value.trim() : '';
        const hasAdaptation = lettering && filtered.some(({ design }) =>
            !('kind' in design) && design.tablet === 'broadway');
        for (const entry of filtered) {
            // A favorite or search can return just the original panel. Let it
            // take lettering too, but avoid two identical previews together.
            if (hasAdaptation && !('kind' in entry.design) && entry.design.tablet === 'panel') continue;
            if (mode.value === 'flat' && (entry.agency !== 'mta' || entry.family === 'mosaic')) {
                flatUnavailable = true;
                continue;
            }
            const design = tryText(entry.design, lettering);
            if (design) cards.push(card(entry, renderExample(design, mode.value as Rendering)));
            else skipped++;
        }
        grid.replaceChildren(...cards);
        grid.classList.toggle('collection', Boolean(group && collections.includes(group)));
        results.scrollTop = 0;
        const count = cards.length + (cards.length === 1 ? ' design' : ' designs');
        byId('library-title').textContent = group?.name ?? 'Station library';
        const note = flatUnavailable ? 'Flat is available for MTA signs. Choose 2D or 3D to include other designs.'
            : skipped ? skipped + ' hidden because the lettering doesn’t fit. Try a shorter name or simpler characters.'
            : group?.note ?? 'Choose a design to edit. Open a photo to see the original.';
        byId('library-count').textContent = count + ' · ' + note;
        empty.hidden = Boolean(cards.length);
        empty.querySelector('p')!.textContent = onlySaved() && !stars.size
            ? 'Tap a star to keep a favorite on this device.' : 'No designs match your filters.';
    }

    function reset(filter: string) {
        family.value = filter;
        query.value = collection.value = text.value = '';
        custom.checked = false;
        text.hidden = true;
        saved.setAttribute('aria-pressed', 'false');
        browse();
    }

    query.oninput = () => {
        family.value = 'all';
        collection.value = '';
        browse();
    };
    family.onchange = mode.onchange = browse;
    collection.onchange = () => {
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
        const enabling = !onlySaved();
        saved.setAttribute('aria-pressed', String(enabling));
        if (enabling) {
            family.value = 'all';
            collection.value = query.value = '';
        }
        browse();
    };
    empty.querySelector('button')!.onclick = () => {
        if (mode.value === 'flat') mode.value = '2d';
        reset('all');
        query.focus();
    };
    dialog.onclose = () => {
        images.clear();
        grid.replaceChildren();
    };
    byId('library-button').onclick = () => {
        mode.value = rendering();
        dialog.showModal();
        reset(currentFamily());
    };
}
