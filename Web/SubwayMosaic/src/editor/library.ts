import type { MosaicLook } from '../mosaic/design.ts';
import { byId } from '../rendering/painting.ts';
import { isStreetFamily, renderExample, streetSystems, type DesignFamily, type Rendering } from '../signs/agencies.ts';
import type { Artwork } from '../signs/signs.ts';
import type { City, Photo } from '../streets/archive/places.ts';

interface Library {
    load: (design: Artwork, entry: { family: DesignFamily; stop?: string; photo?: Photo }) => void;
    currentFamily: () => DesignFamily;
    rendering: () => { mode: Rendering; look?: MosaicLook };
    currentName: () => string;
}

export interface LibraryActions {
    load: Library['load'];
    render: (design: Artwork) => Artwork;
}

export function setupLibrary(editor: Library) {
    const dialog = byId<HTMLDialogElement>('library');
    const designs = byId('designs-toggle');
    const map = byId('archive-toggle');
    const note = byId('library-note');
    const mode = byId<HTMLSelectElement>('library-view');
    let gallery: ReturnType<typeof import('./gallery.ts').setupGallery> | undefined;
    let archive: ReturnType<typeof import('../archive/browser.ts').setupArchive> | undefined;
    let streets: ReturnType<typeof import('../streets/archive/browser.ts').setupStreetArchive> | undefined;
    let mapCity: City | undefined;
    let dispose: (() => void) | undefined;
    let visit = 0;
    let galleryFamily: DesignFamily | undefined;

    const actions: LibraryActions = {
        load(design, entry) {
            // A map visit can skip the gallery or switch cities without
            // changing its filters. An old city would hide the copied source.
            const sameSearch = galleryFamily === editor.currentFamily()
                && (!entry.photo || gallery?.filter() === entry.family);
            galleryFamily = sameSearch ? entry.family : undefined;
            dialog.close();
            editor.load(design, entry);
        },
        render: design => renderExample(design, mode.value as Rendering, editor.rendering().look),
    };

    function showFamily(family: string) {
        mapCity = isStreetFamily(family) ? streetSystems[family] : undefined;
        byId('library-title').textContent = mapCity ? 'Street library' : 'Station library';
        byId('map-label').textContent = mapCity ? 'Street map' : 'NYC map';
        map.setAttribute('aria-controls', mapCity ? 'street-archive' : 'archive');
    }

    async function show(view: 'designs' | 'map', stop?: string) {
        const button = view === 'designs' ? designs : map;
        if (dialog.open && dispose && button.getAttribute('aria-pressed') === 'true') return;
        const request = ++visit;
        dispose?.();
        dispose = undefined;
        designs.setAttribute('aria-pressed', String(view === 'designs'));
        map.setAttribute('aria-pressed', String(view === 'map'));
        note.textContent = view === 'designs' ? 'Loading designs…' : 'Loading map…';
        if (!dialog.open) {
            showFamily(editor.currentFamily());
            mode.value = editor.rendering().mode;
            dialog.showModal();
        }
        try {
            if (view === 'designs') {
                const { setupGallery } = await import('./gallery.ts');
                if (!dialog.open || request !== visit) return;
                gallery ??= setupGallery(actions, editor.currentName, showFamily);
                note.textContent = '';
                dispose = gallery.hide;
                const family = editor.currentFamily();
                gallery.show(galleryFamily === family ? undefined : family);
                galleryFamily = family;
            } else if (mapCity) {
                const { setupStreetArchive } = await import('../streets/archive/browser.ts');
                if (!dialog.open || request !== visit) return;
                note.textContent = '';
                streets ??= setupStreetArchive(actions);
                dispose = streets.hide;
                streets.show(mapCity, streetMap.dataset.photo);
            } else {
                const { setupArchive } = await import('../archive/browser.ts');
                if (!dialog.open || request !== visit) return;
                note.textContent = '';
                byId('library-title').textContent = 'Station library';
                archive ??= setupArchive(actions);
                archive.show(stop);
                dispose = archive.hide;
            }
        } catch {
            if (!dialog.open || request !== visit) return;
            byId('archive').hidden = true;
            dispose?.();
            dispose = undefined;
            // WebKit can retain a failed module import until the next navigation.
            note.textContent = 'Couldn’t load the ' + view + '. Check your connection and try again. '
                + 'If that fails, save your work before reloading the page.';
        }
    }

    dialog.onclose = () => {
        if (dialog.open) return;
        visit++;
        dispose?.();
        dispose = undefined;
        gallery?.finish();
    };
    designs.onclick = byId('library-button').onclick = () => show('designs');
    map.onclick = () => show('map');
    const streetMap = byId('street-map');
    streetMap.onclick = () => show('map');
    const wallMap = byId('wall-map');
    wallMap.onclick = () => show('map', wallMap.dataset.stop);
}
