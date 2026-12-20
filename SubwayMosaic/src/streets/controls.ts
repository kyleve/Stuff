import { byId } from '../rendering/painting.ts';
import type { StreetSign } from './street.ts';

export function setupStreetControls(edit: (design: StreetSign) => void) {
    const name = byId<HTMLInputElement>('street-name');
    const block = byId<HTMLInputElement>('street-block');
    const arrow = byId<HTMLSelectElement>('street-arrow');
    let draft: StreetSign;
    function change() {
        arrow.disabled = !block.value;
        edit({ ...draft, name: name.value, block: block.value, arrow: arrow.value === 'left' ? 'left' : 'right' });
    }
    name.oninput = block.oninput = arrow.onchange = change;
    return (design: StreetSign) => {
        draft = design;
        name.value = design.name;
        block.value = design.block;
        arrow.value = design.arrow;
        change();
    };
}
