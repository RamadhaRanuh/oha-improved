/**
 * Flag `spells` (2026-12-07): react to enemy spells that counter bots. A team-roam bid (roamSub "spells",
 * mode_team_roam_generic.lua) that wins over the other modes while the bot stands in a spell, then hands back.
 *
 * Why: in the spell smoke games of 2026-12-07 (smoke-spell33/34, plain OHA behaviour) 17 of 32 bots hit by a
 * Wall of Replica walked through it again, 26 of 46 rooted by Pit of Malice stayed inside and were rooted
 * again, and 12 of 38 hit by Chain Frost were hit twice. OHA's own avoid branch (team roam) bid 0 at full hp.
 *
 * Reactions (one per spell, from the spell table below; detection by modifier or zone name, so Rubick's stolen
 * spells count too):
 *   leave   The bot carries an area debuff that only lasts while it is inside (LEAVE_MODS), or stands in an enemy
 *           ground zone from GetAvoidanceZones (LEAVE_ZONES, e.g. EMP before it goes off). It walks out: away from
 *           the area's centre when the centre is known (zone, or the caster for caster-centred spells), else away
 *           from the enemy heroes and towards its fountain. Hard areas (Pit of Malice, Static Storm, Freezing
 *           Field, EMP...) are always left. Soft areas (Sand Storm, Firestorm, Shrapnel, Macropyre...) are left only
 *           in a fight or below SOFT_HURT hp, and accepted after SOFT_TRIES dodges in SOFT_WINDOW s: a bot pushing
 *           into a Sand Storm with nobody around walks on instead of stepping in and out (user, 2026-12-07).
 *   keepout Where a bot carried a stationary hard debuff stays a keep-out spot for `keep` s (team-wide); a bot
 *           that walked out is held off it instead of walking back in.
 *   spread  An enemy Chain Frost is in flight at the bot or an ally within CHAIN_NEAR, or an ally near it is
 *           slowed by it: a bot with an ally hero or allied creep within CHAIN_GAP walks away from them.
 *   wall    An enemy Wall of Replica (a chain of r=200 zones) is within WALL_NEAR of the bot: it steps back on its
 *           own side instead of walking through again (each pass slows it and spawns a replica of it).
 * No bid while the bot is magic immune, stunned, rooted, hexed, nightmared or channelling, or when an enemy hero
 * under KILL_HP is within KILL_RANGE and the bot is above SAFE_HP (finish the kill). One bid lasts at most
 * MAX_BID s, then waits COOLDOWN s, so a bot that cannot get out is not held in the mode. The kill exception does
 * not apply to the wall rule. Hard dodges bid HARD_BID, soft ones BID.
 *
 * Debug (Utils.DebugMode), one line when a bid starts and one when it ends:
 *   SPELLDODGE team=2 hero=axe t=612.3 rule=leave spell=modifier_abyssal_underlord_pit_of_malice_slow move=480
 *   SPELLDODGE team=2 hero=axe t=613.9 end rule=leave dur=1.6 hp=0.41
 *   SPELLDODGE team=2 hero=axe t=620.0 accept spell=modifier_sandking_sand_storm_slow tries=2
 *   SPELLDODGE team=2 hero=axe t=621.0 skip rule=wall spell=dark_seer_wall_of_replica why=disabled|kill|cooldown
 *   SPELLDODGE team=2 hero=axe t=622.0 lost rule=wall mode=4 hp=0.21   (bid on, another mode runs)
 */
import { BotMode, Unit, Vector } from "bots/ts_libs/dota";
import * as Utils from "bots/FunLib/utils";

// Above Persona LOCKED (0.9), so personas and moods leave it alone. Hard dodges bid HARD_BID: at 0.95 the engine's
// attack mode still won (SPELLDODGE lost mode=2: 15 Chain Frost spreads in one game, smoke-spellsv3d-36).
const BID = 0.95;
const HARD_BID = 0.99;
const SCAN = 0.1;
const MAX_BID = 4;
const COOLDOWN = 1.5;
const KILL_HP = 0.25;
const KILL_RANGE = 700;
const SAFE_HP = 0.35;
const EXIT_MARGIN = 150;
const BLIND_STEP = 500; // leave distance when the area's centre is unknown
const CHAIN_NEAR = 1200;
const CHAIN_GAP = 650; // Chain Frost jumps 600
const CHAIN_STEP = 450;
const WALL_NEAR = 450;
const WALL_BACK = 650;

/**
 * Area debuffs carried only while inside the area. caster: the hero at the area's centre, if any.
 * hard: always leave (a root that repeats, a silence, heavy damage). Soft areas (a slow or a burn the bot can
 * push through) are left only in a fight or when hurt, and accepted after SOFT_TRIES dodges (see SoftOk), so a
 * bot that wants to push through a Sand Storm does not walk in and out of it.
 * keep: s each place an ally carried the debuff stays a keep-out spot (stationary areas only: a bot that walked
 * out of a Pit of Malice walked straight back in and was rooted again, smoke-spells33 t=797-803).
 */
const LEAVE_MODS: Record<string, { r: number; hard: boolean; keep: number; caster?: string }> = {
    modifier_abyssal_underlord_pit_of_malice_slow: { r: 400, hard: true, keep: 6 },
    modifier_abyssal_underlord_pit_of_malice_ensare: { r: 400, hard: true, keep: 6 },
    modifier_disruptor_static_storm: { r: 650, hard: true, keep: 3 },
    modifier_skywrath_mystic_flare_aura_effect: { r: 200, hard: true, keep: 2 },
    modifier_crystal_maiden_freezing_field_slow: { r: 835, hard: true, keep: 0, caster: "npc_dota_hero_crystal_maiden" },
    modifier_sand_king_epicenter_slow: { r: 750, hard: true, keep: 0, caster: "npc_dota_hero_sand_king" },
    // Firestorm is Underlord's lane harass: leaving every cast would cost the lane, so it is soft.
    modifier_abyssal_underlord_firestorm_burn: { r: 450, hard: false, keep: 0 },
    modifier_jakiro_macropyre_burn: { r: 300, hard: false, keep: 0 },
    modifier_sandking_sand_storm_slow: { r: 550, hard: false, keep: 0 },
    modifier_sniper_shrapnel_slow: { r: 450, hard: false, keep: 0 },
    modifier_warlock_upheaval: { r: 650, hard: false, keep: 0 },
    modifier_invoker_chaos_meteor_burn: { r: 300, hard: false, keep: 0 },
    modifier_snapfire_magma_burn_slow: { r: 400, hard: false, keep: 0 },
};

/** Enemy ground zones (GetAvoidanceZones) to walk out of; true = hard, false = soft. */
const LEAVE_ZONES: Record<string, boolean> = {
    invoker_emp: true,
    invoker_sun_strike: true,
    disruptor_static_storm: true,
    lina_light_strike_array: true,
    leshrac_split_earth: true,
    kunkka_torrent: true,
    jakiro_macropyre: false,
};
const KEEP_OUT = 300; // a bot this close to a live keep-out spot (without the debuff) is held off it
const KEEP_GROUP = 700; // keep-out spots this close together count as one area
const SAMPLE_GAP = 0.25;
const FIGHT_RANGE = 1200;
const FIGHT_ENEMIES = 2; // enemy heroes within FIGHT_RANGE that make a fight after LANING_END
const FIGHT_ENEMIES_LANE = 3; // in the laning phase a lane opponent is always near: a soft area needs a gank
const LANING_END = 600;
const REACHED = 120; // a fixed exit point this close counts as reached
const CAST_RAY = 900; // Pit of Malice etc.: the centre is on a caster's facing ray, at most this far
const CENTRE_MAX = 420; // ... and within the area's radius of the bot
const CENTRE_KEEP = 12;
const SOFT_HURT = 0.5; // a soft area is left below this hp even out of a fight
const SOFT_TRIES = 2; // soft dodges of one debuff within SOFT_WINDOW s before the bot accepts it
const SOFT_WINDOW = 20;
const SOFT_MUST = 0.3; // below this hp a soft area is left even when accepted
const WALL = "dark_seer_wall_of_replica";
const CHAIN = "lich_chain_frost";
const CHAIN_MOD = "modifier_lich_chainfrost_slow";

interface Plan {
    rule: string;
    spell: string;
    hard: boolean;
    fixed: boolean; // exit point from a guessed direction: keep it, do not recompute it every scan
    x: number;
    y: number;
    start: number;
    hp: number;
}

interface State {
    at: number;
    desire: number;
    plan: Plan | null;
    coolUntil: number;
    sampleAt: number;
    softStarts: Record<string, number[]>; // soft dodge start times per debuff / zone
    acceptUntil: Record<string, number>; // soft debuff / zone accepted until
    done: Record<string, boolean>; // debuffs whose fixed exit point was reached (a burn still ticking)
    centre: Record<string, { x: number; y: number; until: number }>; // estimated centre per debuff
    diagAt: Record<string, number>; // last debug line per reason
}

const states: Record<number, State> = {};

function Dist(ax: number, ay: number, bx: number, by: number): number {
    return Math.sqrt((ax - bx) ** 2 + (ay - by) ** 2);
}

function Fountain(): Vector {
    return Utils.GetTeamFountainTpPoint();
}

function EnemyTeam(z: { caster: Unit | null; playerid: number }): boolean {
    if (z.caster !== null && z.caster !== undefined) return z.caster.GetTeam() !== GetTeam();
    return GetTeamPlayers(GetTeam()).indexOf(z.playerid) < 0;
}

function EnemyHeroes(bot: Unit, r: number): Unit[] {
    return bot.GetNearbyHeroes(Math.min(r, 1599), true, BotMode.None).filter(h => h !== null && h !== undefined && h.CanBeSeen() && !h.IsIllusion());
}

/** Unit direction (x, y) away from the enemy heroes within 1600, mixed with the way to our fountain. */
function SafeDir(bot: Unit): [number, number] {
    const l = bot.GetLocation();
    let ex = 0;
    let ey = 0;
    for (const e of EnemyHeroes(bot, 1600)) {
        const el = e.GetLocation();
        const d = Math.max(1, Dist(l.x, l.y, el.x, el.y));
        ex += (l.x - el.x) / d;
        ey += (l.y - el.y) / d;
    }
    const f = Fountain();
    const fd = Math.max(1, Dist(l.x, l.y, f.x, f.y));
    const en = Math.sqrt(ex * ex + ey * ey);
    let dx = (f.x - l.x) / fd;
    let dy = (f.y - l.y) / fd;
    if (en > 0.01) {
        dx = (0.6 * ex) / en + 0.4 * dx;
        dy = (0.6 * ey) / en + 0.4 * dy;
    }
    const n = Math.max(0.001, Math.sqrt(dx * dx + dy * dy));
    return [dx / n, dy / n];
}

/** The point `dist` from (x, y) along (dx, dy), turned up to 90 degrees either way until it is walkable. */
function Walkable(x: number, y: number, dx: number, dy: number, dist: number): [number, number] {
    for (const a of [0, 0.5, -0.5, 1, -1, 1.57, -1.57]) {
        const c = Math.cos(a);
        const s = Math.sin(a);
        const tx = x + (dx * c - dy * s) * dist;
        const ty = y + (dx * s + dy * c) * dist;
        if (IsLocationPassable(Vector(tx, ty, 0))) return [tx, ty];
    }
    return [x + dx * dist, y + dy * dist];
}

/** Walk out of a circle (cx, cy, r); centre unknown (cx undefined): BLIND_STEP along SafeDir. */
function ExitPoint(bot: Unit, cx: number | undefined, cy: number | undefined, r: number): [number, number] {
    const l = bot.GetLocation();
    if (cx === undefined || cy === undefined) {
        const [dx, dy] = SafeDir(bot);
        return Walkable(l.x, l.y, dx, dy, BLIND_STEP);
    }
    const d = Dist(l.x, l.y, cx, cy);
    let dx: number;
    let dy: number;
    if (d < 50) [dx, dy] = SafeDir(bot);
    else {
        dx = (l.x - cx) / d;
        dy = (l.y - cy) / d;
    }
    return Walkable(l.x, l.y, dx, dy, Math.max(150, r + EXIT_MARGIN - d));
}

function Disabled(bot: Unit): boolean {
    return bot.IsMagicImmune() || bot.IsStunned() || bot.IsRooted() || bot.IsHexed() || bot.IsNightmared() || bot.IsChanneling();
}

function KillInReach(bot: Unit): boolean {
    if (bot.GetHealth() / Math.max(1, bot.GetMaxHealth()) <= SAFE_HP) return false;
    for (const e of EnemyHeroes(bot, KILL_RANGE)) if (e.GetHealth() / Math.max(1, e.GetMaxHealth()) < KILL_HP) return true;
    return false;
}

function Mods(bot: Unit): string[] {
    const out: string[] = [];
    const n = bot.NumModifiers();
    for (let i = 0; i < n; i++) {
        const name = bot.GetModifierName(i);
        if (name !== null && name !== undefined) out.push(name);
    }
    return out;
}

function Hp(u: Unit): number {
    return u.GetHealth() / Math.max(1, u.GetMaxHealth());
}

/** Team-wide keep-out spots: where a bot carried a stationary hard debuff (one Lua VM per team). */
const spots: { x: number; y: number; until: number; mod: string }[] = [];

function NoteSpots(bot: Unit, s: State, mods: string[], now: number): void {
    for (let i = spots.length - 1; i >= 0; i--) if (spots[i].until <= now) spots.splice(i, 1);
    if (now - s.sampleAt < SAMPLE_GAP) return;
    s.sampleAt = now;
    const l = bot.GetLocation();
    for (const name of mods) {
        const m = LEAVE_MODS[name];
        if (m !== undefined && m.hard && m.keep > 0) spots.push({ x: l.x, y: l.y, until: now + m.keep, mod: name });
    }
}

/** Centre of the live spots of `mod` within KEEP_GROUP of (x, y); undefined when they are all at one place. */
function SpotCentre(x: number, y: number, mod: string): [number, number] | undefined {
    let sx = 0;
    let sy = 0;
    let n = 0;
    for (const p of spots) {
        if (p.mod !== mod || Dist(x, y, p.x, p.y) > KEEP_GROUP) continue;
        sx += p.x;
        sy += p.y;
        n++;
    }
    if (n < 2) return undefined;
    const cx = sx / n;
    const cy = sy / n;
    return Dist(x, y, cx, cy) < 80 ? undefined : [cx, cy];
}

/**
 * A soft area is left only in a fight (an enemy hero within FIGHT_RANGE) or below SOFT_HURT hp; after
 * SOFT_TRIES dodges of the same debuff within SOFT_WINDOW s the bot accepts it (it keeps walking back in, so
 * what it wants is in there: a push, a farm) until SOFT_WINDOW s pass or its hp falls below SOFT_MUST.
 */
function SoftOk(bot: Unit, s: State, name: string, now: number): boolean {
    const hp = Hp(bot);
    if (hp < SOFT_MUST) return true;
    if (s.plan !== null && s.plan.spell === name) return true; // finish the dodge under way
    if ((s.acceptUntil[name] ?? -999) > now) return false;
    const need = DotaTime() < LANING_END ? FIGHT_ENEMIES_LANE : FIGHT_ENEMIES;
    if (hp >= SOFT_HURT && EnemyHeroes(bot, FIGHT_RANGE).length < need) return false;
    const tries = (s.softStarts[name] ?? []).filter(t => now - t < SOFT_WINDOW);
    s.softStarts[name] = tries;
    if (tries.length >= SOFT_TRIES) {
        s.acceptUntil[name] = now + SOFT_WINDOW;
        Trace(bot, `accept spell=${name} tries=${tries.length}`);
        return false;
    }
    return true;
}

/**
 * A cast-at-a-point area (Pit of Malice, Mystic Flare...) has its centre on the caster's facing ray at cast time.
 * At the first scan with the debuff, the visible enemy hero whose facing ray passes closest to the bot gives the
 * estimate: the point of that ray nearest the bot, if it is within CENTRE_MAX of the bot. Kept CENTRE_KEEP s.
 * Why: 50 of 64 Pit re-roots in smoke-spellsv2-33/34 came before the bot got out (blind exit direction).
 */
function NoteCentres(bot: Unit, s: State, mods: string[], now: number): void {
    const carried: Record<string, boolean> = {};
    for (const name of mods) carried[name] = true;
    for (const name of Object.keys(s.done)) if (!carried[name]) delete s.done[name];
    for (const name of Object.keys(s.centre)) if (!carried[name] && s.centre[name].until <= now) delete s.centre[name];
    const l = bot.GetLocation();
    for (const name of mods) {
        const m = LEAVE_MODS[name];
        if (m === undefined || m.keep <= 0 || s.centre[name] !== undefined) continue;
        let best: [number, number] | undefined;
        let bestD = CENTRE_MAX;
        for (const e of EnemyHeroes(bot, CAST_RAY + 300)) {
            const el = e.GetLocation();
            const a = (e.GetFacing() * Math.PI) / 180;
            const ux = Math.cos(a);
            const uy = Math.sin(a);
            const along = (l.x - el.x) * ux + (l.y - el.y) * uy;
            if (along <= 0 || along > CAST_RAY) continue;
            const px = el.x + ux * along;
            const py = el.y + uy * along;
            const d = Dist(l.x, l.y, px, py);
            if (d < bestD) {
                bestD = d;
                best = [px, py];
            }
        }
        // A point exactly at the bot gives no direction; nudge it back along the ray is not possible, so keep
        // only estimates at least 60 from the bot.
        if (best !== undefined && bestD >= 60) s.centre[name] = { x: best[0], y: best[1], until: now + CENTRE_KEEP };
    }
}

function LeavePlan(bot: Unit, s: State, mods: string[], now: number): Plan | null {
    const l = bot.GetLocation();
    const carried: Record<string, boolean> = {};
    for (const name of mods) {
        carried[name] = true;
        const m = LEAVE_MODS[name];
        if (m === undefined || s.done[name]) continue;
        if (!m.hard && !SoftOk(bot, s, name, now)) continue;
        let cx: number | undefined;
        let cy: number | undefined;
        for (const e of EnemyHeroes(bot, m.r + 300)) {
            if (m.caster !== undefined && (e.GetUnitName() === m.caster || e.IsChanneling())) {
                cx = e.GetLocation().x;
                cy = e.GetLocation().y;
                break;
            }
        }
        const est = s.centre[name];
        if (cx === undefined && est !== undefined && est.until > now) {
            cx = est.x;
            cy = est.y;
        }
        if (cx === undefined && m.keep > 0) {
            const c = SpotCentre(l.x, l.y, name);
            if (c !== undefined) [cx, cy] = c;
        }
        const [x, y] = ExitPoint(bot, cx, cy, m.r);
        return { rule: "leave", spell: name, hard: m.hard, fixed: cx === undefined, x, y, start: 0, hp: 0 };
    }
    // Keep-out: a live spot of a hard area the bot does not carry (it walked out) holds it off the spot.
    for (const p of spots) {
        if (carried[p.mod] || Dist(l.x, l.y, p.x, p.y) > KEEP_OUT) continue;
        const c = SpotCentre(l.x, l.y, p.mod);
        const [cx, cy] = c !== undefined ? c : [p.x, p.y];
        const d = Math.max(1, Dist(l.x, l.y, cx, cy));
        const [x, y] = Walkable(l.x, l.y, (l.x - cx) / d, (l.y - cy) / d, KEEP_OUT + EXIT_MARGIN - Math.min(d, KEEP_OUT));
        return { rule: "keepout", spell: p.mod, hard: true, fixed: false, x, y, start: 0, hp: 0 };
    }
    for (const z of GetAvoidanceZones()) {
        const name = z.ability !== null && z.ability !== undefined ? z.ability.GetName() : "";
        const hard = LEAVE_ZONES[name];
        if (hard === undefined || !EnemyTeam(z)) continue;
        if (Dist(l.x, l.y, z.location.x, z.location.y) > z.radius + 50) continue;
        if (!hard && !SoftOk(bot, s, name, now)) continue;
        const [x, y] = ExitPoint(bot, z.location.x, z.location.y, z.radius);
        return { rule: "leave", spell: name, hard, fixed: false, x, y, start: 0, hp: 0 };
    }
    return null;
}

function ChainNear(bot: Unit): boolean {
    const allies = bot.GetNearbyHeroes(CHAIN_NEAR, false, BotMode.None);
    for (const a of allies) {
        if (a === null || a === undefined) continue;
        if (a.HasModifier(CHAIN_MOD)) return true;
        for (const p of a.GetIncomingTrackingProjectiles()) {
            if (!p.is_attack && p.ability !== null && p.ability !== undefined && p.ability.GetName() === CHAIN) return true;
        }
    }
    return false;
}

function SpreadPlan(bot: Unit): Plan | null {
    if (!ChainNear(bot)) return null;
    const l = bot.GetLocation();
    const near: Unit[] = [];
    for (const a of bot.GetNearbyHeroes(CHAIN_GAP, false, BotMode.None)) if (a !== null && a !== undefined && a !== bot) near.push(a);
    for (const c of bot.GetNearbyCreeps(CHAIN_GAP, false)) if (c !== null && c !== undefined) near.push(c);
    if (near.length === 0) return null;
    let dx = 0;
    let dy = 0;
    for (const u of near) {
        const ul = u.GetLocation();
        const d = Math.max(50, Dist(l.x, l.y, ul.x, ul.y));
        dx += (l.x - ul.x) / (d * d);
        dy += (l.y - ul.y) / (d * d);
    }
    const [sx, sy] = SafeDir(bot);
    const n = Math.sqrt(dx * dx + dy * dy);
    if (n < 1e-9) {
        dx = sx;
        dy = sy;
    } else {
        dx = (0.7 * dx) / n + 0.3 * sx;
        dy = (0.7 * dy) / n + 0.3 * sy;
    }
    const m = Math.max(0.001, Math.sqrt(dx * dx + dy * dy));
    const [x, y] = Walkable(l.x, l.y, dx / m, dy / m, CHAIN_STEP);
    return { rule: "spread", spell: CHAIN, hard: true, fixed: false, x, y, start: 0, hp: 0 };
}

function WallPlan(bot: Unit): Plan | null {
    const l = bot.GetLocation();
    const pts: Vector[] = [];
    for (const z of GetAvoidanceZones()) {
        if (z.ability === null || z.ability === undefined || z.ability.GetName() !== WALL || !EnemyTeam(z)) continue;
        pts.push(z.location);
    }
    if (pts.length === 0) return null;
    let near = pts[0];
    let nd = 1e9;
    for (const p of pts) {
        const d = Dist(l.x, l.y, p.x, p.y);
        if (d < nd) {
            nd = d;
            near = p;
        }
    }
    if (nd > WALL_NEAR + 200) return null;
    // The wall's direction: from the nearest circle to the farthest circle of the same wall (within 1500).
    let far = near;
    let fd = 0;
    for (const p of pts) {
        const d = Dist(near.x, near.y, p.x, p.y);
        if (d < 1500 && d > fd) {
            fd = d;
            far = p;
        }
    }
    let nx: number;
    let ny: number;
    let line: number;
    if (fd < 50) {
        // a single circle: step straight away from it
        const d = Math.max(1, nd);
        nx = (l.x - near.x) / d;
        ny = (l.y - near.y) / d;
        line = nd;
    } else {
        const ux = (far.x - near.x) / fd;
        const uy = (far.y - near.y) / fd;
        nx = -uy;
        ny = ux;
        line = (l.x - near.x) * nx + (l.y - near.y) * ny; // signed distance to the wall line
        if (line < 0) {
            nx = -nx;
            ny = -ny;
            line = -line;
        }
    }
    if (line > WALL_NEAR) return null;
    const [x, y] = Walkable(l.x, l.y, nx, ny, WALL_BACK - line);
    return { rule: "wall", spell: WALL, hard: true, fixed: false, x, y, start: 0, hp: 0 };
}

function Trace(bot: Unit, text: string): void {
    if (Utils.DebugMode) print(`SPELLDODGE team=${GetTeam()} hero=${bot.GetUnitName().replace("npc_dota_hero_", "")} t=${DotaTime().toFixed(1)} ${text}`);
}

const DIAG_GAP = 3;

function Diag(bot: Unit, s: State, now: number, text: string, key: string): void {
    if (!Utils.DebugMode || now - (s.diagAt[key] ?? -999) < DIAG_GAP) return;
    s.diagAt[key] = now;
    Trace(bot, text);
}

function EndPlan(bot: Unit, s: State, now: number): void {
    const p = s.plan;
    if (p === null) return;
    Trace(bot, `end rule=${p.rule} dur=${(now - p.start).toFixed(1)} hp=${(bot.GetHealth() / Math.max(1, bot.GetMaxHealth())).toFixed(2)}`);
    s.plan = null;
}

/** Team-roam bid: BID while the bot should get out of a spell, else 0. */
export function Desire(bot: Unit): number {
    const now = DotaTime();
    const id = bot.GetPlayerID();
    let s = states[id];
    if (s === undefined) {
        s = { at: -999, desire: 0, plan: null, coolUntil: -999, sampleAt: -999, softStarts: {}, acceptUntil: {}, done: {}, centre: {}, diagAt: {} };
        states[id] = s;
    }
    if (now - s.at < SCAN) return s.desire;
    s.at = now;

    let next: Plan | null = null;
    const mods = bot.IsAlive() ? Mods(bot) : [];
    NoteSpots(bot, s, mods, now);
    NoteCentres(bot, s, mods, now);
    if (bot.IsAlive()) {
        next = LeavePlan(bot, s, mods, now);
        if (next === null) next = SpreadPlan(bot);
        if (next === null) next = WallPlan(bot);
        // Debug: a dodge the gates hold back (at most once per DIAG_GAP s per bot and reason).
        if (next !== null) {
            // The kill exception does not hold at a Wall of Replica: chasing a low enemy through the wall is the trap
            // (12 wall dodges skipped for a kill in smoke-spellsv3d-35/36).
            const kill = next.rule !== "wall" && KillInReach(bot);
            const why = now < s.coolUntil ? "cooldown" : Disabled(bot) ? "disabled" : kill ? "kill" : "";
            if (why !== "") {
                Diag(bot, s, now, `skip rule=${next.rule} spell=${next.spell} why=${why}`, why);
                next = null;
            }
        }
    }
    if (next === null) {
        EndPlan(bot, s, now);
        s.desire = 0;
        return 0;
    }
    const cur = s.plan;
    if (cur !== null && now - cur.start >= MAX_BID) {
        EndPlan(bot, s, now);
        s.coolUntil = now + COOLDOWN;
        s.desire = 0;
        return 0;
    }
    if (cur === null || cur.rule !== next.rule || cur.spell !== next.spell) {
        if (cur !== null) EndPlan(bot, s, now);
        if (!next.hard) (s.softStarts[next.spell] = s.softStarts[next.spell] ?? []).push(now);
        next.start = now;
        next.hp = bot.GetHealth() / Math.max(1, bot.GetMaxHealth());
        const l = bot.GetLocation();
        Trace(bot, `rule=${next.rule} spell=${next.spell} move=${Math.floor(Dist(l.x, l.y, next.x, next.y))}`);
        s.plan = next;
    } else if (cur.fixed) {
        const l = bot.GetLocation();
        if (Dist(l.x, l.y, cur.x, cur.y) <= REACHED) {
            // reached the guessed exit with the debuff still on (a burn ticking): stop bidding for it
            s.done[cur.spell] = true;
            EndPlan(bot, s, now);
            s.desire = 0;
            return 0;
        }
    } else {
        cur.spell = next.spell;
        cur.fixed = next.fixed;
        cur.x = next.x;
        cur.y = next.y;
    }
    // Debug: the bid is on but another mode runs (retreat at low hp, a hero channel...).
    if (s.plan !== null && now - s.plan.start > 0.5 && bot.GetActiveMode() !== BotMode.TeamRoam)
        Diag(bot, s, now, `lost rule=${s.plan.rule} mode=${bot.GetActiveMode()} hp=${Hp(bot).toFixed(2)}`, "lost");
    s.desire = s.plan !== null && s.plan.hard ? HARD_BID : BID;
    return s.desire;
}

/** Flag `saveitems`: the exit point of this bot's hard dodge under way, or undefined. */
export function HardExit(bot: Unit): { x: number; y: number; rule: string } | undefined {
    const s = states[bot.GetPlayerID()];
    if (s === undefined || s.plan === null || !s.plan.hard || s.desire <= 0) return undefined;
    return { x: s.plan.x, y: s.plan.y, rule: s.plan.rule };
}

/** Team-roam Think while the bid won: walk to the exit point. */
export function Think(bot: Unit): void {
    const s = states[bot.GetPlayerID()];
    if (s === undefined || s.plan === null) return;
    bot.Action_MoveToLocation(Vector(s.plan.x, s.plan.y, 0));
}
