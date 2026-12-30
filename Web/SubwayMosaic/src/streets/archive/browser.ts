import { byId } from '../../rendering/painting.ts';
import { familyFor } from '../../signs/agencies.ts';
import type { LibraryActions } from '../../editor/library.ts';
import { streetMap } from './map.ts';
import { setupPhotographs } from './photographs.ts';
import { observation, type City, type Photo, type Place } from './places.ts';
import { findPlaces } from './search.ts';

export function setupStreetArchive(actions: LibraryActions) {
    const root = byId('street-archive');
    const cityButtons = root.querySelectorAll<HTMLButtonElement>('[data-map-city]');
    const details = byId('street-details');
    const detailsToggle = byId('street-details-toggle');
    const list = byId('corner-list');
    const listToggle = byId('street-list-toggle');
    const query = byId<HTMLInputElement>('street-query');
    const results = byId('corner-results');
    const previous = byId('corner-prev'), next = byId('corner-next');
    const former = byId('corner-former');
    const clear = byId('corner-clear');
    const photographs = setupPhotographs(photo => {
        actions.load(actions.render(photo.design), { family: familyFor(photo.design), photo });
    });
    const map = streetMap(place => pick(place, 'keep'));
    let city: City, matches: Place[], current: Place | undefined;

    function showList(open: boolean) {
        list.hidden = !open;
        listToggle.setAttribute('aria-expanded', String(open));
        if (open) list.scrollTop = 0;
    }

    function showDetails(open: boolean) {
        details.hidden = !open;
        detailsToggle.setAttribute('aria-expanded', String(open));
    }

    function showPlace(place: Place | undefined, action: 'fit' | 'focus' | 'keep', photo?: Photo) {
        current = place;
        map.update(matches, place, action);
        showDetails(!!place);
        detailsToggle.hidden = !place;
        if (!place) {
            photographs.clear();
            return;
        }
        byId('corner-area').textContent = place.neighborhood;
        byId('corner-name').textContent = place.name;
        former.hidden = !place.formerName;
        former.textContent = place.formerName ? 'Formerly ' + place.formerName : '';
        previous.hidden = next.hidden = matches.length < 2;
        for (const [i, button] of [...results.children].entries()) {
            button.setAttribute('aria-current', String(matches[i] === place));
        }
        photographs.show(place, photo, action === 'fit' && !!query.value);
        details.scrollTop = 0;
    }

    function pick(place: Place, action: 'focus' | 'keep') {
        showList(false);
        showPlace(place, action);
    }

    function filter(start?: ReturnType<typeof observation>) {
        matches = findPlaces(city, query.value);
        byId('corner-count').textContent = String(matches.length);
        const count = matches.length === 1 ? '1 location' : matches.length + ' locations';
        byId('corner-count-label').textContent = count;
        clear.hidden = !query.value;
        results.replaceChildren(...matches.map(place => {
            const button = document.createElement('button');
            const name = document.createElement('strong'), area = document.createElement('span');
            name.textContent = place.name;
            area.textContent = [place.neighborhood, place.formerName, place.photos.map(photo => photo.date).join(' / ')].filter(Boolean).join(' · ');
            button.append(name, area);
            button.onclick = () => {
                pick(place, 'focus');
                byId('street-plot').focus({ preventScroll: true });
            };
            return button;
        }));
        if (!matches.length) results.textContent = 'No matching locations in this collection.';
        const place = start?.place ?? (current && matches.includes(current) ? current : matches[0]);
        showPlace(place, 'fit', start?.photo);
    }

    function open(nextCity: City, id?: string) {
        city = nextCity;
        root.dataset.city = city;
        current = undefined;
        for (const button of cityButtons) button.setAttribute('aria-pressed', String(button.dataset.mapCity === city));
        query.value = '';
        showList(false);
        map.show(city);
        filter(id ? observation(city, id) : undefined);
    }

    function step(direction: number) {
        if (!current) return;
        pick(matches[(matches.indexOf(current) + direction + matches.length) % matches.length], 'focus');
    }
    previous.onclick = () => step(-1);
    next.onclick = () => step(1);
    for (const button of cityButtons) button.onclick = () => {
        const target = button.dataset.mapCity as City;
        if (target !== city) open(target);
    };
    detailsToggle.onclick = () => showDetails(!!details.hidden);
    listToggle.onclick = () => showList(!!list.hidden);
    function dismissList(event: Event) {
        if (!list.hidden && event.target instanceof Element && !event.target.closest('.street-bar, #corner-list')) showList(false);
    }
    root.onpointerdown = dismissList;
    root.addEventListener('focusin', dismissList);
    root.onkeydown = event => {
        if (event.key === 'Escape' && !list.hidden && !byId<HTMLDialogElement>('photo-viewer').open) {
            event.preventDefault();
            showList(false);
            listToggle.focus();
        }
    };
    query.oninput = () => {
        filter();
        showList(!!query.value);
    };
    query.onkeydown = event => {
        if (event.key === 'ArrowDown') {
            event.preventDefault();
            showList(true);
            results.querySelector('button')?.focus();
        }
        if (event.key === 'Enter') results.querySelector<HTMLButtonElement>('button[aria-current="true"]')?.click();
    };
    clear.onclick = () => {
        query.value = '';
        filter();
        showList(false);
        query.focus();
    };

    return {
        show(nextCity: City, id?: string) {
            root.hidden = false;
            open(nextCity, id);
        },
        hide: () => {
            map.hide();
            photographs.clear();
            root.hidden = true;
        },
    };
}
