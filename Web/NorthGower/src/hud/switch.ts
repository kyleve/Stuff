import { canFollowTracks } from '../car/vehicles.ts';
import type { Car } from '../drive/car.ts';
import { nextSwitch } from '../rail/journey.ts';

const arms = {
    Left: 'M24 38V31C24 21 12 22 6 9M4 17L6 8L15 10',
    Straight: 'M24 38V5M17 12L24 5L31 12',
    Right: 'M24 38V31C24 21 36 22 42 9M44 17L42 8L33 10',
    End: 'M24 38V10M11 10H37',
};

function direction(turn: number) {
    return Math.abs(turn) < 0.55 ? 'Straight' : turn < 0 ? 'Left' : 'Right';
}

export function switchIndicator() {
    const panel = document.querySelector<HTMLButtonElement>('#switch')!;
    const paths = panel.querySelectorAll('path');
    const branch = panel.querySelector('#branch')!;
    const turn = panel.querySelector('#turn')!;
    const remaining = panel.querySelector('#remaining')!;
    const button = document.querySelector<HTMLButtonElement>('#rail-mode')!;
    const state = document.querySelector('#rail-state')!;
    const trackControls = document.querySelectorAll<HTMLElement>('[data-tracks]');
    const steering = document.querySelectorAll<HTMLElement>('[data-steering]');
    const tip = document.querySelector('#steer-touch')!;
    const left = document.querySelector('#left')!;
    const right = document.querySelector('#right')!;
    let last: Car | undefined;
    let lastSelection: string | undefined;
    return (car: Car) => {
        const run = car.journey;
        if (car !== last) {
            last = car;
            lastSelection = undefined;
            panel.hidden = !run;
            for (const tip of trackControls) tip.hidden = !run;
            for (const tip of steering) tip.hidden = !!run;
            button.hidden = !canFollowTracks[car.vehicle];
            button.setAttribute('aria-pressed', String(!!run));
            state.textContent = run ? 'On' : 'Off';
            tip.textContent = run ? 'Tap a steering arrow or the junction sign to switch tracks before you arrive.' : 'Hold the arrows to steer.';
            left.setAttribute('aria-label', run ? 'Switch left' : 'Steer left');
            right.setAttribute('aria-label', run ? 'Switch right' : 'Steer right');
        }
        if (!run) return;
        const { exits, index, metres } = nextSwitch(run);
        const distance = Math.ceil(metres) + ' m';
        if (remaining.textContent !== distance) remaining.textContent = distance;
        const choice = exits[index];
        const label = choice ? direction(choice.turn) : 'End';
        const instruction = choice?.street ?? (run.backing ? 'Drive forward' : 'Hold to reverse');
        const selection = [choice?.line, run.backing, label, instruction].join('/');
        if (lastSelection === selection) return;
        lastSelection = selection;
        turn.textContent = (run.backing ? 'R · ' : '') + (choice ? label : 'End');
        branch.textContent = instruction;
        panel.disabled = !choice;
        panel.setAttribute('aria-label', choice ? 'Change track, ' + (run.backing ? 'reversing, ' : '') + label + ' to ' + choice.street
            : 'End of line, ' + instruction);
        paths.forEach((path, i) => {
            const exit = exits[i];
            path.setAttribute('d', i === paths.length - 1 ? arms[label] : exit ? arms[direction(exit.turn)] : '');
        });
    };
}
