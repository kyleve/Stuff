import type { MosaicLook } from '../mosaic/design.ts';
import { byId } from '../rendering/painting.ts';
import { renderExample, type DesignFamily, type Rendering } from '../signs/agencies.ts';
import type { Artwork } from '../signs/signs.ts';
import type { Entry } from './catalog.ts';

interface Library {
    load: (design: Artwork, entry: Entry) => void;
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
    let dispose: (() => void) | undefined;
    let visit = 0;

    const actions: LibraryActions = {
        load(design, entry) {
            dialog.close();
            editor.load(design, entry);
        },
        render: design => renderExample(design, mode.value as Rendering, editor.rendering().look),
    };

    async function show(view: 'designs' | 'map') {
        const button = view === 'designs' ? designs : map;
        if (dispose && button.getAttribute('aria-pressed') === 'true') return;
        const request = ++visit;
        dispose?.();
        dispose = undefined;
        designs.setAttribute('aria-pressed', String(view === 'designs'));
        map.setAttribute('aria-pressed', String(view === 'map'));
        note.textContent = view === 'designs' ? 'Loading designs…' : 'Loading map…';
        if (!dialog.open) {
            mode.value = editor.rendering().mode;
            dialog.showModal();
        }
        try {
            if (view === 'designs') {
                const { setupGallery } = await import('./gallery.ts');
                if (!dialog.open || request !== visit) return;
                gallery ??= setupGallery(actions, editor.currentName);
                dispose = gallery.hide;
                gallery.show(editor.currentFamily());
            } else {
                const { setupArchive } = await import('../archive/browser.ts');
                if (!dialog.open || request !== visit) return;
                byId('library-title').textContent = 'Station library';
                archive ??= setupArchive(actions);
                archive.show();
                dispose = archive.hide;
            }
            note.textContent = '';
        } catch {
            if (!dialog.open || request !== visit) return;
            byId('archive').hidden = true;
            dispose?.();
            dispose = undefined;
            note.textContent = 'Couldn’t load the ' + view + '. Check your connection and try again.';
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
}
