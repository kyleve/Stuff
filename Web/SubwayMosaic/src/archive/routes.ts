import { routeGroups } from '../signs/signs.ts';
import { disc } from './bullets.ts';
import { stops } from './index.ts';

const served = new Set(stops.flatMap(stop => stop.routes));
const routes = routeGroups.flatMap(([group]) => [...group]).filter(key => served.has(key));

export function routePicker(root: HTMLElement, change: (route: string) => void) {
    const choices = new Map<string, HTMLInputElement>();
    const strip = document.createElement('div');
    const all = document.createTextNode('All routes');
    strip.className = 'route-strip';
    for (const key of ['', ...routes]) {
        const label = document.createElement('label');
        const radio = document.createElement('input');
        radio.type = 'radio';
        radio.name = root.id;
        radio.value = key;
        radio.checked = !key;
        radio.setAttribute('aria-label', key ? 'Route ' + key : 'All routes');
        radio.onchange = () => {
            reveal(label);
            change(key);
        };
        choices.set(key, radio);
        label.append(radio, key ? disc(key) : all);
        strip.append(label);
    }
    root.replaceChildren(strip);

    function reveal(label: HTMLElement) {
        // Keep the selected route clear of the pinned All routes button.
        const edge = strip.firstElementChild!.clientWidth;
        if (!label.previousSibling) strip.scrollLeft = 0;
        else if (label.offsetLeft < strip.scrollLeft + edge ||
            label.offsetLeft + label.clientWidth > strip.scrollLeft + strip.clientWidth) {
            strip.scrollLeft = label.offsetLeft - (strip.clientWidth + edge - label.clientWidth) / 2;
        }
    }

    return {
        set historical(past: boolean) {
            const label = past ? 'Today’s routes' : 'All routes';
            all.data = label;
            choices.get('')!.ariaLabel = label;
        },
        showRoutes(available: Set<string>) {
            root.hidden = available.size === 0;
            for (const [key, input] of choices) input.parentElement!.hidden = !!key && !available.has(key);
            if (this.value && !available.has(this.value)) this.value = '';
        },
        get value() {
            return strip.querySelector<HTMLInputElement>('input:checked')!.value;
        },
        set value(key: string) {
            const input = choices.get(key)!;
            input.checked = true;
            reveal(input.parentElement!);
        },
    };
}
