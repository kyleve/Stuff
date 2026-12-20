import { bayExample, bayFamily, bayStyle, bayStyles, scenes } from './agencies.ts';
import { isLightboxCamera, lightboxCameras, type BaySign } from './bay-art.ts';
import { fieldsFor } from './bay-links.ts';
import { byId, draw, raster } from './painting.ts';

export function visibleBay(draft: BaySign): BaySign {
    const fields = fieldsFor(bayStyle(draft.style), draft.option);
    return { ...draft, line: fields.line.title ? draft.line : '', detail: fields.detail.title ? draft.detail : '' };
}

export function setupBayControls(edit: (sign: BaySign) => void, openScene: (id: string) => void) {
    const variant = byId<HTMLSelectElement>('bay-style');
    const view = byId<HTMLSelectElement>('bay-view');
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
        byId('bay-amount').textContent = wear.value + '%';
        edit(current);
    }

    function populate(sign: BaySign) {
        current = sign;
        const style = bayStyle(sign.style);
        const rail = style.family === 'lrv';
        const scene = bayFamily(sign) === 'scenes';
        byId('bay-controls').classList.toggle('led', sign.view === 'led');
        const choices = scene ? scenes : bayStyles.filter(candidate => candidate.family === style.family);
        variant.previousElementSibling!.textContent = scene ? 'Scene' : 'Sign style';
        variant.parentElement!.hidden = choices.length < 2 || rail;
        variant.replaceChildren(...choices.map(choice => new Option(choice.title, choice.id)));
        variant.value = sign.style;
        view.parentElement!.hidden = sign.style !== 'bart-lightbox';
        view.previousElementSibling!.textContent = scene ? 'Camera' : 'View';
        const cameras = scene ? lightboxCameras : { front: 'Front', '3d': '3D close-up' };
        view.replaceChildren(...Object.entries(cameras).map(([value, title]) => new Option(title, value)));
        view.value = sign.view ?? 'front';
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
                    void raster(sample, 480, true, 'wide').then(image => {
                        if (image) draw(button.querySelector('canvas')!, image);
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
        if (bayFamily(current) === 'scenes') {
            openScene(id);
            return;
        }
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
    view.onchange = () => {
        const camera = view.value;
        current = { ...current, view: camera === '3d' || isLightboxCamera(camera) ? camera : undefined };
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
    return { start, restore: populate };
}
