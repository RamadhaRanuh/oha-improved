/**
 * Pure rules of the ward work (flag `wards`, behavior/wards): no game API, so typescript/tests/wards.test.js runs
 * the same source in Node. Positions are plain {x, y}; teams are 2 (Radiant) and 3 (Dire).
 */

export interface P {
    x: number;
    y: number;
}

export const RADIANT = 2;

/** A spot this far past the river diagonal (x + y = 0) is on one side's half; within it, the river. */
export const SIDE_MARGIN = 1500;
/** A spot this far past the diagonal on the enemy side is in the enemy third (deep). */
export const DEEP_MARGIN = 5000;

/** Observer spot weights. */
export const RECENT_TIME = 480; // s: a spot this team used this recently is down-weighted ...
export const RECENT_FACTOR = 0.15; // ... to this share
export const USED_FACTOR = 0.6; // a spot used earlier this game (not recently)
export const DIST_SCALE = 3000; // distance cost: weight / (1 + dist / DIST_SCALE)
export const PLAN_NEAR = 2500; // a spot within this of the push / defend target is on its approach ...
export const PLAN_BONUS = 3; // ... and weighs this much more
export const ROSHAN_NEAR = 2000;
export const ROSHAN_BONUS = 2;
export const ENEMY_HALF_FACTOR = 0.5; // a spot on the enemy half, not deep
export const DEEP_AHEAD_FACTOR = 0.6; // an enemy-third spot while ahead or pushing (0 otherwise)

/** Sentry stock. */
export const SENTRY_FROM = 8 * 60;
export const SENTRY_KEEP = 2;
export const SENTRY_MARGIN = 200;

export function Dist(a: P, b: P): number {
    const dx = a.x - b.x;
    const dy = a.y - b.y;
    return Math.sqrt(dx * dx + dy * dy);
}

/** Distance from p to the segment a-b. */
export function DistToSegment(p: P, a: P, b: P): number {
    const vx = b.x - a.x;
    const vy = b.y - a.y;
    const len2 = vx * vx + vy * vy;
    if (len2 < 1) return Dist(p, a);
    let t = ((p.x - a.x) * vx + (p.y - a.y) * vy) / len2;
    t = Math.max(0, Math.min(1, t));
    return Dist(p, { x: a.x + t * vx, y: a.y + t * vy });
}

/** How far a spot is into the enemy's half for `team` (negative: our half). */
export function EnemyDepth(p: P, team: number): number {
    const d = p.x + p.y; // Radiant's base is at negative x + y
    return team === RADIANT ? d : -d;
}

export type Side = "own" | "river" | "enemy" | "deep";

export function SideOf(p: P, team: number): Side {
    const d = EnemyDepth(p, team);
    if (d >= DEEP_MARGIN) return "deep";
    if (d >= SIDE_MARGIN) return "enemy";
    if (d <= -SIDE_MARGIN) return "own";
    return "river";
}

export interface SpotCtx {
    team: number;
    from: P; // the warding bot
    ahead: boolean; // ahead on the scoreboard, or a team push is running
    plan: P | null; // the push or defend target, if any
    roshan: P[]; // Roshan pits worth vision now (empty: none)
    now: number;
}

/** Situation value of an observer spot (before recency and distance). 0: not allowed now. */
export function SpotValue(p: P, c: SpotCtx): number {
    const side = SideOf(p, c.team);
    let v = 1;
    if (side === "deep") v = c.ahead ? DEEP_AHEAD_FACTOR : 0;
    else if (side === "enemy") v = ENEMY_HALF_FACTOR;
    if (v <= 0) return 0;
    if (c.plan !== null && Dist(p, c.plan) <= PLAN_NEAR) v *= PLAN_BONUS;
    for (const r of c.roshan) {
        if (Dist(p, r) <= ROSHAN_NEAR) {
            v *= ROSHAN_BONUS;
            break;
        }
    }
    return v;
}

/** Recency factor from the last time this team planted near the spot (undefined: never this game). */
export function Recency(lastUsed: number | undefined, now: number): number {
    if (lastUsed === undefined) return 1;
    const ago = now - lastUsed;
    if (ago < RECENT_TIME) return RECENT_FACTOR + (USED_FACTOR - RECENT_FACTOR) * Math.max(0, ago / RECENT_TIME);
    return USED_FACTOR;
}

export function SpotWeight(p: P, lastUsed: number | undefined, c: SpotCtx): number {
    const v = SpotValue(p, c);
    if (v <= 0) return 0;
    return (v * Recency(lastUsed, c.now)) / (1 + Dist(p, c.from) / DIST_SCALE);
}

/**
 * Weighted random pick: index into `weights` for a roll r in [0, 1), -1 when every weight is 0.
 * Returns [index, rank] where rank is 1 for the highest weight (ties: the earlier index ranks first).
 */
export function PickWeighted(weights: number[], r: number): [number, number] {
    let total = 0;
    for (const w of weights) if (w > 0) total += w;
    if (total <= 0) return [-1, 0];
    let acc = 0;
    let pick = -1;
    const roll = r * total;
    for (let i = 0; i < weights.length; i++) {
        if (weights[i] <= 0) continue;
        acc += weights[i];
        pick = i;
        if (roll < acc) break;
    }
    let rank = 1;
    for (let i = 0; i < weights.length; i++) {
        if (i === pick) continue;
        if (weights[i] > weights[pick] || (weights[i] === weights[pick] && i < pick)) rank++;
    }
    return [pick, rank];
}

export interface SentryCtx {
    now: number;
    pos: number;
    charges: number; // sentries the bot owns (inventory, backpack, stash)
    gold: number;
    cost: number;
    need: number; // gold the buy needs in hand with the buyback reserve (item_purchase BuybackReserve), 0 if none
    stock: number;
    freeSlot: boolean; // an empty inventory or backpack slot, or a sentry stack to add to
    courierBusy: boolean;
}

/** Keep SENTRY_KEEP sentries on a support after SENTRY_FROM, with SENTRY_MARGIN gold left over. */
export function WantSentry(c: SentryCtx): boolean {
    if (c.pos < 4 || c.now < SENTRY_FROM) return false;
    if (c.charges >= SENTRY_KEEP || c.stock < 1 || !c.freeSlot || c.courierBusy) return false;
    return c.gold >= Math.max(c.cost + SENTRY_MARGIN, c.need);
}

/** 3+ allies (the bot included) within `radius` of the bot and an enemy hero seen near them: a fight is likely. */
export function FightLikely(allies: P[], self: P, enemies: P[], radius: number, enemyRadius: number): boolean {
    let n = 0;
    let cx = 0;
    let cy = 0;
    for (const a of allies) {
        if (Dist(a, self) <= radius) {
            n++;
            cx += a.x;
            cy += a.y;
        }
    }
    if (n < 3) return false;
    const c = { x: cx / n, y: cy / n };
    for (const e of enemies) if (Dist(e, c) <= enemyRadius) return true;
    return false;
}

/** The centre of the allies within `radius` of the bot (the bot included). */
export function Centroid(allies: P[], self: P, radius: number): P {
    let n = 0;
    let cx = 0;
    let cy = 0;
    for (const a of allies) {
        if (Dist(a, self) <= radius) {
            n++;
            cx += a.x;
            cy += a.y;
        }
    }
    return n > 0 ? { x: cx / n, y: cy / n } : self;
}

/** Spot key for memory (team-level): rounded to a 200-unit grid. */
export function Key(p: P): string {
    return `${Math.floor(p.x / 200)}:${Math.floor(p.y / 200)}`;
}
