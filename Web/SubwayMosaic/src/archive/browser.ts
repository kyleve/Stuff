import { previews } from '../editor/previews.ts';
import { byId } from '../rendering/painting.ts';
import { renderExample, type Rendering } from '../signs/agencies.ts';
import { routeColor, type Artwork } from '../signs/signs.ts';
import { atStop, coverage, covered, featured, findStops, stops, works, type Filters, type Stop, type Work } from './index.ts';
import { stationMap } from './map.ts';
import { comparisonPhoto } from './photos.ts';

function element<K extends keyof HTMLElementTagNameMap>(tag: K, text = '', style = '') {
    const el = document.createElement(tag);
    el.textContent = text;
    if (style) el.className = style;
    return el;
}

function bullets(stop: Stop) {
    const group = element('span', '', 'route-bullets');
    for (const route of stop.routes) {
        const dot = element('b', route);
        dot.style.backgroundColor = routeColor(route);
        if ('GNQRW'.includes(route)) dot.style.color = '#101010';
        group.append(dot);
    }
    return group;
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

export function openArchive(load: (design: Artwork) => void, mode: Rendering) {
    const root = byId('archive');
    const query = byId<HTMLInputElement>('station-query');
    const list = byId('archive-list');
    const detail = byId('archive-detail');
    const count = byId('archive-count');
    const images = previews(detail);
    const filterToggle = byId('archive-filters');
    const fields = byId('archive-fields');
    const listToggle = byId('archive-list-toggle');
    const filters: Filters = {};
    let selected: Stop | undefined = stops.find(stop => stop.gtfs === '123');
    let visible: Stop[] = [];
    const map = stationMap(byId('archive-map'), select, stops, covered);

    function card({ entry, era, designer }: Work) {
        const article = element('article');
        // A mosaic has no Flat option. Preview it as it will open in the editor.
        const design = renderExample(entry.design, mode);
        const button = element('button', '', 'archive-edit');
        button.setAttribute('aria-label', 'Edit ' + entry.name + ' · ' + entry.detail);
        button.onclick = () => load(design);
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

    function showDetail() {
        images.clear();
        detail.replaceChildren();
        detail.scrollTop = 0;
        if (!selected) {
            detail.append(element('h3', 'No matching stations'), element('p', 'Try a broader search or reset the filters.'));
            return;
        }
        const stop = selected;
        const dates = stop.closed ? 'Opened ' + stop.year + ' · Closed ' + stop.closed : 'Opened ' + stop.year;
        const about = element('div', '', 'archive-about');
        about.append(bullets(stop), element('h3', stop.name), element('p', stop.borough + ' · ' + dates),
            element('p', stop.division + ' · ' + stop.line + ' · ' + stop.structure));
        detail.append(about);
        const examples = atStop(stop, filters);
        if (examples.length) detail.append(...examples.map(card));
        else detail.append(element('p', 'This platform is in the inventory. No editable designs yet.', 'archive-missing'));
        const transfers = stops.filter(other => other.complex === stop.complex && other.gtfs !== stop.gtfs);
        if (transfers.length) {
            const next = element('div', '', 'archive-related');
            next.append(element('h4', 'In this complex'));
            for (const other of transfers) {
                const button = element('button', other.name + ' · ' + other.line);
                button.prepend(bullets(other));
                button.onclick = () => {
                    if (!visible.includes(other)) reset(other);
                    else select(other);
                    detail.focus({ preventScroll: true });
                };
                next.append(button);
            }
            detail.append(next);
        }
        const note = element('footer', 'Opening years refer to platforms. Designer names describe the design tradition. ');
        const source = element('a', 'MTA station data ↗');
        source.href = 'https://data.ny.gov/Transportation/MTA-Subway-Stations/39hk-dx4f';
        source.rel = 'noreferrer';
        source.target = '_blank';
        note.append(source);
        detail.append(note);
    }

    function showList(open: boolean) {
        root.classList.toggle('listing', open);
        listToggle.textContent = open ? 'Map' : 'List';
        listToggle.setAttribute('aria-expanded', String(open));
    }

    function select(stop: Stop, fit = false) {
        const previous = list.querySelector<HTMLButtonElement>('[aria-current]');
        if (previous) {
            previous.removeAttribute('aria-current');
            previous.tabIndex = -1;
        }
        selected = stop;
        const row = list.children[visible.indexOf(stop)] as HTMLButtonElement | undefined;
        if (row) {
            row.tabIndex = 0;
            row.setAttribute('aria-current', 'true');
            if (row.offsetTop < list.scrollTop || row.offsetTop + row.offsetHeight > list.scrollTop + list.clientHeight) {
                list.scrollTop = row.offsetTop - list.clientHeight / 2;
            }
        }
        map.update(visible, selected, fit);
        showDetail();
    }

    function update() {
        filters.query = query.value;
        const n = Object.entries(filters).filter(([key, value]) => key !== 'query' && key !== 'status' && value).length;
        filterToggle.textContent = n ? 'Filters (' + n + ')' : 'Filters';
        visible = findStops(filters);
        const total = visible.length;
        count.textContent = total + (total === 1 ? ' platform group' : ' platform groups') + ' · ' +
            coverage.modeled + ' of ' + coverage.total + ' active stations modeled citywide';
        list.replaceChildren(...visible.map(stop => {
            const row = element('button');
            row.tabIndex = -1;
            row.append(element('strong', stop.name), element('span', stop.closed ? 'Closed · ' + stop.closed
                : stop.routes.join(' ') + ' · ' + stop.division + ' · ' + stop.year));
            if (covered.has(stop.gtfs)) row.append(element('i', '●'));
            row.onclick = () => {
                select(stop);
                if (root.classList.contains('listing')) {
                    showList(false);
                    detail.focus({ preventScroll: true });
                }
            };
            return row;
        }));
        if (!selected || !visible.includes(selected)) selected = visible[0];
        if (selected) select(selected, true);
        else {
            map.update(visible, undefined, true);
            showDetail();
        }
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
    options('status', ['With designs', 'Still to model', 'Closed']);
    const collections = element('optgroup');
    collections.label = 'Collections';
    for (const name of featured) collections.append(new Option(name, name));
    byId('archive-status').append(collections);
    options('borough', stops.map(stop => stop.borough).sort());
    options('route', stops.flatMap(stop => stop.routes).sort());
    options('line', stops.map(stop => stop.line).sort());
    options('year', stops.map(stop => String(stop.year)).sort());
    options('era', works.map(work => work.era).sort());
    options('designer', works.map(work => work.designer).sort());

    function reset(stop?: Stop) {
        query.value = '';
        for (const field of root.querySelectorAll('select')) field.value = '';
        for (const key of Object.keys(filters) as (keyof Filters)[]) delete filters[key];
        selected = stop ?? stops.find(item => item.gtfs === '123');
        showList(false);
        update();
    }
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
    fields.hidden = true;
    filterToggle.setAttribute('aria-expanded', 'false');
    filterToggle.onclick = () => {
        fields.hidden = !fields.hidden;
        filterToggle.setAttribute('aria-expanded', String(!fields.hidden));
    };
    listToggle.onclick = () => {
        showList(!root.classList.contains('listing'));
        if (selected) select(selected);
    };
    byId('archive-reset').onclick = () => reset();
    reset();
    query.focus({ preventScroll: true });
    return () => {
        images.clear();
        map.destroy();
        list.replaceChildren();
        detail.replaceChildren();
        query.oninput = list.onkeydown = filterToggle.onclick = listToggle.onclick = null;
        byId('archive-reset').onclick = null;
        for (const field of root.querySelectorAll('select')) field.onchange = null;
    };
}
