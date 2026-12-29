import { namesFirst, stationWords } from '../archive/search.ts';
import type { MosaicLook } from '../mosaic/design.ts';
import { previews } from './previews.ts';
import { byId } from '../rendering/painting.ts';
import { systems, renderExample, type DesignFamily, type Rendering } from '../signs/agencies.ts';
import type { Artwork } from '../signs/signs.ts';
import { catalog, collections, matches, series, previewLettering, type Entry } from './catalog.ts';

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

export function setupLibrary(
    load: (design: Artwork) => void, currentFamily: () => DesignFamily,
    rendering: () => { mode: Rendering; look?: MosaicLook }, currentName: () => string,
) {
    const dialog = byId<HTMLDialogElement>('library');
    const template = byId<HTMLTemplateElement>('library-card');
    const archive = byId('archive');
    const toggle = byId<HTMLButtonElement>('archive-toggle');
    const grid = byId('library-grid');
    const results = byId('library-results');
    const images = previews(results);
    const query = byId<HTMLInputElement>('library-query');
    const family = byId<HTMLSelectElement>('library-family');
    const collection = byId<HTMLSelectElement>('library-collection');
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
        if (!dialog.open || !archive.hidden) return;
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
        badge.textContent = systems[entry.system];
        badge.dataset.network = entry.system;
        const detail = node.querySelector('.station-meta span')!;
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

    function clearCards() {
        images.clear();
        visible.clear();
        grid.replaceChildren();
    }

    function browse() {
        const terms = stationWords(query.value);
        const group = groups.find(item => item.name === collection.value);
        const cards = new Map<Entry, ReturnType<typeof card>>();
        let skipped = 0;
        let flatUnavailable = false;
        const matchesQuery = catalog.filter(entry =>
            (family.value === 'all' || family.value === entry.system || family.value === entry.family)
            && (!onlySaved() || stars.has(entry.id))
            && (!group || group.includes(entry)) && matches(entry, terms));
        const sequence = group?.sequence;
        const filtered = sequence
            ? matchesQuery.sort((a, b) => sequence.indexOf(a.name) - sequence.indexOf(b.name))
            : namesFirst(matchesQuery, terms);
        const lettering = custom.checked ? text.value.trim() : '';
        // Search, agency and favorites only filter and reorder the cards.
        // Rebuild when the artwork or a collection's captions change.
        const next = JSON.stringify([lettering, mode.value, rendering().look, collection.value]);
        if (presentation !== next) clearCards();
        presentation = next;
        const preview = previewLettering(lettering);
        const hasAdaptation = lettering && filtered.some(({ design }) =>
            !('kind' in design) && design.tablet === 'broadway');
        for (const entry of filtered) {
            // A favorite or search can return just the original panel. Let it
            // take lettering too, but avoid two identical previews together.
            if (hasAdaptation && !('kind' in entry.design) && entry.design.tablet === 'panel') continue;
            if (mode.value === 'flat' && (entry.system !== 'mta' && entry.system !== 'sf' || entry.family === 'mosaic')) {
                flatUnavailable = true;
                continue;
            }
            const existing = visible.get(entry);
            // A failed thumbnail was replaced with a message. Give it
            // another chance instead of keeping the error across searches.
            if (existing?.canvas.isConnected) {
                cards.set(entry, existing);
                continue;
            }
            const design = preview(entry.design);
            if (design) {
                const item = card(entry, render(design));
                const { node } = item;
                if (group?.history && entry.note) {
                    const caption = document.createElement('p');
                    caption.className = 'station-history';
                    caption.textContent = entry.note;
                    node.append(caption);
                } else if (sequence) {
                    const stop = sequence.indexOf(entry.name) + 1;
                    node.querySelector('.station-meta span')!.textContent = 'Stop ' + stop + ' of ' + sequence.length;
                }
                cards.set(entry, item);
            } else skipped++;
        }
        for (const [entry, { canvas }] of visible) {
            if (!cards.has(entry)) images.unwatch(canvas);
        }
        visible = cards;
        grid.replaceChildren(...Array.from(cards.values(), item => item.node));
        grid.classList.toggle('collection', Boolean(group && collections.includes(group)));
        results.scrollTop = 0;
        const count = cards.size + (cards.size === 1 ? ' design' : ' designs');
        byId('library-title').textContent = group?.name ?? (['street', 'sf'].includes(family.value) ? 'Street library' : 'Station library');
        const note = flatUnavailable ? 'Flat is available for MTA signs and street names. Switch off Flat to include other designs.'
            : skipped ? skipped + ' hidden because the lettering doesn’t fit. Try a shorter name or simpler characters.'
            : group?.note ?? 'Choose a design to edit. Open a photo to see the original.';
        byId('library-count').textContent = count + ' · ' + note;
        empty.hidden = Boolean(cards.size);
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
        mode.value = '3d';
        reset('all');
        query.focus();
    };
    let visit = 0;
    let dispose: (() => void) | undefined;
    function showArchive(active: boolean) {
        archive.hidden = !active;
        results.hidden = saved.hidden = byId('library-count').hidden = active;
        dialog.querySelector<HTMLElement>('.library-filters')!.hidden = active;
        toggle.textContent = active ? '← Library' : 'NYC archive';
        toggle.setAttribute('aria-expanded', String(active));
        if (!active) {
            dispose?.();
            dispose = undefined;
        }
    }
    toggle.onclick = async () => {
        if (!archive.hidden) {
            showArchive(false);
            browse();
            return;
        }
        const request = visit;
        toggle.disabled = true;
        toggle.textContent = 'Loading…';
        try {
            const { openArchive } = await import('../archive/browser.ts');
            if (!dialog.open || request !== visit) return;
            clearCards();
            showArchive(true);
            byId('library-title').textContent = 'NYC archive';
            dispose = openArchive(design => {
                dialog.close();
                load(design);
            }, render);
        } catch {
            if (!dialog.open || request !== visit) return;
            showArchive(false);
            browse();
            byId('library-count').textContent = 'Could not open the archive. Check your connection and try again.';
        } finally {
            toggle.disabled = false;
            if (archive.hidden) toggle.textContent = 'NYC archive';
        }
    };
    dialog.onclose = () => {
        visit++;
        showArchive(false);
        clearCards();
    };
    byId('library-button').onclick = () => {
        mode.value = rendering().mode;
        dialog.showModal();
        reset(currentFamily());
    };
}
