import { rectangle } from '../../rendering/geometry.ts';
import { curbHeight, stoneBase, stoneTop } from './stone.ts';
import { brickCourse, disc, type Wall, type WallContext, type WallSubject } from './geometry.ts';
import { hospital, hospitalEdge } from './hospital.ts';
import { tunnelLip } from './bore.ts';
import { trackBays, trackDetails, trackFoot, trackOpening } from './trackside.ts';
import { churchPassage } from './church-passage.ts';
import { pennConduit, pennNumbers } from './penn.ts';
import { tubeRail } from './tubes.ts';
import { broadwayPipe } from './broadway-pipe.ts';
import { canalMezzanine } from './canal-mezzanine.ts';
import { canalPartition } from './canal-partition.ts';
import { captionBays } from './caption-bays.ts';
import { springGate } from './spring-gate.ts';
import { springConduit, springNeighbor, springPoster, vandamRepairs } from './spring-street.ts';
import { fortySixth } from './forty-sixth.ts';
import { broadwayExits, newtownPatch, newtownTraces, steppedBand } from './newtown.ts';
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
    // The bench has a fixed size even when a different name fills
    // the tablet. Leave a complete white course below any exit or motif.
    const seat = platform?.bench;
    const height = curbHeight(platform?.stone);
    const rise = platform?.stairs ? guardHeight : seat ? benchRise(!!platform.view) : 0;
    const clearance = rise ? rise + 1 - height : 2;
    const mezzanine = id === 'canalUptown' ? canalMezzanine(subject) : undefined;
    const curb = base?.kind === 'track' ? trackFoot(subject, base)
        : Math.max(stoneTop({ ...subject, bounds }, pitch, platform?.courses, clearance),
            bays?.curb ?? -Infinity, mezzanine?.curb ?? -Infinity);
    const paving = curb + height * pitch;
    const view = platform?.view && platformView(subject, paving, pitch, platform.view);
    const neighbor = id === 'springUptown' ? springNeighbor(subject, stripe.foot) : undefined;
    const furniture = view && platform?.stairs ? underpass(view, platform.stairs, height, sign.width)
        : seat && benchFrame(seat, sign.x + sign.width / 2, paving, pitch, view);
    const tracks = base?.kind === 'track' ? trackBays(subject, base, curb) : undefined;
    const foot = tracks?.mounts?.bottom ?? sign.y + sign.height;
    const limit = Math.max(bottom, foot + below * pitch, bays?.preview ?? bottom);
    const right = id === 'elmhurstHospital' ? hospitalEdge(subject) + 15 * pitch
        : Math.max(wallEnd, tracks?.mounts?.right ?? wallEnd);
    const partition = base?.kind === 'partition' ? canalPartition(subject, base) : undefined;
    const horizon = partition?.horizon ?? tracks?.horizon ?? view?.horizon;
    const left = margin('left'), end = margin('right');
    const close = { x: bounds.x - left, y, width: right - bounds.x + (left + end), height: limit - y };
    const room = { ...close, height: Math.max(limit, paving + pitch) - y };
    // The painted wall ends at the paving. Add a tile of breathing
    // room around each object that projects past it.
    let full = room;
    let far = right + end;
    const parts: ({ x: number; width: number; top?: number; bottom?: number } | undefined)[] =
        [furniture, tracks?.extent, neighbor, mezzanine, partition?.extent];
    for (const part of parts) {
        if (!part) continue;
        const x = Math.min(full.x, part.x - pitch);
        far = Math.max(far, part.x + part.width + pitch);
        const bottom = part.bottom ?? paving;
        const top = part.top === undefined ? full.y : Math.min(full.y, part.top - pitch);
        full = { x, y: top, width: far - x, height: Math.max(full.y + full.height, bottom + pitch) - top };
    }
    const area = !base || base.frame === 'caption' ? close : base.frame === 'wall' ? room : full;
    return {
        pitch, grid, area, horizon, tiledFace: tracks?.tiledFace, platform: base?.frame && full, tubeMask: tracks?.mask,
        replacement: bays?.replacement ?? exit?.replacement ?? tracks?.replacement,
        upperBrick: wall.aboveBand && {
            bond: wall.aboveBand.bond, course: brickCourse,
            bottom: stripe.top + (wall.step?.direction === 'down' ? pitch : 0) - (wall.aboveBand.gap ?? 0) * pitch,
        },
        mount: id === 'blue' ? newtownPatch : undefined,
        draw(context, face) {
            stripe.draw(face);
            // Additional captions are glazed squares over the setting bed.
            if (base?.kind === 'track' && base.detail) trackDetails[base.detail].wall(context, curb);
            bays?.draw(face, curb, tracks?.blocks);
            neighbor?.draw(context);
            if (view) mezzanine?.draw(context, view);
            partition?.recess(context);
            drawWall(id, context, stripe.top, horizon);
            if (platform?.church) churchPassage(context, curb, platform.church);
            if (partition) partition.draw(context);
            else if (tracks) tracks.draw(context, face);
            else stoneBase(context, pitch, curb, platform?.stone, view);
            if (id === 'springGate' && view) springGate(context, paving, view);
            if (wall.vault && view) bays?.mountToVault?.(context, view, wall.vault);
            panel?.draw(context);
            furniture?.draw(context);
        },
    };
}

function drawWall(id: IndWall, context: WallContext, top: number, horizon?: number) {
    const { sign, tile } = context;
    const wall = indWalls[id];
    const { pitch } = wall;
    if (id === 'broadwayPipe' || id === 'broadwayFrames') broadwayPipe(context, top);
    if (id === 'pennRed') pennConduit(context, top);
    // Ceiling fixtures sit in front of the tunnel lining.
    if (wall.base?.kind === 'track' && 'bore' in wall.base) tunnelLip(context, wall.base.bore);
    if ('fixture' in wall) tubeRail(context, pitch, !!wall.vault);
    if (wall.vault) vault(context, wall.vault, horizon);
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
    fortySixth[id]?.(context);
    if (id === 'grand54') newtownTraces(context);
    if (id === 'grandBench' || id === 'grandBroadway') broadwayExits(context, id);
    if (id === 'grandStep') steppedBand(context);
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
