import { bayExample, bayStyle, bayStyles } from '../signs/agencies.ts';
import type { BaySign } from '../signs/bay/bay-art.ts';
import { fieldsFor } from '../signs/bay/bay-links.ts';
import { byId, drawSample } from '../rendering/painting.ts';
import { showPercentage } from './percentage.ts';

export function visibleBay(draft: BaySign): BaySign {
    const fields = fieldsFor(bayStyle(draft.style), draft.option);
    return { ...draft, line: fields.line.title ? draft.line : '', detail: fields.detail.title ? draft.detail : '' };
}

export function setupBayControls(edit: (sign: BaySign) => void) {
    const variant = byId<HTMLSelectElement>('bay-style');
    const option = byId<HTMLSelectElement>('bay-option');
    const keys = ['name', 'line', 'detail'] as const;
    const inputs = {
        name: byId<HTMLInputElement>('bay-name'),
        line: byId<HTMLInputElement>('bay-line'),
        detail: byId<HTMLInputElement>('bay-detail'),
    };
    const wear = byId<HTMLInputElement>('bay-wear');
    const vehicles = byId('vehicles').querySelectorAll<HTMLButtonElement>('button');
    let current: BaySign;
    let lineName = '';
    let carNumber = '';
    let sampled = false;

    function update() {
        const style = bayStyle(current.style);
        const fields = fieldsFor(style, current.option);
        for (const key of keys) {
            const field = inputs[key];
            const { title, limit } = fields[key];
            field.parentElement!.hidden = !title;
            field.previousElementSibling!.textContent = title ?? '';
            if (title) field.maxLength = limit;
        }
        inputs.name.setAttribute('aria-invalid', String(!current.name.trim()));
        showPercentage(wear);
        edit(current);
    }

    function populate(sign: BaySign) {
        current = sign;
        const style = bayStyle(sign.style);
        const rail = style.family === 'lrv';
        byId('bay-controls').classList.toggle('led', style.id === 'bart-arrival');
        const choices = bayStyles.filter(candidate => candidate.family === style.family);
        variant.parentElement!.hidden = choices.length < 2 || rail;
        variant.replaceChildren(...choices.map(choice => new Option(choice.title, choice.id)));
        variant.value = sign.style;
        option.parentElement!.hidden = !style.options;
        option.previousElementSibling!.textContent = style.optionLabel ?? '';
        option.replaceChildren(...(style.options ?? []).map(value => new Option(value)));
        option.value = sign.option;
        byId('vehicles').hidden = !rail;
        if (rail) {
            for (const button of vehicles) {
                const id = button.dataset.vehicle!;
                button.setAttribute('aria-pressed', String(sign.style === id));
                if (!sampled) {
                    const sample = bayExample(bayStyle(id));
                    void drawSample(button.querySelector('canvas')!, {
                        design: sample, width: 480, wall: true, preview: 'wide',
                    });
                }
            }
            sampled = true;
        }
        wear.value = String(Math.round(sign.wear * 100));
        for (const key of keys) inputs[key].value = sign[key];
        update();
    }

    function changeStyle(id: string) {
        if (id === current.style) return;
        const style = bayStyle(id);
        const next = bayExample(style);
        next.wear = current.wear;
        if (style.family === 'lrv') {
            // Siemens uses the space above the destination for a car number.
            // Remember the route name independently when trying the other cars.
            if (current.style === 'siemens') carNumber = current.detail;
            else lineName = current.detail;
            next.detail = id === 'siemens' ? carNumber : lineName;
            next.line = current.line;
            next.name = current.name;
        } else {
            const previous = bayStyle(current.style);
            if (style.examples.some(example => example.name === current.name)
                || !previous.examples.some(example => example.name === current.name)) next.name = current.name;
            if (style.options?.includes(current.option)) next.option = current.option;
        }
        populate(next);
    }

    for (const button of vehicles) button.onclick = () => changeStyle(button.dataset.vehicle!);
    variant.onchange = () => changeStyle(variant.value);
    for (const key of keys) inputs[key].oninput = () => {
        current = { ...current, [key]: inputs[key].value };
        update();
    };
    option.onchange = () => {
        current = { ...current, option: option.value };
        update();
    };
    wear.oninput = () => {
        current = { ...current, wear: wear.valueAsNumber / 100 };
        update();
    };
    function start(sign: BaySign) {
        if (bayStyle(sign.style).family === 'lrv') {
            const routes = bayStyles.filter(style => style.family === 'lrv' && style.id !== 'siemens');
            lineName = routes.flatMap(style => style.examples).find(example =>
                example.line === sign.line && example.detail)?.detail ?? '';
            carNumber = bayExample(bayStyle('siemens')).detail;
        }
        populate(sign);
    }
    // Resetting a vehicle also resets the hidden name or number used
    // by the other fleets. Keep both available for Undo reset.
    function rememberVehicle() {
        const previous = { lineName, carNumber };
        return () => {
            lineName = previous.lineName;
            carNumber = previous.carNumber;
        };
    }
    return { start, restore: populate, rememberVehicle };
}
