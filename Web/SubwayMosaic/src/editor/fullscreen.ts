import { byId } from '../rendering/painting.ts';
import { dimensions } from '../rendering/size.ts';

const root = document.documentElement;
const panel = byId('editor-panel');
const enter = byId('fullscreen');
const exit = byId('exit-fullscreen');
const collapse = byId('collapse');
const wall = byId('wall');
const ambient = byId<HTMLCanvasElement>('ambient');

export function fullscreenFrame(width: number) {
    if (!root.classList.contains('immersive') || !wall.clientHeight || !wall.clientWidth) return;
    return { exact: dimensions({ width: wall.clientWidth, height: wall.clientHeight }, width) };
}

// Continue the colors at the foot of the wall behind the floating editor.
// Sampling only the lower edge keeps lettering out of the blurred backdrop.
export function shadePanel(sign: HTMLCanvasElement) {
    if (!root.classList.contains('immersive')) return;
    const ctx = ambient.getContext('2d');
    ctx?.drawImage(sign, 0, sign.height * 0.9, sign.width, sign.height * 0.1, 0, 0, ambient.width, ambient.height);
}

export function setupFullscreen(reframe: () => void) {
    const viewport = window.visualViewport;
    let scroll = 0;

    function expand(open: boolean) {
        panel.hidden = !open;
        collapse.setAttribute('aria-expanded', String(open));
        const label = open ? 'Hide controls' : 'Show controls';
        collapse.title = label;
        collapse.setAttribute('aria-label', label);
        collapse.querySelector('span')!.textContent = label;
    }
    collapse.onclick = () => expand(!!panel.hidden);

    function fitKeyboard() {
        if (!viewport || viewport.scale !== 1) return;
        root.style.setProperty('--screen-height', viewport.height + 'px');
        root.style.setProperty('--screen-top', viewport.offsetTop + 'px');
    }

    const fields = byId('fields');
    const context = byId('wall-context');
    const observer = new ResizeObserver(() => {
        reframe();
        // A software keyboard can shrink the panel after the browser has
        // already scrolled the input into its original position.
        const field = document.activeElement;
        if (!field || !fields.contains(field)) return;
        const input = field.getBoundingClientRect();
        const box = fields.getBoundingClientRect();
        if (input.top < box.top || input.bottom > box.bottom) {
            fields.scrollTop += input.top - box.top - Math.max(0, (box.height - input.height) / 2);
        }
    });

    function leave() {
        observer.disconnect();
        viewport?.removeEventListener('resize', fitKeyboard);
        viewport?.removeEventListener('scroll', fitKeyboard);
        root.style.removeProperty('--screen-height');
        root.style.removeProperty('--screen-top');
        root.classList.remove('immersive');
        byId('preview').before(context);
        expand(true);
        window.scrollTo(0, scroll);
        enter.focus({ preventScroll: true });
        reframe();
    }

    enter.onclick = () => {
        scroll = window.scrollY;
        root.classList.add('immersive');
        // Keep the artwork clear. Its station shortcuts travel with the
        // wall tools while the floating editor is in use.
        byId('wall-details').prepend(context);
        expand(window.innerHeight > 500);
        fitKeyboard();
        viewport?.addEventListener('resize', fitKeyboard);
        viewport?.addEventListener('scroll', fitKeyboard);
        observer.observe(wall);
        exit.focus({ preventScroll: true });
    };
    exit.onclick = leave;
    document.addEventListener('keydown', event => {
        if (event.key === 'Escape' && root.classList.contains('immersive') && !document.querySelector('dialog[open], :popover-open')) {
            leave();
        }
    });
}
