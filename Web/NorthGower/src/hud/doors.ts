import type { Car } from '../drive/car.ts';
import { doorAction } from '../drive/doors.ts';

const labels = {
    open: 'Open doors',
    close: 'Close doors',
    locked: 'Stop to open',
};

export function doorButton(onPress: () => void) {
    const button = document.querySelector<HTMLButtonElement>('#doors')!;
    const label = button.querySelector('span')!;
    const help = document.querySelector<HTMLElement>('#door-help')!;
    const touch = document.querySelector<HTMLElement>('#door-touch')!;
    button.addEventListener('click', onPress);
    let last: ReturnType<typeof doorAction>;
    return (car: Car) => {
        const action = doorAction(car);
        if (action === last) return;
        last = action;
        button.hidden = help.hidden = touch.hidden = !action;
        if (!action) return;
        button.disabled = action === 'locked';
        button.dataset.action = action;
        label.textContent = labels[action];
        button.title = action === 'locked' ? 'Stop to open the right doors' : labels[action] + ' on the right (O)';
        button.setAttribute('aria-label', labels[action] + (action === 'locked' ? ' right doors' : ' on the right'));
    };
}
