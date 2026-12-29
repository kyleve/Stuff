import { routeColor } from '../signs/signs.ts';

// Use slightly darker green and orange behind small white type. The
// tracks themselves keep the MTA colors used in the artwork.
export function disc(route: string) {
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
