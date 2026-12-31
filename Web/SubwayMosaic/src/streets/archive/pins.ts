import { overlaps, project, screen, type Box, type Frame, type Point } from './geography.ts';
import type { City, Place } from './places.ts';

interface Group extends Point { members: Place[] }

function groupPins(city: City, visible: Place[], frame: Frame) {
    const groups: Group[] = [];
    for (const place of visible) {
        const { x, y } = screen(project(city, place), frame);
        const group = groups.find(other => Math.hypot(x - other.x, y - other.y) < 36);
        if (group) group.members.push(place);
        else groups.push({ x, y, members: [place] });
    }
    return groups;
}

function badge(place: Place) {
    const { design } = place.photos[0];
    if (design.city === 'sf') return 'enamel';
    const plate = 'first' in design ? design.first : design;
    if (plate.era === 'humpback') return 'navy';
    if (plate.era === 'borough') return plate.borough;
    return plate.district ? 'district' : 'green';
}

function signPosition(point: Point, width: number, frame: Frame, boxes: Box[]) {
    const { x, y } = point;
    // Prefer labels above their pins. Reserve every pin's tap target before
    // adding labels so a long name can never cover a neighboring button.
    const options = [
        { side: 'above', x: x - width / 2, y: y - 51 },
        { side: 'below', x: x - width / 2, y: y + 20 },
        { side: 'right', x: x + 20, y: y - 15 },
        { side: 'left', x: x - width - 20, y: y - 15 },
    ];
    for (const position of options) {
        const box = { ...position, width, height: 31 };
        if (box.x < 2 || box.x + width > frame.width - 2 || box.y < 4 || box.y + 31 > frame.height - 4) continue;
        if (!boxes.some(other => overlaps(other, box))) {
            boxes.push(box);
            return position.side;
        }
    }
}

export function mapPins(root: HTMLElement, pick: (members: Place[]) => void) {
    const buttons = new Map<Place, HTMLButtonElement>();
    function buttonFor(place: Place) {
        let button = buttons.get(place);
        if (!button) {
            button = document.createElement('button');
            button.type = 'button';
            button.className = 'street-pin';
            button.dataset.blade = badge(place);
            button.append(document.createElement('span'), ' ', document.createElement('b'));
            buttons.set(place, button);
            root.append(button);
        }
        return button;
    }
    return function layout(
        city: City, visible: Place[], selected: Place | undefined, frame: Frame, ctx: CanvasRenderingContext2D,
    ) {
        const ordered = selected ? [selected, ...visible.filter(p => p !== selected)] : visible;
        const groups = groupPins(city, ordered, frame).filter(({ x, y }) => x > 0 && y > 0 && x < frame.width && y < frame.height);
        const active = groups.find(group => selected && group.members.includes(selected));
        const boxes: Box[] = groups.map(({ x, y }) => ({ x: x - 18, y: y - 18, width: 36, height: 36 }));
        boxes.push({ x: 0, y: 0, width: 64, height: 140 }, { x: 0, y: frame.height - 32, width: frame.width, height: 32 });
        for (const [place, button] of buttons) button.hidden = !groups.some(group => group.members[0] === place);
        ctx.font = 'bold 13px Helvetica, Arial, sans-serif';
        for (const group of groups) {
            const { x, y, members } = group;
            const place = members[0];
            const clustered = members.length > 1;
            const button = buttonFor(place);
            button.style.left = Math.round(x) + 'px';
            button.style.top = Math.round(y) + 'px';
            button.setAttribute('aria-pressed', String(active === group));
            button.ariaLabel = clustered ? place.name + ' · ' + members.length + ' corners, zoom in' : place.name;
            button.onclick = () => pick(members);
            const [first, second] = place.name.split(/ & | near /);
            const name = active === group && selected ? selected.name : clustered ? '' :
                visible.some(p => p !== place && p.name.startsWith(first + ' & ')) ? second : first;
            const label = button.firstElementChild as HTMLElement;
            const width = Math.ceil(ctx.measureText(name).width) + 28;
            const side = name && signPosition(group, width, frame, boxes);
            label.hidden = !side;
            label.textContent = name;
            label.dataset.side = side ?? '';
            button.lastElementChild!.textContent = clustered ? String(members.length) : '';
        }
        return boxes;
    };
}
