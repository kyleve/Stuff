import { transmission, type Car } from '../drive/car.ts';
import { fleet } from './fleet.ts';

type Scale = (typeof fleet)[keyof typeof fleet]['gauge'];

function gauge(ctx: CanvasRenderingContext2D, reading: number, scale: Scale) {
    const train = scale !== 'rpm';
    const increment = scale === 'cable' ? 0.5 : 2.5;
    const mid = ctx.canvas.width / 2;
    const angle = (mark: number) => Math.PI * (0.748 + mark * 0.188);
    ctx.setTransform(1, 0, 0, 1, mid, mid);
    ctx.clearRect(-mid, -mid, mid * 2, mid * 2);
    const band = (start: number, end: number, width: number, color: string) => {
        ctx.strokeStyle = color;
        ctx.lineWidth = width;
        ctx.beginPath();
        ctx.arc(0, 0, mid - 17, angle(start), angle(end));
        ctx.stroke();
    };
    const mark = train ? reading / (increment * 5) : reading / 1000;
    band(0, 6, 5, '#ffffff64');
    band(6, 8, 8, '#fa4f3a');
    band(0, mark, 10, '#ff792e');
    ctx.font = '600 28px Barlow, sans-serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    for (let i = 0; i <= 40; i++) {
        const a = angle(i / 5);
        const x = Math.cos(a), y = Math.sin(a);
        const bold = i % 5 === 0;
        const inner = bold ? 194 : 210;
        ctx.strokeStyle = ctx.fillStyle = i >= 30 ? '#ff624f' : '#fff';
        ctx.lineWidth = bold ? 5 : 2.5;
        ctx.beginPath();
        ctx.moveTo(x * inner, y * inner);
        ctx.lineTo(x * 224, y * 224);
        ctx.stroke();
        if (bold && (!train || i % 10 === 0)) ctx.fillText(String(train ? i * increment : i / 5), x * 169, y * 169);
    }
    ctx.rotate(angle(mark));
    ctx.fillStyle = '#ff782e';
    ctx.beginPath();
    ctx.moveTo(134, 0);
    ctx.lineTo(253, 9);
    ctx.lineTo(253, -9);
    ctx.fill();
}

export function instruments() {
    const dial = document.querySelector<HTMLCanvasElement>('#dial')!.getContext('2d')!;
    const gear = document.querySelector('#gear')!;
    const speed = document.querySelector('#speed')!;
    let lastReading = -1;
    let lastScale: Scale | undefined;
    return (car: Car) => {
        const scale = fleet[car.vehicle].gauge;
        const train = scale !== 'rpm';
        const state = transmission(car.speed);
        const digits = String(Math.round(Math.abs(car.speed) * 3.6));
        const label = state.gear === 0 ? 'N' : state.gear === -1 ? 'R' : train ? 'F' : String(state.gear);
        if (digits !== speed.textContent) speed.textContent = digits;
        if (label !== gear.textContent) gear.textContent = label;
        const reading = train ? Number(digits) : Math.round(state.rpm / 20) * 20;
        if (lastReading !== reading || lastScale !== scale) gauge(dial, reading, scale);
        lastReading = reading;
        lastScale = scale;
    };
}
