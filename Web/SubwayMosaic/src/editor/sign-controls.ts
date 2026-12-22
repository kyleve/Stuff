import { routeColor, type StationSign, type TransitSign, type WayRow } from '../signs/signs.ts';

function routeText(text: string) {
    let count = 0;
    return text.replace(/[^A-Za-z0-9 ]/g, '').toUpperCase().replace(/[A-Z0-9]/g, c => ++count <= 8 ? c : '');
}

function showRoutes(input: HTMLInputElement, routes: string) {
    const discs = input.nextElementSibling!;
    if (discs.textContent === routes) return;
    discs.replaceChildren(...Array.from(routes, route => {
        const disc = document.createElement('b');
        disc.textContent = route;
        disc.style.background = routeColor(route);
        if ('NQRW'.includes(route)) disc.style.color = 'var(--ink)';
        return disc;
    }));
}

export function setupSignControls(edit: (sign: TransitSign) => void) {
    const root = document.getElementById('sign-controls')!;
    const field = <T extends HTMLElement = HTMLElement>(id: string) => root.querySelector<T>('#' + id)!;
    const input = (id: string) => field<HTMLInputElement>(id);
    const text = (id: string) => field<HTMLTextAreaElement>(id);
    const placement = root.querySelectorAll<HTMLInputElement>('[name="placement"]');
    const stripes = root.querySelectorAll<HTMLButtonElement>('.rail-stripes button');
    const wear = input('sign-wear');
    const amount = root.querySelector('output')!;
    const rows = Array.from(root.querySelectorAll<HTMLElement>('.way-row'), (panel, i) => ({
        panel,
        arrow: field<HTMLSelectElement>('way-arrow-' + i),
        type: field<HTMLSelectElement>('way-type-' + i),
        text: text('way-text-' + i),
        routes: input('way-routes-' + i),
        accessible: input('way-accessible-' + i),
        remove: field('way-remove-' + i),
    }));
    let current: TransitSign;

    // Only replace field values when loading a design or moving rows. Live edits
    // must preserve text selections, in-progress line breaks and route spacing.
    function load(sign: TransitSign) {
        current = sign;
        field('station-fields').hidden = sign.kind !== 'station';
        field('way-fields').hidden = sign.kind !== 'wayfinding';
        field('rail-fields').hidden = sign.kind !== 'north' && sign.kind !== 'lirr';
        wear.value = String(Math.round(sign.wear * 100));
        if (sign.kind === 'station') {
            for (const radio of placement) radio.checked = sign.placement === radio.value;
            text('station-name').value = sign.name;
            text('station-detail').value = sign.detail;
            input('station-routes').value = sign.routes;
            input('station-accessible').checked = sign.accessible;
            text('station-elevator').value = sign.elevator;
        } else if (sign.kind === 'wayfinding') {
            rows.forEach((fields, i) => {
                const row = sign.rows[i];
                fields.panel.hidden = !row;
                if (!row) return;
                fields.arrow.value = row.arrow;
                fields.type.value = row.type;
                fields.text.value = row.text;
                fields.routes.value = row.routes;
                fields.accessible.checked = row.accessible;
                fields.remove.hidden = sign.rows.length === 1;
            });
            field('way-add').hidden = sign.rows.length === rows.length;
        } else {
            input('rail-name').value = sign.name;
            input('rail-left').value = sign.left;
            input('rail-right').value = sign.right;
            input('rail-italic').checked = sign.italic;
            input('rail-band').value = sign.band;
        }
        refresh(sign);
    }

    function refresh(sign: TransitSign) {
        if (amount.value !== wear.value + '%') amount.value = wear.value + '%';
        if (sign.kind === 'station') {
            const entrance = sign.placement === 'entrance';
            input('station-routes').parentElement!.hidden = !entrance;
            input('station-accessible').parentElement!.hidden = sign.placement === 'column';
            field('elevator-field').hidden = !entrance || !sign.accessible;
            showRoutes(input('station-routes'), sign.routes);
        } else if (sign.kind === 'wayfinding') {
            sign.rows.forEach((row, i) => {
                const routes = rows[i].routes;
                routes.parentElement!.hidden = row.type === 'text';
                showRoutes(routes, row.routes);
            });
        } else {
            for (const button of stripes) button.setAttribute('aria-pressed', String(button.value === sign.band.toLowerCase()));
        }
    }

    function update() {
        const weathering = wear.valueAsNumber / 100;
        if (current.kind === 'station') {
            current = {
                kind: 'station', wear: weathering,
                placement: root.querySelector<HTMLInputElement>('[name="placement"]:checked')!.value as StationSign['placement'],
                name: text('station-name').value, detail: text('station-detail').value,
                routes: input('station-routes').value.replaceAll(' ', ''),
                accessible: input('station-accessible').checked, elevator: text('station-elevator').value,
            };
        } else if (current.kind === 'wayfinding') {
            current = {
                kind: 'wayfinding', wear: weathering,
                rows: rows.slice(0, current.rows.length).map(row => ({
                    arrow: row.arrow.value as WayRow['arrow'], type: row.type.value as WayRow['type'],
                    text: row.text.value, routes: row.routes.value.replaceAll(' ', ''), accessible: row.accessible.checked,
                })),
            };
        } else {
            current = {
                kind: current.kind, wear: weathering,
                name: input('rail-name').value, left: input('rail-left').value, right: input('rail-right').value,
                italic: input('rail-italic').checked, band: input('rail-band').value,
            };
        }
        refresh(current);
        edit(current);
    }

    for (const routes of root.querySelectorAll<HTMLInputElement>('.sign-routes input')) {
        routes.oninput = () => {
            const value = routeText(routes.value);
            if (value === routes.value) return;
            const caret = routeText(routes.value.slice(0, routes.selectionStart!)).length;
            routes.value = value;
            routes.setSelectionRange(caret, caret);
        };
    }
    root.oninput = update;
    for (const stripe of stripes) {
        stripe.onclick = () => {
            input('rail-band').value = stripe.value;
            update();
        };
    }
    field('way-add').onclick = () => {
        if (current.kind !== 'wayfinding' || current.rows.length === rows.length) return;
        const row: WayRow = { arrow: '→', type: 'trains', routes: '', text: 'Downtown', accessible: false };
        load({ ...current, rows: [...current.rows, row] });
        edit(current);
        rows[current.rows.length - 1].text.select();
    };
    rows.forEach(({ remove }, i) => {
        remove.onclick = () => {
            if (current.kind !== 'wayfinding' || current.rows.length === 1) return;
            load({ ...current, rows: current.rows.filter((_, index) => index !== i) });
            edit(current);
            rows[Math.min(i, current.rows.length - 1)].text.focus();
        };
    });
    return load;
}
