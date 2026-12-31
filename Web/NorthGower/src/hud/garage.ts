import { onboard, type Vehicle } from '../car/vehicles.ts';
import { choices, fleet } from './fleet.ts';

export function garage(canvas: HTMLCanvasElement, choose: (vehicle: Vehicle) => void) {
    const badge = document.querySelector<HTMLElement>('#vehicle')!;
    const symbol = document.querySelector<SVGElement>('#opel-badge')!;
    const route = document.querySelector<HTMLElement>('#route')!;
    const name = document.querySelector<HTMLElement>('#model')!;
    const number = document.querySelector<HTMLElement>('#number')!;
    const bellControls = document.querySelectorAll<HTMLElement>('#bell, #bell-help, #bell-touch');
    const buttons = choices.map(id => {
        const button = document.querySelector<HTMLButtonElement>('#select-' + id)!;
        button.addEventListener('click', () => choose(id));
        return { id, button };
    });

    return (vehicle: Vehicle) => {
        const spec = fleet[vehicle];
        for (const control of bellControls) control.hidden = onboard[vehicle] !== 'bell';
        for (const { id, button } of buttons) button.setAttribute('aria-pressed', String(id === vehicle));
        badge.setAttribute('aria-label', 'Change vehicle, ' + spec.description);
        symbol.toggleAttribute('hidden', vehicle !== 'opel');
        route.hidden = !spec.line;
        route.dataset.line = spec.line ?? '';
        route.textContent = spec.line;
        name.textContent = spec.name;
        number.textContent = spec.number;
        canvas.setAttribute('aria-label', 'Drive the ' + spec.description);
        document.title = 'North Gower · ' + spec.description;
    };
}
