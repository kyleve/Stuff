import { byId } from '../../rendering/painting.ts';
import { imageFor, licenses, type Photo, type Place } from './places.ts';

function photograph(photo: Photo, enlarge?: () => void, preview = false) {
    const template = byId<HTMLTemplateElement>('street-photo');
    const card = template.content.firstElementChild!.cloneNode(true) as HTMLElement;
    const frame = card.querySelector<HTMLElement>('.corner-image')!;
    const expand = frame.querySelector('button')!;
    if (enlarge) expand.onclick = enlarge;
    else expand.remove();
    // A fresh element keeps slow responses (including errors) attached
    // to the photograph that requested them when someone changes dates.
    const img = new Image();
    img.alt = photo.description;
    img.referrerPolicy = 'no-referrer';
    img.decoding = 'async';
    img.onload = () => frame.classList.add('loaded');
    img.onerror = () => {
        if (!card.isConnected) return;
        frame.classList.add('unavailable');
        frame.replaceChildren('Photo unavailable. Visit the source to see the original.');
    };
    function load() {
        img.src = imageFor(photo);
        frame.prepend(img);
    }
    // Typing “Chambers” briefly selects Cornelia on “C”. Keep the
    // matching pins and text live without fetching every passing photo.
    if (preview) window.setTimeout(() => { if (card.isConnected) load(); }, 200);
    else load();
    card.querySelector('.photographer')!.textContent = photo.credit;
    card.querySelector<HTMLAnchorElement>('.photo-source')!.href = photo.source;
    const license = card.querySelector<HTMLAnchorElement>('.photo-license')!;
    if ('license' in photo) {
        license.textContent = photo.license;
        license.href = licenses[photo.license];
    } else license.remove();
    card.querySelector('.photo-caption')!.textContent = photo.description;
    card.querySelector('.photo-note span')!.textContent = photo.reconstruction;
    return card;
}

export function setupPhotographs(copy: (photo: Photo) => void) {
    const viewer = byId<HTMLDialogElement>('photo-viewer');
    const photos = byId('viewer-photos');
    const current = byId('current-photo');
    const edit = byId('edit-photo');
    const dates = byId('corner-dates');
    const compare = byId('corner-compare');

    function expand(place: Place, items: Photo[]) {
        byId('viewer-title').textContent = place.name;
        photos.replaceChildren(...items.map(photo => {
            const item = document.createElement('section');
            const title = document.createElement('h3');
            title.textContent = photo.date;
            const choose = document.createElement('button');
            choose.className = 'primary';
            choose.textContent = 'Edit ' + photo.date + ' copy';
            choose.onclick = () => {
                viewer.close();
                copy(photo);
            };
            item.append(title, photograph(photo), choose);
            return item;
        }));
        viewer.showModal();
        viewer.scrollTop = 0;
    }
    viewer.onclose = () => { if (!viewer.open) photos.replaceChildren(); };

    let shown: Photo | undefined;
    function show(place: Place, photo?: Photo, preview = false) {
        if (shown && place.photos.includes(shown) && (!photo || photo === shown)) return;
        const multiple = place.photos.length > 1;
        compare.hidden = !multiple;
        compare.onclick = () => expand(place, place.photos);
        dates.replaceChildren(...place.photos.map(item => {
            if (!multiple) {
                const only = document.createElement('strong');
                only.textContent = item.date;
                return only;
            }
            const button = document.createElement('button');
            button.textContent = item.date;
            button.onclick = () => choose(item);
            return button;
        }));
        function choose(item: Photo, defer = false) {
            for (const [index, button] of [...dates.querySelectorAll('button')].entries()) {
                button.setAttribute('aria-pressed', String(item === place.photos[index]));
            }
            shown = item;
            current.replaceChildren(photograph(item, () => expand(place, [item]), defer));
            edit.onclick = () => copy(item);
        }
        choose(photo ?? place.photos[0], preview);
    }
    return {
        show,
        clear() {
            viewer.close();
            shown = undefined;
            current.replaceChildren();
            edit.onclick = compare.onclick = null;
        },
    };
}
