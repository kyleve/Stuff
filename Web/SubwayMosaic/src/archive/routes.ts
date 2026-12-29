import { routeColor, routeGroups } from '../signs/signs.ts';
import { stops } from './index.ts';

const service = new Set(stops.flatMap(stop => stop.routes));
const routes = routeGroups.flatMap(([group]) => [...group].filter(key => service.has(key)));

// Use slightly darker green and orange behind small white type. The
// tracks themselves keep the MTA colors used in the artwork.
function disc(route: string) {
    const dot = document.createElement('b');
    dot.className = 'route-disc';
    dot.textContent = route;
    dot.style.background = 'BDFM'.includes(route) ? '#be4700' : '456'.includes(route) ? '#007840' : routeColor(route);
    if ('GNQRWLS'.includes(route)) dot.style.color = '#0c0c0c';
    return dot;
}

export function bullets(keys: string[]) {
    const group = document.createElement('span');
    group.className = 'route-bullets';
    group.append(...keys.map(disc));
    return group;
}

export function routePicker(root: HTMLElement, change: (route: string) => void) {
    const choices = new Map<string, HTMLInputElement>();
    const strip = document.createElement('div');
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
        label.append(radio, key ? disc(key) : 'All routes');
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
