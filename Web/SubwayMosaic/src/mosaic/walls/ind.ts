import { rectangle } from '../../rendering/geometry.ts';
import { curbHeight, stoneBase, stoneTop } from './stone.ts';
import { disc, type Wall, type WallContext, type WallSubject } from './geometry.ts';
import { hospital, hospitalEdge } from './hospital.ts';
import { trackBays, trackDetails, trackFoot, trackOpening } from './trackside.ts';
import { pennConduit, pennNumbers, tubeRail } from './penn.ts';
import { broadwayPipe } from './broadway-pipe.ts';
import { captionBays } from './caption-bays.ts';
import { springGate } from './spring-gate.ts';
import { springConduit, springNeighbor, springPoster, vandamRepairs } from './spring-street.ts';
import { steinwayExit } from './steinway.ts';
import { directory } from './directory.ts';
import { benchFrame, benchRise } from './bench.ts';
import { guardHeight, underpass } from './underpass.ts';
import { platformView } from './perspective.ts';
import { vault } from './vault.ts';
import { stripeLayout } from './stripe.ts';
import { indWalls, type IndWall } from './ind-catalog.ts';

export function indWall(id: IndWall, subject: WallSubject): Wall {
    const { sign } = subject;
    const wall = indWalls[id];
    const { pitch, sides, below, grid, base } = wall;
    const platform = base?.kind === 'platform' ? base : undefined;
    const exit = id === 'steinwayRight' || id === 'steinwayLeft' ? steinwayExit(subject, id) : undefined;
    const panel = exit ?? (platform?.directory && directory(subject, platform.directory));
    const bounds = panel?.bounds ?? subject.bounds;
    const neighbor = id === 'springUptown' ? springNeighbor(subject) : undefined;
    const stripe = stripeLayout(wall, sign);
    const bays = captionBays(subject, wall.repeat, stripe.foot);
    // A stairway can be much closer to one end than the other.
    // Extra space belongs to that end, even if the exit is wider.
    const margin = (edge: 'left' | 'right') => Math.max(
        (typeof sides === 'number' ? sides : sides[edge]) * pitch, bays?.margin?.[edge] ?? 0,
    );
    const rail = 'fixture' in wall ? wall.fixture.height : 0;
    const headroom = Math.max(rail + pitch, (wall.above ?? 0) * pitch);
    const y = Math.min(stripe.highest, sign.y - headroom);
    const wallEnd = bounds.x + bounds.width;
    // Zero-margin exports must include the stripe and wall numbers
    // even when a single short caption replaces the name tablet.
    const minimum = 'badgeRow' in wall ? wall.badgeRow + 1 : id === 'elmhurstHospital' ? 3 : 0;
    const bottom = Math.max(bounds.y + bounds.height, stripe.lowest, sign.y + minimum * pitch) + pitch;
    const limit = Math.max(bottom, sign.y + sign.height + below * pitch, bays?.preview ?? bottom);
    const right = id === 'elmhurstHospital' ? hospitalEdge(subject) + 15 * pitch : wallEnd;
    // The bench has a fixed size even when a different name fills
    // the tablet. Leave a complete white course below any exit or motif.
    const seat = platform?.bench;
    const height = curbHeight(platform?.stone);
    const rise = platform?.stairs ? guardHeight : seat ? benchRise(!!platform.view) : 0;
    const clearance = rise ? rise + 1 - height : 2;
    const curb = base?.kind === 'track' ? trackFoot(subject)
        : Math.max(stoneTop({ ...subject, bounds }, pitch, platform?.courses, clearance), bays?.curb ?? -Infinity);
    const paving = curb + height * pitch;
    const view = platform?.view && platformView(subject, paving, pitch, platform.view);
    const furniture = view && platform?.stairs ? underpass(view, platform.stairs, height)
        : seat && benchFrame(seat, sign.x + sign.width / 2, paving, pitch, view);
    // A close-up keeps its caption framing on both axes. A taller
    // export can still reveal the full stairwell below the inscription.
    const frameBase = base && base.frame !== 'caption';
    const fit = frameBase && furniture;
    const left = margin('left'), end = margin('right');
    const x = fit ? Math.min(bounds.x - left, fit.x - pitch) : bounds.x - left;
    const width = fit ? Math.max(right + end, fit.x + fit.width + pitch) - x : right - bounds.x + (left + end);
    const floor = frameBase ? Math.max(limit, (furniture?.bottom ?? paving) + pitch) : limit;
    return {
        pitch, grid, area: { x, y, width, height: floor - y },
        replacement: bays?.replacement ?? exit?.replacement,
        upperBrick: wall.aboveBand && {
            bond: wall.aboveBand.bond,
            bottom: stripe.top + (wall.step?.direction === 'down' ? pitch : 0) - (wall.aboveBand.gap ?? 0) * pitch,
        },
        draw(context) {
            stripe.draw(context);
            // Additional captions are glazed squares over the setting bed.
            if (base?.kind === 'track' && base.detail) trackDetails[base.detail].wall(context);
            bays?.draw(context);
            neighbor?.draw(context);
            drawWall(id, context, stripe.top);
            if (base?.kind === 'track') trackBays(context, base, curb);
            else stoneBase(context, pitch, curb, platform?.stone, view);
            if (id === 'springGate' && view) springGate(context, paving, view);
            if (wall.vault) bays?.mountToVault?.(context, paving, wall.vault);
            panel?.draw(context);
            furniture?.draw(context);
        },
    };
}

function drawWall(id: IndWall, context: WallContext, top: number) {
    const { sign, tile } = context;
    const wall = indWalls[id];
    const { pitch } = wall;
    if (id === 'broadwayPipe' || id === 'broadwayFrames') broadwayPipe(context, top);
    if (id === 'pennRed') pennConduit(context, top);
    if ('fixture' in wall) tubeRail(context, pitch, !!wall.vault);
    if (wall.vault) vault(context, wall.vault);
    if (id === 'springRight') springPoster(context);
    if (id === 'springVandam') vandamRepairs(context);
    if (id === 'springCharlton') springConduit(context, top);
    if ('badge' in wall) pennNumbers(context, wall.badge, wall.badgeRow);
    if (id === 'seventh') {
        // The lower wall opens up three white courses below the plaque.
        const x = sign.x + sign.width / 2 - 4 * pitch;
        const top = sign.y + sign.height + 3 * pitch;
        const bottom = stoneTop(context, pitch);
        tile(rectangle(x, top, 8 * pitch, bottom - top), '#161518', -1);
        tile(rectangle(x, top, 8 * pitch, .3 * pitch), '#08080a');
    }
    if (id === 'inwoodBand') trackOpening(context, false);
    if (id === 'circle59' || id === 'orchid42') trackOpening(context, true);
    if (id === 'elmhurstHospital') hospital(context);
    if (id === 'flushingName') {
        // Two sets of mounting holes stay centered under the tablet,
        // even when the frame extends past the original 29 squares.
        const cx = sign.x + sign.width / 2;
        const bottom = sign.y + sign.height;
        for (const [x, y, radius] of [
            [-5.15, .55, .092], [-.23, .47, .09], [4.16, .46, .085],
            [-5.19, 3.27, .083], [-.15, 3.3, .096], [4.08, 3.29, .109],
            [-7.13, 2.34, .048], [6.18, 2.24, .047],
        ]) {
            const u = cx + x * pitch, v = bottom + y * pitch;
            tile(disc(u, v, radius * pitch), '#826e56', -.28, 'plaster');
            tile(disc(u, v - .016 * pitch, .69 * radius * pitch), '#241a18', -.96, 'plaster');
        }
    }
}
