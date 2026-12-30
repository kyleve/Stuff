import { byId } from '../rendering/painting.ts';
import { showPercentage } from '../editor/percentage.ts';
import { streets, type Era, type StreetSign } from './street.ts';

export function setupStreetControls(edit: (design: StreetSign) => void) {
    const era = byId<HTMLSelectElement>('street-era');
    const name = byId<HTMLInputElement>('street-name');
    const block = byId<HTMLInputElement>('street-block');
    const arrow = byId<HTMLSelectElement>('street-arrow');
    const wear = byId<HTMLInputElement>('street-wear');
    const photo = document.querySelector<HTMLAnchorElement>('.street-note a')!;
    function change() {
        const style = era.value as Era;
        const blue = style === 'blue';
        block.disabled = block.parentElement!.hidden = arrow.parentElement!.hidden = blue;
        arrow.disabled = blue || !block.value;
        const example = streets.find(entry => entry.design.era === style)!;
        photo.href = example.source;
        photo.textContent = style === 'embossed' ? 'Scott at O’Farrell ↗'
            : blue ? 'Coso at Montezuma ↗' : 'Photo guide ↗';
        byId('street-hint').textContent = blue ? 'Include the street type, as in Coso Ave.'
            : 'Clear the block number to remove the upper plate.';
        showPercentage(wear);
        edit({
            kind: 'street', era: style, name: name.value, block: block.value,
            arrow: arrow.value === 'left' ? 'left' : 'right', wear: Number(wear.value) / 100,
        });
    }
    name.oninput = block.oninput = wear.oninput = era.onchange = arrow.onchange = change;
    return (design: StreetSign) => {
        era.value = design.era;
        name.value = design.name;
        block.value = design.block;
        arrow.value = design.arrow;
        wear.value = String(Math.round(design.wear * 100));
        change();
    };
}
