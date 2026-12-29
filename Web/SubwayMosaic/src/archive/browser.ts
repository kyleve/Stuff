import { previews } from '../editor/previews.ts';
import type { LibraryActions } from '../editor/library.ts';
import { byId } from '../rendering/painting.ts';
import { bullets, routePicker } from './routes.ts';
import { atStop, coverage, covered, featured, findStops, platforms, stopByCode, stops, works, type Filters, type Stop, type Work } from './index.ts';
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

const designs = (total: number) => total + (total === 1 ? ' design' : ' designs');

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
    const expand = byId('archive-expand');
    const summary = byId('archive-summary');
    const nearby = byId('archive-nearby');
    const filters: Filters = {};
    const trains = routePicker(byId('archive-routes'), route => {
        filters.route = route;
        update();
    });
    trains.showRoutes(new Set(stops.flatMap(stop => stop.routes)));
    const initial = stopByCode.get('123')!;
    let selected: Stop | undefined = initial;
    let visible: Stop[] = [];
    let displayed: { stop: Stop; examples: Work[] } | undefined;
    const data = network(stops, covered);
    let camera: Camera | undefined;
    let listPosition = 0, detailPosition = 0;

    function card({ entry, era, designer }: Work) {
        const article = element('article');
        // A mosaic has no Flat option. Preview it as it will open in the editor.
        const design = render(entry.design);
        const button = element('button', '', 'archive-edit');
        button.setAttribute('aria-label', 'Edit ' + entry.name + ' · ' + entry.detail);
        button.onclick = () => load(design, entry);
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
        detail.scrollTop = 0;
        if (examples.length) articles.append(...examples.map(card));
        else articles.append(element('p', 'No editable designs for this platform yet.', 'archive-missing'));
    }

    function showDetail() {
        const name = byId('archive-name');
        const place = byId('archive-place');
        const line = byId('archive-line-info');
        const stop = selected;
        connections.replaceChildren();
        transfers.hidden = true;
        byId('archive-credit').hidden = !stop;
        if (!stop) {
            clearWorks();
            name.textContent = 'No matching stations';
            place.textContent = 'Try a broader search or clear the filters.';
            line.textContent = '';
            summary.textContent = name.textContent;
            return;
        }

        const examples = atStop(stop, filters);
        name.textContent = stop.name;
        place.textContent = stop.borough + ' · Opened ' + stop.year + (stop.closed ? ' · Closed ' + stop.closed : '');
        line.textContent = [stop.division, stop.line, stop.structure, platformAccess(stop.gtfs)].filter(Boolean).join(' · ');
        summary.replaceChildren(bullets(stop.routes), element('strong', stop.name), element('span', designs(examples.length) + ' ↗'));
        const complex = platforms(stop);
        const options = complex.filter(item => visible.includes(item));
        if (options.length > 1) {
            for (const platform of options) {
                const button = element('button');
                const amount = atStop(platform, filters).length;
                button.title = platform.name + ' · ' + platform.line + ' · ' + designs(amount);
                button.setAttribute('aria-label', 'Platform ' + platform.routes.join(' ') + ' · ' + button.title);
                button.setAttribute('aria-pressed', String(platform === stop));
                button.append(bullets(platform.routes), element('span', String(amount)));
                button.onclick = () => {
                    if (platform !== selected) select(platform);
                    connections.querySelector<HTMLButtonElement>('[aria-pressed=true]')!.focus({ preventScroll: true });
                };
                connections.append(button);
            }
        } else {
            if (stop.routes.length) connections.append(bullets(stop.routes));
            connections.append(element('span', designs(examples.length)));
        }
        if (complex.length > options.length) {
            transfers.hidden = false;
            transfers.textContent = 'Clear filters to see all ' + complex.length + ' platforms';
        }
        showWorks(stop, examples);
    }

    function layout(view: 'split' | 'list' | 'map') {
        root.dataset.view = view;
        listToggle.textContent = view === 'list' ? 'Map' : 'List (' + visible.length + ')';
        listToggle.setAttribute('aria-expanded', String(view === 'list'));
        summary.hidden = view !== 'map';
        expand.setAttribute('aria-pressed', String(view === 'map'));
        expand.title = view === 'map' ? 'Show designs' : 'Expand map';
    }

    function select(stop?: Stop, action: MapAction = 'reveal') {
        const previous = list.querySelector<HTMLButtonElement>('[aria-current]');
        if (previous) {
            previous.removeAttribute('aria-current');
            previous.tabIndex = -1;
        }
        selected = stop;
        map?.update(visible, selected, action, filters.route);
        showDetail();
        if (!stop) return;
        const row = list.children[visible.indexOf(stop)] as HTMLButtonElement;
        row.tabIndex = 0;
        row.setAttribute('aria-current', 'true');
        reveal(row);
    }

    function reveal(row: HTMLElement) {
        if (row.offsetTop < list.scrollTop || row.offsetTop + row.offsetHeight > list.scrollTop + list.clientHeight) {
            list.scrollTop = row.offsetTop - (list.clientHeight - row.offsetHeight) / 2;
        }
    }

    function rowFor(stop: Stop) {
        const row = element('button');
        row.tabIndex = -1;
        const n = atStop(stop, filters).length;
        const title = element('strong', stop.name, 'archive-row-title');
        const service = element('span', '', 'archive-service');
        if (stop.routes.length) service.append(bullets(stop.routes));
        service.append(stop.closed ? 'Closed · ' + stop.closed : stop.division + ' · ' + stop.year);
        row.append(title, service);
        if (n) {
            const mark = element('span', String(n), 'archive-total');
            mark.setAttribute('aria-label', designs(n));
            row.append(mark);
        }
        row.onclick = () => {
            select(stop);
            if (root.dataset.view === 'list') {
                layout('split');
                detail.focus({ preventScroll: true });
            }
        };
        return row;
    }

    function update(action: MapAction = 'fit') {
        filters.query = query.value.trim();
        const n = [...fields.querySelectorAll('select')].filter(input => input.value).length;
        filterToggle.querySelector('span')!.textContent = n ? 'Filters (' + n + ')' : 'Filters';
        visible = findStops(filters);
        nearby.hidden = !filters.query || !visible.length;
        layout(root.dataset.view === 'list' ? 'list' : root.dataset.view === 'map' ? 'map' : 'split');
        count.textContent = visible.length === stops.length
            ? coverage.modeled + ' of ' + coverage.total + ' active stations with designs'
            : visible.length + (visible.length === 1 ? ' platform' : ' platforms') + ' · ' +
                designs(visible.reduce((total, s) => total + atStop(s, filters).length, 0));
        list.replaceChildren(...visible.map(rowFor));
        if (!selected || !visible.includes(selected)) selected = visible[0];
        select(selected, action);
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
    const collections = element('optgroup');
    collections.label = 'Collections';
    for (const name of featured) collections.append(new Option(name, name));
    byId('archive-status').append(collections);
    options('borough', stops.map(stop => stop.borough).sort());
    options('line', stops.map(stop => stop.line).sort());
    options('year', stops.map(stop => String(stop.year)).sort());
    options('era', works.map(work => work.era).sort());
    options('designer', works.map(work => work.designer).sort());

    function reset(stop: Stop = initial, action: MapAction = 'fit') {
        trains.value = query.value = '';
        for (const field of root.querySelectorAll('select')) field.value = '';
        for (const key of Object.keys(filters) as (keyof Filters)[]) delete filters[key];
        selected = stop;
        layout('split');
        update(action);
    }
    transfers.onclick = () => {
        reset(selected, 'keep');
        detail.focus({ preventScroll: true });
    };
    nearby.onclick = () => {
        query.value = '';
        update('keep');
    };
    expand.onclick = () => layout(root.dataset.view === 'map' ? 'split' : 'map');
    summary.onclick = () => {
        layout('split');
        detail.focus({ preventScroll: true });
    };
    query.oninput = () => {
        // A previous selection can still match through a note or alias.
        // Follow the new first result only when entering a search.
        if (query.value.trim()) selected = undefined;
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
        if (event.key === 'Enter') {
            layout('split');
            detail.focus({ preventScroll: true });
        } else if (event.key === 'ArrowDown' && selected) {
            event.preventDefault();
            if (listToggle.clientWidth) layout('list');
            list.querySelector<HTMLButtonElement>('[aria-current]')!.focus();
        }
    };
    filterToggle.onclick = () => {
        fields.hidden = !fields.hidden;
        filterToggle.setAttribute('aria-expanded', String(!fields.hidden));
    };
    listToggle.onclick = () => {
        layout(root.dataset.view === 'list' ? 'split' : 'list');
        const row = list.querySelector<HTMLButtonElement>('[aria-current]');
        if (row) reveal(row);
    };
    byId('archive-reset').onclick = () => reset();
    list.onscroll = () => {
        if (list.clientHeight) listPosition = list.scrollTop;
    };
    detail.onscroll = () => {
        if (detail.clientHeight) detailPosition = detail.scrollTop;
    };
    return {
        show(code?: string) {
            root.hidden = false;
            map = stationMap(byId('archive-map'), byId('archive-projection'), select, data, camera);
            const target = code && stopByCode.get(code);
            if (target) {
                fields.hidden = true;
                filterToggle.setAttribute('aria-expanded', 'false');
                listPosition = detailPosition = 0;
                reset(target, 'center');
            } else {
                update(camera ? 'keep' : 'fit');
                if (listPosition) list.scrollTop = listPosition;
                detail.scrollTop = detailPosition;
            }
            if (matchMedia('(pointer: fine)').matches) query.focus({ preventScroll: true });
        },
        hide: () => {
            camera = map?.destroy();
            map = undefined;
            clearWorks();
            list.replaceChildren();
            root.hidden = true;
        },
    };
}
