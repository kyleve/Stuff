import { previews } from '../editor/previews.ts';
import type { LibraryActions } from '../editor/library.ts';
import { byId } from '../rendering/painting.ts';
import { bullets } from './bullets.ts';
import { routePicker } from './routes.ts';
import { atStop, coverage, covered, featured, platforms, stationIndex, stopByCode, stops, works, type Filters, type Stop, type Work } from './index.ts';
import { retired } from './history/places.ts';
import { nearestYear, rebuilt } from './history/railway.ts';
import { timeline } from './history/timeline.ts';
import type { Camera } from './projection.ts';
import { network } from './network.ts';
import { stationMap, type MapAction } from './map.ts';
import { comparisonPhoto } from './photos.ts';
import { platformAccess } from './access.ts';

function element<K extends keyof HTMLElementTagNameMap>(tag: K, text = '', style = '') {
    const el = document.createElement(tag);
    el.textContent = text;
    if (style) el.className = style;
    return el;
}

function reference(source: string, name: string, url?: string) {
    const link = element('a', 'Source ↗');
    link.href = source;
    link.rel = 'noreferrer';
    link.target = '_blank';
    link.setAttribute('aria-label', 'Source for ' + name);
    const actions = element('div', '', 'archive-source');
    actions.append(link);
    if (!url) return actions;
    const button = element('button', 'Compare photo');
    button.setAttribute('aria-expanded', 'false');
    const figure = element('figure');
    figure.hidden = true;
    button.onclick = () => {
        if (!figure.childElementCount) {
            const photo = element('img');
            photo.alt = name + ' · reference photograph';
            photo.referrerPolicy = 'no-referrer';
            const caption = element('figcaption', 'Loading photograph…');
            photo.onload = () => { caption.textContent = 'Photo · ' + new URL(source).hostname; };
            photo.onerror = () => {
                photo.remove();
                caption.textContent = 'Photo unavailable. Open the source to view it.';
            };
            figure.append(photo, caption);
            photo.src = url;
        }
        figure.hidden = !figure.hidden;
        button.textContent = figure.hidden ? 'Compare photo' : 'Hide photo';
        button.setAttribute('aria-expanded', String(!figure.hidden));
    };
    actions.prepend(button);
    actions.append(figure);
    return actions;
}

const unit = (total: number) => total === 1 ? ' design' : ' designs';
const designs = (total: number) => total + unit(total);

function designCount(total: number, style = '') {
    const count = element('span', String(total), style);
    count.append(element('span', unit(total), 'archive-unit'));
    return count;
}

type Sidebar = 'stations' | 'details';

export function setupArchive({ load, render }: LibraryActions) {
    const root = byId('archive');
    const query = byId<HTMLInputElement>('station-query');
    const list = byId('archive-list');
    const detail = byId('archive-detail');
    const articles = byId('archive-works');
    const connections = byId('archive-platforms');
    const transfers = byId('archive-transfers');
    const count = byId('archive-count');
    let map: ReturnType<typeof stationMap> | undefined;
    const images = previews(detail, () => !!map?.moving);
    const filterToggle = byId('archive-filters');
    const fields = byId('archive-fields');
    const listToggle = byId('archive-list-toggle');
    const stationPanel = byId('archive-stations-toggle');
    const activeFilters = byId('archive-active-filters');
    const detailPanel = byId('archive-details-toggle');
    const expand = byId('archive-expand');
    const summary = byId('archive-summary');
    const nearby = byId('archive-nearby');
    const yearMatch = byId<HTMLButtonElement>('archive-history-match');
    const filters: Filters = {};
    const trains = routePicker(byId('archive-routes'), route => {
        filters.route = route;
        update();
    });
    const initial = stopByCode.get('123')!;
    let selected: Stop | undefined = initial;
    let preferred: Stop | undefined = selected;
    let candidates: Stop[] = [];
    const rows = new Map<Stop, HTMLButtonElement>();
    let visible: Stop[] = [];
    let displayed: { stop: Stop; examples: Work[] } | undefined;
    const data = network(stops, covered);
    const allStops = stops.concat(retired);
    const findStops = stationIndex(allStops);
    const history = timeline(data, showResults);
    let camera: Camera | undefined;
    let position: { list?: { top: number; width: number; height: number }; detail: number } = { detail: 0 };
    const desktop = matchMedia('(width > 1080px)');
    // Expand temporarily hides both sidebars. Remember which ones to
    // restore, even if the window crosses the compact layout in between.
    let sidebars: Sidebar | 'split' = 'split';
    let view: 'split' | 'map' | 'list' = 'split';

    function card({ entry, era, designer }: Work) {
        const article = element('article');
        // A mosaic has no Flat option. Preview it as it will open in the editor.
        const design = render(entry.design);
        const button = element('button', '', 'archive-edit');
        button.setAttribute('aria-description', entry.detail);
        button.onclick = () => {
            history.pause();
            load(design, entry);
        };
        const canvas = element('canvas');
        canvas.setAttribute('aria-hidden', 'true');
        images.watch(canvas, design);
        button.append(canvas, element('span', entry.name), element('strong', 'Edit ↗'));
        article.append(button, element('p', era + ' · ' + designer));
        if (entry.note) article.append(element('p', entry.note, 'station-history'));
        if (entry.source) article.append(reference(entry.source, entry.name, comparisonPhoto(entry)));
        else article.append(element('p', 'Illustrative design'));
        return article;
    }

    function clearWorks() {
        images.clear();
        articles.replaceChildren();
        displayed = undefined;
    }

    function showWorks(stop: Stop, examples: Work[]) {
        // Changing a filter can leave the selection untouched. Keep
        // thumbnails, an open comparison photo and the reader's place.
        if (displayed?.stop === stop && displayed.examples.length === examples.length &&
            examples.every((work, i) => work === displayed!.examples[i])) return;
        clearWorks();
        displayed = { stop, examples };
        position.detail = 0;
        if (examples.length) articles.append(...examples.map(card));
        else articles.append(element('p', 'No editable designs for this platform yet.', 'archive-missing'));
    }

    function showDetail() {
        const { historical, platforms: open } = history.scene;
        const name = byId('archive-name');
        const place = byId('archive-place');
        const line = byId('archive-line-info');
        const stop = selected;
        connections.replaceChildren();
        transfers.hidden = true;
        yearMatch.hidden = true;
        byId('archive-credit').hidden = !stop;
        if (!stop) {
            clearWorks();
            line.textContent = '';
            const year = nearestYear(candidates, history.year);
            if (year) {
                name.textContent = historical ? 'No matches this year' : 'No matches today';
                place.textContent = '';
                yearMatch.hidden = false;
                yearMatch.textContent = 'View ' + year + ' map →';
                yearMatch.onclick = () => {
                    if (view === 'list') layout('split');
                    history.showYear(year);
                };
                summary.replaceChildren(element('strong', name.textContent), element('span', yearMatch.textContent));
            } else {
                name.textContent = 'No matching stations';
                place.textContent = 'Try a broader search or clear the filters.';
                summary.textContent = name.textContent;
            }
            return;
        }

        const examples = atStop(stop, filters);
        name.textContent = stop.name;
        const date = historical && rebuilt.has(stop.gtfs) ? 'Rebuilt ' : 'Opened ';
        place.textContent = stop.borough + ' · ' + date + stop.year + (stop.closed ? ' · Closed ' + stop.closed : '');
        line.textContent = [stop.division, stop.line, historical ? '' : stop.structure, historical ? '' : platformAccess(stop.gtfs)]
            .filter(Boolean).join(' · ');
        summary.replaceChildren(element('strong', stop.name), element('span', designs(examples.length) + ' ↗'));
        if (!historical) summary.prepend(bullets(stop.routes));
        const complex = platforms(stop).filter(p => open.has(p.gtfs));
        const options = complex.filter(item => visible.includes(item));
        if (options.length > 1) {
            for (const platform of options) {
                const button = element('button');
                const amount = atStop(platform, filters).length;
                button.title = platform.name + ' · ' + platform.line;
                button.setAttribute('aria-pressed', String(platform === stop));
                button.append(historical ? platform.line : bullets(platform.routes), designCount(amount));
                button.onclick = () => {
                    if (platform !== selected) select(platform);
                    connections.querySelector<HTMLButtonElement>('[aria-pressed=true]')!.focus({ preventScroll: true });
                };
                connections.append(button);
            }
        } else {
            if (stop.routes.length && !historical) connections.append(bullets(stop.routes));
            connections.append(element('span', designs(examples.length)));
        }
        if (complex.length > options.length) {
            transfers.hidden = false;
            transfers.textContent = 'Clear filters to see all ' + complex.length + ' platforms';
        }
        showWorks(stop, examples);
    }

    function labelList() {
        listToggle.textContent = view === 'list' ? 'Map' : 'List (' + visible.length + ')';
    }

    function layout(next: typeof view) {
        if (next === 'list') history.pause();
        view = next;
        const shown = desktop.matches && view !== 'map' ? sidebars : view;
        root.dataset.view = shown;
        const stations = shown === 'split' || shown === 'stations';
        const details = shown !== 'map' && shown !== 'stations';
        stationPanel.setAttribute('aria-expanded', String(stations));
        stationPanel.title = stations ? 'Hide station list' : 'Show station list';
        detailPanel.setAttribute('aria-expanded', String(details));
        detailPanel.title = details ? 'Hide station details' : 'Show station details';
        labelList();
        listToggle.setAttribute('aria-expanded', String(shown === 'list'));
        summary.hidden = details;
        expand.setAttribute('aria-pressed', String(shown === 'map'));
        expand.title = shown === 'map' ? 'Restore map layout' : 'Expand map';
        positionPanels();
    }

    function togglePanel(panel: Sidebar) {
        if (view === 'map') sidebars = panel;
        else if (sidebars === panel) return layout('map');
        else if (sidebars === 'split') sidebars = panel === 'stations' ? 'details' : 'stations';
        else sidebars = 'split';
        layout('split');
    }

    function showPanel(panel: Sidebar) {
        if (!desktop.matches) layout(panel === 'stations' ? 'list' : 'split');
        else if (view === 'map' || sidebars !== 'split' && sidebars !== panel) togglePanel(panel);
        if (panel === 'details') detail.focus({ preventScroll: true });
        else list.querySelector<HTMLButtonElement>('[aria-current]')?.focus();
    }

    function select(stop: Stop) {
        history.pause();
        preferred = stop;
        highlight(stop, 'reveal');
    }

    function highlight(stop: Stop | undefined, action: MapAction) {
        const previous = selected && rows.get(selected);
        const retained = action === 'date' && stop === selected && previous?.hasAttribute('aria-current');
        if (previous) {
            previous.removeAttribute('aria-current');
            previous.tabIndex = -1;
        }
        selected = stop;
        map?.update(history.scene, visible, selected, action, filters.route);
        showDetail();
        if (stop) {
            const row = rows.get(stop)!;
            row.tabIndex = 0;
            row.setAttribute('aria-current', 'true');
        }
        if (retained) return;
        position.list = undefined;
        positionPanels();
    }

    function rememberList() {
        if (list.clientHeight) {
            position.list = { top: list.scrollTop, width: list.clientWidth, height: list.clientHeight };
        }
    }

    // A hidden panel ignores scrollTop writes. Restore an offset only
    // when the same results fit the same space. After rotating a phone,
    // a row centered in the old list may be below the new one's bottom.
    function positionPanels() {
        detail.scrollTop = position.detail;
        if (!list.clientHeight) return;
        if (position.list?.height === list.clientHeight && position.list.width === list.clientWidth) {
            list.scrollTop = position.list.top;
            return;
        }
        const row = list.querySelector<HTMLButtonElement>('[aria-current]');
        if (row && (row.offsetTop < list.scrollTop || row.offsetTop + row.offsetHeight > list.scrollTop + list.clientHeight)) {
            list.scrollTop = row.offsetTop - (list.clientHeight - row.offsetHeight) / 2;
        }
        rememberList();
    }

    function rowFor(stop: Stop) {
        const row = element('button');
        row.tabIndex = -1;
        const n = atStop(stop, filters).length;
        const title = element('strong', stop.name, 'archive-row-title');
        // Crossing Today changes the legend on every row. Keep both
        // captions so a reversal reuses the same buttons and train discs.
        const service = element('span', '', 'archive-service service-info');
        if (stop.routes.length) service.append(bullets(stop.routes));
        service.append(stop.closed ? 'Closed · ' + stop.closed : stop.division + ' · ' + stop.year);
        row.append(title, service, element('span', stop.division + ' · ' + stop.line, 'archive-service history-info'));
        if (n) row.append(designCount(n, 'archive-total'));
        row.onclick = () => {
            select(stop);
            if (root.dataset.view === 'list') showPanel('details');
        };
        return row;
    }

    function update(action: MapAction = 'fit') {
        history.pause();
        filters.query = query.value.trim();
        const active = [...root.querySelectorAll('select')].filter(input => input.value);
        const n = active.filter(input => fields.contains(input)).length;
        filterToggle.querySelector('span')!.textContent = n ? 'Filters (' + n + ')' : 'Filters';
        activeFilters.textContent = active.length ? String(active.length) : '';
        stationPanel.ariaLabel = active.length
            ? 'Station list, ' + active.length + (active.length === 1 ? ' active filter' : ' active filters')
            : 'Station list';
        stationPanel.ariaDescription = active.length ? 'Filtered by ' + active.map(input => input.value).join(', ') : null;
        activeFilters.title = stationPanel.ariaDescription ?? '';
        candidates = findStops(filters);
        clearRows();
        showResults(action);
    }

    function clearRows() {
        list.replaceChildren();
        rows.clear();
    }

    let shown = data;
    function showResults(action: MapAction) {
        // The nearest match can change halfway through a long closure,
        // even across years where the tracks and station list stay put.
        if (action === 'date' && shown === history.scene) {
            if (!selected && candidates.length) showDetail();
            return;
        }
        const { historical, platforms } = history.scene;
        if (shown.historical !== historical) {
            trains.historical = historical;
            closed.text = historical ? 'Closed today' : 'Closed';
        }
        shown = history.scene;
        const visibleBefore = visible;
        visible = candidates.filter(stop => platforms.has(stop.gtfs));
        nearby.hidden = !filters.query || !visible.length;
        labelList();
        count.textContent = !historical && visible.length === stops.length
            ? coverage.modeled + ' of ' + coverage.total + ' active stations with designs'
            : visible.length + (visible.length === 1 ? ' platform' : ' platforms') + ' · ' +
                designs(visible.reduce((total, s) => total + atStop(s, filters).length, 0));
        // Dates only change membership. Keep the station order, existing
        // buttons and their artwork while joining and retiring platforms.
        for (const stop of visibleBefore) if (!platforms.has(stop.gtfs)) rows.get(stop)?.remove();
        let before = list.firstElementChild;
        for (const stop of visible) {
            let row = rows.get(stop);
            if (!row) {
                row = rowFor(stop);
                rows.set(stop, row);
            }
            if (row !== before) list.insertBefore(row, before);
            else before = row.nextElementSibling;
        }
        const target = preferred && visible.includes(preferred) ? preferred
            : selected && visible.includes(selected) ? selected : visible[0];
        preferred ??= target;
        highlight(target, action);
    }

    function options(key: keyof Filters, values: string[]) {
        const field = byId<HTMLSelectElement>('archive-' + key);
        field.replaceChildren(field.options[0]);
        for (const value of new Set(values)) field.add(new Option(value, value));
        field.onchange = () => {
            filters[key] = field.value;
            update();
        };
    }
    options('status', ['With designs', 'Mosaics', 'Modern signs', 'Still to model', 'Closed']);
    const closed = root.querySelector<HTMLOptionElement>('#archive-status option[value="Closed"]')!;
    const collections = element('optgroup');
    collections.label = 'Collections';
    for (const name of featured) collections.append(new Option(name, name));
    byId('archive-status').append(collections);
    options('borough', stops.map(stop => stop.borough).sort());
    options('line', allStops.map(stop => stop.line).sort());
    options('year', allStops.map(stop => String(stop.year)).sort());
    options('era', works.map(work => work.era).sort());
    options('designer', works.map(work => work.designer).sort());

    function reset(stop: Stop = initial, action: MapAction = 'fit') {
        trains.value = query.value = '';
        for (const field of root.querySelectorAll('select')) field.value = '';
        for (const key of Object.keys(filters) as (keyof Filters)[]) delete filters[key];
        preferred = stop;
        layout('split');
        update(action);
    }
    transfers.onclick = () => {
        reset(selected, 'keep');
        detail.focus({ preventScroll: true });
    };
    nearby.onclick = () => {
        preferred = selected;
        query.value = '';
        update('keep');
    };
    stationPanel.onclick = () => togglePanel('stations');
    detailPanel.onclick = () => togglePanel('details');
    desktop.addEventListener('change', () => layout(view === 'list' ? 'split' : view));
    expand.onclick = () => layout(view === 'map' ? 'split' : 'map');
    summary.onclick = () => yearMatch.hidden ? showPanel('details') : yearMatch.click();
    query.oninput = () => {
        // A previous selection can still match through a note or alias.
        // Follow the new first result only when entering a search.
        if (query.value.trim()) selected = preferred = undefined;
        update();
    };
    list.onkeydown = event => {
        if (!selected) return;
        const index = visible.indexOf(selected);
        const to = new Map([['ArrowUp', index - 1], ['ArrowDown', index + 1], ['Home', 0], ['End', visible.length - 1]]);
        const i = to.get(event.key);
        if (i === undefined || !visible[i]) return;
        event.preventDefault();
        select(visible[i]);
        (list.children[i] as HTMLButtonElement).focus({ preventScroll: true });
    };
    query.onkeydown = event => {
        if (event.key === 'Enter') showPanel('details');
        else if (event.key === 'ArrowDown' && selected) {
            event.preventDefault();
            showPanel('stations');
        }
    };
    filterToggle.onclick = () => {
        fields.hidden = !fields.hidden;
        filterToggle.setAttribute('aria-expanded', String(!fields.hidden));
    };
    listToggle.onclick = () => layout(view === 'list' ? 'split' : 'list');
    byId('archive-reset').onclick = () => reset();
    list.onscroll = rememberList;
    for (const panel of [list, detail]) {
        panel.addEventListener('focusin', history.pause);
        panel.addEventListener('pointerdown', history.pause);
        panel.addEventListener('wheel', history.pause, { passive: true });
    }
    detail.onscroll = () => {
        if (detail.clientHeight) position.detail = detail.scrollTop;
    };
    return {
        show(code?: string) {
            root.hidden = false;
            map = stationMap(select, data, camera);
            const target = code && stopByCode.get(code);
            if (target) {
                history.close();
                fields.hidden = true;
                filterToggle.setAttribute('aria-expanded', 'false');
                reset(target, 'center');
            } else {
                const saved = { ...position };
                update(camera ? 'keep' : 'fit');
                if (camera) position = saved;
                layout(view);
            }
            if (matchMedia('(pointer: fine)').matches) query.focus({ preventScroll: true });
        },
        hide: () => {
            history.pause();
            camera = map?.destroy();
            map = undefined;
            clearWorks();
            clearRows();
            root.hidden = true;
        },
    };
}
