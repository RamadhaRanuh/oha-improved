/**
 * Smoke of Deceit gank planner (flag `smoke`, in test 2026-12-02).
 *
 * Why: OHA's pos 5 buys smoke, but its cast rule (ROAM/GANK mode with 2+ allies, or at Roshan) fired once
 * in 32 games (ev-v2-base4), and the first smoke went pre-horn. The user wants bots that find kills with
 * smoke and are less predictable against people.
 *
 * One plan per team at a time (module state is per team: each team has its own Lua state).
 *
 * Start (rolled about every ROLL_GAP s, with probability ROLL_P, more with a playmaker or hothead persona):
 *   - game time WINDOW_START..WINDOW_END, COOLDOWN_MIN..COOLDOWN_MAX s after the last plan;
 *   - a support bot (pos 4/5) holds a smoke with charges, in inventory or backpack;
 *   - no base or forced defence (our tier-2+ tower or barracks hit by a hero, a lane defence desire at
 *     DEFEND_DESIRE+, a `group` defence assignment) and nobody at Roshan;
 *   - target: an enemy hero seen in the last TARGET_SEEN s, with no other enemy seen within TARGET_ALONE,
 *     away from enemy towers and their base; picked by weighted chance on isolation, our side of the map,
 *     low health and low level;
 *   - squad: the holder, the other support, and the closer of pos 3 / pos 2 (the other one too when it is
 *     within FOURTH_NEAR of the gather point). Never pos 1. Members are bots at SQUAD_HP+ health, not
 *     retreating, channeling, at Roshan, in a group defence or a fight, within SQUAD_REACH of the gather point. 3 to 4 heroes.
 * Phases:
 *   gather: walk to a point GATHER_BACK toward our ancient from the target, away from enemy towers. The
 *           holder swaps the smoke into its inventory once. Cast when 3+ members are within CAST_GROUP of
 *           the holder and no visible enemy hero or tower is within CAST_CLEAR (wait at most GATHER_WAIT s
 *           at the point, GATHER_MAX s in all).
 *   cast:   the holder uses the smoke (team roam Think, and ability_item_usage as a backup). Confirmed by
 *           modifier_smoke_of_deceit on the holder.
 *   move:   walk together to the target's last seen spot (updated while it is seen).
 *   engage: target visible within ENGAGE_RANGE of a member: attack it for ENGAGE_TIME s; abilities and
 *           attack mode follow (J.IsGoingOnSomeone counts team roam).
 * Abort: SMOKE_TIME s after the cast without an engage, target unseen for LOST_TIME s (after the cast), a
 *   member under ABORT_HP, OUTNUMBER more visible enemies than members near the squad, fewer than 3
 *   members alive (2 after the cast), a base or tier-3 defence or Roshan, or MAX_LIFE s in all.
 * While a plan runs, squad members do not use TP scrolls, and the holder skips team roam's backpack swaps.
 *
 * Flag off: nothing requires this module; team roam, item usage and the arbiter run as before.
 *
 * Debug (Utils.DebugMode), one line per event, each plan ends with exactly one `end` or `abort`:
 *   SMOKE team=2 t=812 event=plan target=luna squad=lion,cm,axe why=score2.1,p0.45,n3
 *   SMOKE team=2 t=826 event=gather|cast|move|engage target=luna squad=... why=...
 *   SMOKE team=2 t=851 event=kill target=luna squad=... why=engage4      (s after engage; nocontact: no engage)
 *   SMOKE team=2 t=851 event=end|abort target=luna squad=... why=kill|engage_done|lost|low_hp|...
 */
import { BotMode, Item, Lane, Tower, Unit, UnitType, Vector } from "bots/ts_libs/dota";
import * as jmz from "bots/FunLib/jmz_func";
import * as Utils from "bots/FunLib/utils";
import * as Brain from "./team_brain";
import * as Group from "./group";
import * as Persona from "./persona";
import * as Rng from "./rng";
import { DesireTier } from "./desire_tiers";
import { IsOn } from "./flags";

// ---- start (tunable)
const WINDOW_START = 10 * 60;
const WINDOW_END = 35 * 60;
const COOLDOWN_MIN = 90;
const COOLDOWN_MAX = 150;
const ROLL_GAP = 30;
const ROLL_P = 0.45;
const ROLL_P_AGGRESSIVE = 0.65;
const SCAN_GAP = 2;
const DEFEND_DESIRE = 0.85;
const BASE_HIT_WINDOW = 3;
// ---- target
const TARGET_SEEN = 10;
const TARGET_ALONE = 1500;
const TOWER_GAP_T1 = 1100;
const TOWER_GAP_T2 = 1700;
const ENEMY_BASE_GAP = 5000;
// ---- squad
const SQUAD_MIN = 3;
const SQUAD_HP = 0.6;
const SQUAD_REACH = 6000;
const FOURTH_NEAR = 2000;
const FIGHT_HIT = 4;
const FIGHT_NEAR = 1500;
// ---- phases
const GATHER_BACKS = [2200, 2800, 3400, 4000];
const GATHER_CLEAR = 1600;
const GATHER_ARRIVE = 600;
const GATHER_WAIT = 20;
const GATHER_MAX = 60;
const GATHER_LOST = 30;
const CAST_GROUP = 1200;
const CAST_CLEAR = 1300;
const CAST_CONFIRM = 6;
const SMOKE_TIME = 35;
const LOST_TIME = 12;
const ENGAGE_RANGE = 900;
const ENGAGE_TIME = 15;
const ABORT_HP = 0.4;
const OUTNUMBER = 2;
const OUTNUMBER_RADIUS = 1600;
const MAX_LIFE = 110;
const UPDATE = 0.25;
const MOVE_GAP = 0.3;
const CAST_GAP = 0.5;
/** Below FORCED (0.9): forced defence and survive retreats still win. */
const PLAN_DESIRE = 0.82;
const ENGAGE_DESIRE = DesireTier.HIGH;

const SMOKE = "item_smoke_of_deceit";
const SMOKE_MODIFIER = "modifier_smoke_of_deceit";

// ---------------------------------------------------------------------------------------------
// Swap trace (diagnosis, Utils.DebugMode only). This module loads only in the flagged team's Lua state, so
// only that team's swaps are wrapped, once per state. Every ActionImmediate_SwapItems call that touches the
// smoke's slot prints its caller, what aba_global_overrides' guard would say (gap since the bot's last swap
// must be > 11 s, no enemy hero within 1000) and where the smoke is right after the call:
//   SMOKESWAPCALL team=2 t=866 hero=crystal_maiden a=8 b=3 smoke=8 after=8 gap=1865 enemies=0 src=smoke:712
declare const CDOTA_Bot_Script: { ActionImmediate_SwapItems: (this: Unit, a: number, b: number) => void; __smokeSwapTrace?: boolean };
declare const debug: { traceback: (this: void) => string };
const swapCallLogAt: Record<string, number> = {};

function SwapCaller(): string {
    const lines = debug.traceback().split("\n");
    for (const raw of lines) {
        const line = raw.trim();
        if (line === "" || line.startsWith("stack traceback") || line.includes("[C]")) continue;
        if (line.includes("aba_global_overrides") || line.includes("TraceSwap") || line.includes("SwapCaller")) continue;
        const [file, ln] = string.match(line, "([%w_]+)%.lua:(%d+)");
        if (file !== undefined) return `${file}:${ln}`;
        return line.substring(0, 60);
    }
    return "?";
}

function InstallSwapTrace(): void {
    if (!Utils.DebugMode || CDOTA_Bot_Script === undefined || CDOTA_Bot_Script.__smokeSwapTrace === true) return;
    CDOTA_Bot_Script.__smokeSwapTrace = true;
    const inner = CDOTA_Bot_Script.ActionImmediate_SwapItems;
    CDOTA_Bot_Script.ActionImmediate_SwapItems = function (this: Unit, a: number, b: number): void {
        const smoke = this.FindItemSlot(SMOKE);
        const touches = smoke >= 0 && (a === smoke || b === smoke);
        let before = "";
        if (touches) {
            const last = (this as unknown as { itemSwapTime?: number }).itemSwapTime;
            const near = this.GetNearbyHeroes(1000, true, BotMode.None);
            before = `gap=${last === undefined ? "nil" : Math.floor(DotaTime() - last)} enemies=${near === undefined || near === null ? "nil" : near.length}`;
        }
        inner.call(this, a, b);
        if (!touches) return;
        const src = SwapCaller();
        const key = `${this.GetPlayerID()}:${src}:${a}:${b}`;
        const now = DotaTime();
        if (swapCallLogAt[key] !== undefined && now - swapCallLogAt[key] < 3) return;
        swapCallLogAt[key] = now;
        print(
            `SMOKESWAPCALL team=${GetTeam()} t=${Math.floor(now)} hero=${Short(this)} a=${a} b=${b} smoke=${smoke} after=${this.FindItemSlot(SMOKE)} ${before} src=${src}`
        );
    };
}

const TOWER_TIERS: [Tower, number][] = [
    [Tower.Top1, 1], [Tower.Mid1, 1], [Tower.Bot1, 1],
    [Tower.Top2, 2], [Tower.Mid2, 2], [Tower.Bot2, 2],
    [Tower.Top3, 3], [Tower.Mid3, 3], [Tower.Bot3, 3],
    [Tower.Base1, 4], [Tower.Base2, 4],
];
const LANES = [Lane.Top, Lane.Mid, Lane.Bot];

type Phase = "gather" | "cast" | "move" | "engage";

interface Plan {
    targetId: number;
    targetName: string;
    squad: number[];
    holderId: number;
    gather: Vector;
    targetLoc: Vector;
    phase: Phase;
    since: number;
    waitFrom: number;
    castOrderAt: number;
    chargesAtOrder: number;
    castAt: number;
    engageAt: number;
}

let plan: Plan | null = null;
let updatedAt = -999;
let endedAt = -999;
let cooldown = 0;
let nextRoll = -999;
let nextScan = -999;
const lastMove: Record<number, number> = {};
interface SwapState {
    pending: { from: number; to: number; out: string; at: number } | null;
    tries: number;
    skip: number[];
    inMain: boolean;
    logged: boolean;
    failLogged: boolean;
    backLogged: boolean;
}
function NewSwap(): SwapState {
    return { pending: null, tries: 0, skip: [], inMain: false, logged: false, failLogged: false, backLogged: false };
}
let swap: SwapState = NewSwap();
const SWAP_CHECK = 0.6;
/** Items that cannot go to the backpack (or should not). */
const NO_BACKPACK: Record<string, boolean> = { item_aegis: true, item_rapier: true, item_gem: true };
/** Items another module pulls back from the backpack into the main inventory. */
const PULLED_BACK: Record<string, boolean> = {
    item_clarity: true,
    item_flask: true,
    item_cheese: true,
    item_moon_shard: true,
    item_refresher_shard: true,
    item_ward_observer: true,
    item_ward_sentry: true,
    item_ward_dispenser: true,
    item_infused_raindrop: true,
};
let lastGatherLog = -999;
const GATHER_LOG_GAP = 5;
let lastCast = -999;

// ---------------------------------------------------------------------------------------------
// Helpers

function Dist(a: Vector, b: Vector): number {
    const dx = a.x - b.x;
    const dy = a.y - b.y;
    return Math.sqrt(dx * dx + dy * dy);
}

function Toward(from: Vector, to: Vector, distance: number): Vector {
    const d = Dist(from, to);
    if (d < 1) return from;
    return Vector(from.x + ((to.x - from.x) / d) * distance, from.y + ((to.y - from.y) / d) * distance, from.z);
}

function Short(u: Unit): string {
    return u.GetUnitName().replace("npc_dota_hero_", "");
}

function Bots(): Unit[] {
    return GetUnitList(UnitType.AlliedHeroes).filter(
        h => h !== null && !h.IsNull() && h.IsAlive() && h.IsBot() && !h.IsIllusion() && !jmz.IsMeepoClone(h)
    );
}

function ById(id: number): Unit | null {
    for (const a of Bots()) if (a.GetPlayerID() === id) return a;
    return null;
}

function Names(ids: number[]): string {
    return ids.map(id => {
        const u = ById(id);
        return u !== null ? Short(u) : `#${id}`;
    }).join(",");
}

function Log(event: string, p: Plan, why: string): void {
    if (!Utils.DebugMode) return;
    print(`SMOKE team=${GetTeam()} t=${Math.floor(DotaTime())} event=${event} target=${p.targetName} squad=${Names(p.squad)} why=${why}`);
}

function EnemyInfoOf(id: number): Brain.EnemyInfo | null {
    for (const e of Brain.Get().enemies) if (e.id === id) return e;
    return null;
}

/** Visible enemy heroes (no illusions) within radius of loc. */
function EnemiesNear(loc: Vector, radius: number): number {
    let n = 0;
    for (const e of Brain.Get().enemies) {
        if (e.visible && e.alive && e.lastSeenLoc !== null && Dist(e.lastSeenLoc, loc) <= radius) n++;
    }
    return n;
}

/** A live enemy tower of at least minTier within radius of loc. */
function EnemyTowerNear(loc: Vector, radius: number, minTier: number): boolean {
    const enemy = GetOpposingTeam();
    for (const [id, tier] of TOWER_TIERS) {
        if (tier < minTier) continue;
        const t = GetTower(enemy, id);
        if (t !== null && t !== undefined && !t.IsNull() && t.IsAlive() && Dist(t.GetLocation(), loc) <= radius) return true;
    }
    return false;
}

/** Slot (0-8) of a smoke with charges in inventory or backpack, else -1. */
function SmokeSlot(bot: Unit): number {
    const slot = bot.FindItemSlot(SMOKE);
    if (slot < 0 || slot > 8) return -1;
    const item = bot.GetItemInSlot(slot);
    if (item === null || item === undefined || item.GetCurrentCharges() <= 0) return -1;
    return slot;
}

/** Smoke charges the bot carries in slots 0-8 (0 when none). */
function SmokeCharges(bot: Unit): number {
    const slot = SmokeSlot(bot);
    if (slot < 0) return 0;
    const item = bot.GetItemInSlot(slot);
    return item === null || item === undefined ? 0 : item.GetCurrentCharges();
}

function SmokeItem(bot: Unit): Item | null {
    const slot = SmokeSlot(bot);
    if (slot < 0 || slot > 5) return null;
    return bot.GetItemInSlot(slot);
}

function Free(h: Unit, minHp: number): boolean {
    const mode = h.GetActiveMode();
    return (
        jmz.GetHP(h) >= minHp &&
        mode !== BotMode.Retreat &&
        mode !== BotMode.EvasiveManeuvers &&
        mode !== BotMode.Roshan &&
        !h.IsChanneling() &&
        !jmz.CanNotUseAction(h)
    );
}

/**
 * Flag `group`: the bot is assigned to a team defence (gathering or defending). With forcedOnly, only a
 * tier-3 / every-bot defence counts: a running plan outbids a tier-1/2 defence (smoke game 12021154: a mid
 * tier-1 defence for 2 enemies started 3 s after a plan and aborted it).
 */
function InGroupDefence(bot: Unit, forcedOnly: boolean): boolean {
    if (!IsOn("group")) return false;
    for (const lane of LANES) {
        const role = Group.DefendRoleOf(bot, lane);
        if (role === "defend_forced") return true;
        if (!forcedOnly && (role === "gather" || role === "defend")) return true;
    }
    return false;
}

/** In a fight now: hit by a hero in the last few seconds or a visible enemy hero close. */
function Fighting(b: Unit): boolean {
    return b.WasRecentlyDamagedByAnyHero(FIGHT_HIT) || EnemiesNear(b.GetLocation(), FIGHT_NEAR) > 0;
}

/** Our base or a lane is under a real threat, or someone is at Roshan: no smoke now. */
function BlockedWhy(): string | null {
    const team = GetTeam();
    for (const [id, tier] of TOWER_TIERS) {
        if (tier < 2) continue;
        const t = GetTower(team, id);
        if (t !== null && t !== undefined && !t.IsNull() && t.IsAlive() && t.WasRecentlyDamagedByAnyHero(BASE_HIT_WINDOW)) return "defend";
    }
    const ancient = GetAncient(team);
    if (ancient !== null && ancient !== undefined && ancient.WasRecentlyDamagedByAnyHero(BASE_HIT_WINDOW)) return "defend";
    for (const lane of LANES) if (GetDefendLaneDesire(lane) >= DEFEND_DESIRE) return "defend";
    for (const b of Bots()) {
        if (b.GetActiveMode() === BotMode.Roshan) return "roshan";
    }
    return null;
}

// ---------------------------------------------------------------------------------------------
// Planning

interface Candidate {
    info: Brain.EnemyInfo;
    loc: Vector;
    gather: Vector;
    squad: number[];
    holderId: number;
    score: number;
}

/** The holder: a support with a smoke, one whose smoke is already in the main inventory first, then pos 5. */
function Holder(): Unit | null {
    let best: Unit | null = null;
    let bestKey = -1;
    for (const b of Bots()) {
        const pos = jmz.GetPosition(b);
        const slot = SmokeSlot(b);
        if (pos < 4 || slot < 0 || !Free(b, SQUAD_HP)) continue;
        const key = (slot <= 5 ? 10 : 0) + pos;
        if (key > bestKey) {
            best = b;
            bestKey = key;
        }
    }
    return best;
}

function GatherPoint(target: Vector): Vector | null {
    const home = GetAncient(GetTeam()).GetLocation();
    for (const back of GATHER_BACKS) {
        const p = Toward(target, home, back);
        if (EnemyTowerNear(p, GATHER_CLEAR, 1)) continue;
        if (EnemiesNear(p, GATHER_CLEAR) > 0) continue;
        if (!IsLocationPassable(p)) continue;
        return p;
    }
    return null;
}

function PickSquad(holder: Unit, gather: Vector): number[] | null {
    const ok = (b: Unit): boolean =>
        Free(b, SQUAD_HP) && !Fighting(b) && !InGroupDefence(b, false) && Dist(b.GetLocation(), gather) <= SQUAD_REACH;
    if (!ok(holder)) return null;
    const squad = [holder.GetPlayerID()];
    const bots = Bots();
    for (const b of bots) {
        const pos = jmz.GetPosition(b);
        if (b.GetPlayerID() !== holder.GetPlayerID() && pos >= 4 && ok(b)) squad.push(b.GetPlayerID());
    }
    const cores = bots.filter(b => {
        const pos = jmz.GetPosition(b);
        return (pos === 2 || pos === 3) && ok(b);
    });
    cores.sort((a, b) => Dist(a.GetLocation(), gather) - Dist(b.GetLocation(), gather));
    for (let i = 0; i < cores.length; i++) {
        if (squad.length >= 4) break;
        // The first core always (if needed); a second only to make 3, or when it is already close.
        if (i === 0 || squad.length < SQUAD_MIN || Dist(cores[i].GetLocation(), gather) <= FOURTH_NEAR) {
            squad.push(cores[i].GetPlayerID());
        }
    }
    return squad.length >= SQUAD_MIN ? squad : null;
}

function Score(info: Brain.EnemyInfo, loc: Vector, others: Vector[], squadLevel: number): number {
    let nearest = 99999;
    for (const o of others) nearest = Math.min(nearest, Dist(o, loc));
    let score = 1;
    score += Math.min(Math.max((nearest - TARGET_ALONE) / 1500, 0), 2);
    const dOurs = Dist(loc, GetAncient(GetTeam()).GetLocation());
    const dTheirs = Dist(loc, GetAncient(GetOpposingTeam()).GetLocation());
    if (dOurs < dTheirs) score += 1;
    else if (dOurs < dTheirs * 1.3) score += 0.5;
    score += 1 - Math.min(Math.max(info.hpFrac, 0), 1);
    score += Math.min(Math.max((squadLevel - GetHeroLevel(info.id)) / 4, 0), 1);
    return score * (1 - Math.min(info.lastSeenAge, TARGET_SEEN) / (TARGET_SEEN * 2));
}

function Candidates(holder: Unit): Candidate[] {
    const enemies = Brain.Get().enemies;
    const theirAncient = GetAncient(GetOpposingTeam()).GetLocation();
    const out: Candidate[] = [];
    for (const e of enemies) {
        if (!e.alive || e.lastSeenLoc === null || e.lastSeenAge > TARGET_SEEN) continue;
        const loc = e.lastSeenLoc;
        const others: Vector[] = [];
        let alone = true;
        for (const o of enemies) {
            if (o.id === e.id || !o.alive || o.lastSeenLoc === null || o.lastSeenAge > TARGET_SEEN) continue;
            others.push(o.lastSeenLoc);
            if (Dist(o.lastSeenLoc, loc) <= TARGET_ALONE) alone = false;
        }
        if (!alone) continue;
        if (EnemyTowerNear(loc, TOWER_GAP_T1, 1) || EnemyTowerNear(loc, TOWER_GAP_T2, 2)) continue;
        if (Dist(loc, theirAncient) <= ENEMY_BASE_GAP) continue;
        const gather = GatherPoint(loc);
        if (gather === null) continue;
        const squad = PickSquad(holder, gather);
        if (squad === null) continue;
        let level = 0;
        for (const id of squad) {
            const u = ById(id);
            if (u !== null) level += u.GetLevel();
        }
        const score = Score(e, loc, others, level / squad.length);
        out.push({ info: e, loc, gather, squad, holderId: holder.GetPlayerID(), score });
    }
    return out;
}

function WeightedPick(list: Candidate[]): Candidate | null {
    let total = 0;
    for (const c of list) total += Math.max(c.score, 0.01);
    if (total <= 0) return null;
    let roll = Rng.Float(0, total);
    for (const c of list) {
        const w = Math.max(c.score, 0.01);
        if (roll < w) return c;
        roll -= w;
    }
    return list[list.length - 1];
}

/** Flag `persona`: a playmaker or hothead on the team makes smoke plans likelier. */
function RollChance(): number {
    if (!IsOn("persona")) return ROLL_P;
    for (const b of Bots()) {
        const p = Persona.Get(b);
        if (p === "playmaker" || p === "hothead") return ROLL_P_AGGRESSIVE;
    }
    return ROLL_P;
}

function TryStart(now: number): void {
    if (now < WINDOW_START || now > WINDOW_END || now - endedAt < cooldown) return;
    if (now < nextScan) return;
    nextScan = now + SCAN_GAP;
    if (now < nextRoll) return;
    if (BlockedWhy() !== null) return;
    const holder = Holder();
    if (holder === null) return;
    const list = Candidates(holder);
    if (list.length === 0) return;
    // A roll is spent only when a plan is possible, so the timing varies but plans still happen.
    nextRoll = now + ROLL_GAP * Rng.Float(0.7, 1.3);
    const p = RollChance();
    if (Rng.Float(0, 1) >= p) return;
    const c = WeightedPick(list);
    if (c === null) return;
    const targetName = GetSelectedHeroName(c.info.id).replace("npc_dota_hero_", "");
    plan = {
        targetId: c.info.id,
        targetName,
        squad: c.squad,
        holderId: c.holderId,
        gather: c.gather,
        targetLoc: c.loc,
        phase: "gather",
        since: now,
        waitFrom: -1,
        castOrderAt: -1,
        chargesAtOrder: 0,
        castAt: -1,
        engageAt: -1,
    };
    swap = NewSwap();
    Log("plan", plan, `score${c.score.toFixed(1)},p${p.toFixed(2)},n${list.length}`);
}

function Finish(event: "end" | "abort", why: string): void {
    if (plan === null) return;
    const p = plan;
    plan = null; // first, so a failing log cannot keep the plan alive
    endedAt = DotaTime();
    cooldown = Rng.Float(COOLDOWN_MIN, COOLDOWN_MAX);
    Log(event, p, why);
}

function Centroid(units: Unit[]): Vector | null {
    if (units.length === 0) return null;
    let x = 0;
    let y = 0;
    for (const u of units) {
        x += u.GetLocation().x;
        y += u.GetLocation().y;
    }
    return Vector(x / units.length, y / units.length, 0);
}

/**
 * Gather status, every GATHER_LOG_GAP s while gathering (diagnosis of plans that never cast):
 *   SMOKEGATHER team=2 t=1440 target=centaur holder=crystal_maiden slot=7 castable=0 here=2/3 clear=1
 *     members=crystal_maiden:m16:smoke:d850,earthshaker:m10:other:d2400,...    (mode, roamSub, distance to the gather point)
 */
function GatherLog(p: Plan, h: Unit, here: number, present: number, clear: boolean, castable: boolean): void {
    if (!Utils.DebugMode) return;
    const parts = Members(p).map(m => {
        const sub = (m as unknown as { roamSub?: string }).roamSub ?? "-";
        return `${Short(m)}:m${m.GetActiveMode()}:${sub}:d${Math.floor(Dist(m.GetLocation(), p.gather))}`;
    });
    print(
        `SMOKEGATHER team=${GetTeam()} t=${Math.floor(DotaTime())} target=${p.targetName} holder=${Short(h)} slot=${SmokeSlot(h)} castable=${castable ? 1 : 0} here=${here}/${present}/${p.squad.length} clear=${clear ? 1 : 0} members=${parts.join(",")}`
    );
}

function Members(p: Plan): Unit[] {
    const out: Unit[] = [];
    for (const id of p.squad) {
        const u = ById(id);
        if (u !== null) out.push(u);
    }
    return out;
}

function Step(now: number): void {
    const p = plan!;
    if (now - p.since > MAX_LIFE) return Finish("abort", "max_life");

    const info = EnemyInfoOf(p.targetId);
    if (!IsHeroAlive(p.targetId)) {
        if (p.phase === "move" || p.phase === "engage") {
            Log("kill", p, p.engageAt >= 0 ? `engage${Math.floor(now - p.engageAt)}` : "nocontact");
            return Finish("end", "kill");
        }
        return Finish("abort", "target_dead");
    }
    if (info !== null && info.visible && info.lastSeenLoc !== null) p.targetLoc = info.lastSeenLoc;
    const seenAge = info !== null ? info.lastSeenAge : 9999;

    // Squad: drop the dead (by IsHeroAlive: a hero out of the unit list for a moment, e.g. in Puck's
    // phase shift, stays; smoke game 12021154 aborted a plan the tick it started); abort on low health,
    // Roshan or a forced defence.
    p.squad = p.squad.filter(id => IsHeroAlive(id));
    const members = Members(p);
    const cast = p.castAt >= 0;
    if (p.squad.length < (cast ? 2 : SQUAD_MIN) || members.length === 0) return Finish("abort", "squad");
    for (const m of members) {
        if (jmz.GetHP(m) < ABORT_HP) return Finish("abort", "low_hp");
        if (m.GetActiveMode() === BotMode.Roshan) return Finish("abort", "roshan");
        if (InGroupDefence(m, true)) return Finish("abort", "defend");
    }
    const blocked = BlockedWhy();
    if (blocked !== null) return Finish("abort", blocked);
    const centre = Centroid(members)!;
    let near = 0;
    for (const m of members) if (Dist(m.GetLocation(), centre) <= OUTNUMBER_RADIUS) near++;
    if (EnemiesNear(centre, OUTNUMBER_RADIUS) - near >= OUTNUMBER) return Finish("abort", "outnumbered");

    const holder = ById(p.holderId);
    if (p.phase === "cast") {
        if (holder === null) return Finish("abort", "holder");
        // Cast: the modifier is on the holder, or a charge is gone (the last charge removes the item;
        // ev-742a-smoke: 14 casts were read as no_smoke because the item was checked first).
        const h = holder;
        const charges = SmokeCharges(h);
        if (h.HasModifier(SMOKE_MODIFIER) || charges < p.chargesAtOrder) {
            p.castAt = now;
            p.phase = "move";
            Log("cast", p, `by${Short(h)},${h.HasModifier(SMOKE_MODIFIER) ? "modifier" : "charge"}`);
            Log("move", p, `dist${Math.floor(Dist(centre, p.targetLoc))}`);
            return;
        }
        if (now - p.castOrderAt > CAST_CONFIRM) return Finish("abort", "cast_failed");
        return;
    }
    if (p.phase === "gather") {
        if (holder === null) return Finish("abort", "holder");
        if (SmokeSlot(holder) < 0) return Finish("abort", `no_smoke,slot${holder.FindItemSlot(SMOKE)}`);
        if (seenAge > GATHER_LOST) return Finish("abort", "lost");
    }

    if (p.phase === "gather") {
        const h = holder!;
        if (p.waitFrom < 0 && Dist(h.GetLocation(), p.gather) <= GATHER_ARRIVE) p.waitFrom = now;
        if (p.waitFrom >= 0 && now - p.waitFrom > GATHER_WAIT) return Finish("abort", "no_gather");
        if (now - p.since > GATHER_MAX) return Finish("abort", "no_gather");
        let here = 0;
        for (const m of members) if (Dist(m.GetLocation(), h.GetLocation()) <= CAST_GROUP) here++;
        const atPoint = Dist(h.GetLocation(), p.gather) <= GATHER_ARRIVE * 1.5;
        const clear = EnemiesNear(h.GetLocation(), CAST_CLEAR) === 0 && !EnemyTowerNear(h.GetLocation(), CAST_CLEAR, 1);
        const item = SmokeItem(h);
        const castable = item !== null && jmz.CanCastAbility(item);
        if (now - lastGatherLog >= GATHER_LOG_GAP) {
            lastGatherLog = now;
            GatherLog(p, h, here, members.length, clear, castable);
        }
        if (here >= SQUAD_MIN && (atPoint || here === p.squad.length) && clear && castable) {
            p.phase = "cast";
            p.castOrderAt = now;
            p.chargesAtOrder = SmokeCharges(h);
            Log("gather", p, `here${here}/${members.length},wait${Math.floor(now - p.since)}`);
        }
        return;
    }

    if (p.phase === "move") {
        if (info !== null && info.visible && info.lastSeenLoc !== null) {
            for (const m of members) {
                if (Dist(m.GetLocation(), info.lastSeenLoc) <= ENGAGE_RANGE) {
                    p.phase = "engage";
                    p.engageAt = now;
                    Log("engage", p, `after${Math.floor(now - p.castAt)}`);
                    return;
                }
            }
        }
        if (now - p.castAt > SMOKE_TIME) return Finish("abort", "smoke_expired");
        if (seenAge > LOST_TIME && now - p.castAt > LOST_TIME) return Finish("abort", "lost");
        return;
    }

    // engage
    if (now - p.engageAt > ENGAGE_TIME) return Finish("end", "engage_done");
}

function Update(): void {
    const now = DotaTime();
    if (now - updatedAt < UPDATE) return;
    updatedAt = now;
    if (plan === null) TryStart(now);
    else Step(now);
}

function InPlan(bot: Unit): boolean {
    return plan !== null && plan.squad.includes(bot.GetPlayerID());
}

/**
 * The main-inventory slot the smoke goes to: an empty one, else the cheapest item that no other module swaps
 * back in (team roam pulls clarity, flask, cheese, moon shard and refresher shard back from the backpack,
 * item_purchase moves wards and raindrops), else the cheapest movable item. Slots in `skip` (tried and
 * failed this plan) come last.
 */
function SwapTarget(bot: Unit, skip: number[]): [number, string] {
    let best = -1;
    let bestName = "";
    let bestKey = 1e12;
    for (let i = 0; i <= 5; i++) {
        const it = bot.GetItemInSlot(i);
        if (it === null || it === undefined) {
            if (!skip.includes(i)) return [i, "empty"];
            continue;
        }
        const name = it.GetName();
        if (NO_BACKPACK[name] === true || name === SMOKE) continue;
        let key = GetItemCost(name);
        if (PULLED_BACK[name] === true) key += 1e6;
        if (skip.includes(i)) key += 1e9;
        if (key < bestKey) {
            bestKey = key;
            best = i;
            bestName = name;
        }
    }
    return [best, bestName];
}

function SwapLog(bot: Unit, result: string, detail: string): void {
    if (!Utils.DebugMode || plan === null) return;
    print(`SMOKESWAP team=${GetTeam()} t=${Math.floor(DotaTime())} hero=${Short(bot)} target=${plan.targetName} result=${result} ${detail}`);
}

/**
 * The holder moves the smoke from the backpack into the main inventory as soon as the plan starts, retrying
 * (another target slot after a failure) until it is there. Logs the first result once per plan, and once if
 * the smoke later goes back to the backpack before the cast.
 */
function SwapIn(bot: Unit): void {
    const now = DotaTime();
    const slot = SmokeSlot(bot);
    if (slot < 0) return;
    if (slot <= 5) {
        if (swap.pending !== null) {
            if (!swap.logged) SwapLog(bot, "ok", `from=${swap.pending.from} to=${swap.pending.to} out=${swap.pending.out} tries=${swap.tries}`);
            swap.logged = true;
            swap.pending = null;
        }
        swap.inMain = true;
        return;
    }
    if (swap.inMain && !swap.backLogged) {
        swap.backLogged = true;
        SwapLog(bot, "moved_back", `slot=${slot}`);
    }
    swap.inMain = false;
    if (swap.pending !== null) {
        if (now - swap.pending.at < SWAP_CHECK) return;
        // Still in the backpack after SWAP_CHECK s: the swap did not happen.
        if (!swap.failLogged) {
            swap.failLogged = true;
            SwapLog(
                bot,
                "fail",
                `from=${swap.pending.from} to=${swap.pending.to} out=${swap.pending.out} now=${slot} enemies1000=${EnemiesNear(bot.GetLocation(), 1000)} tries=${swap.tries}`
            );
        }
        swap.skip.push(swap.pending.to);
        if (swap.skip.length >= 6) swap.skip = [];
        swap.pending = null;
    }
    const [to, out] = SwapTarget(bot, swap.skip);
    if (to < 0) return;
    // aba_global_overrides drops a swap within 11 s of the bot's last one (clarity, flask and ward swaps
    // keep that clock busy): the smoke swap goes through.
    (bot as unknown as { itemSwapTime?: number }).itemSwapTime = -999;
    swap.tries++;
    swap.pending = { from: slot, to, out, at: now };
    bot.ActionImmediate_SwapItems(slot, to);
}

/** Ability item usage (TP scroll): the bot is in a running smoke plan's squad. */
export function InSquad(bot: Unit): boolean {
    return InPlan(bot);
}

/**
 * Team roam's backpack swaps (clarity, flask, cheese, ...): skip them for the holder while the plan gathers
 * or casts, since they put the cheapest main item, the smoke, back into the backpack.
 */
export function KeepSmoke(bot: Unit): boolean {
    return plan !== null && (plan.phase === "gather" || plan.phase === "cast") && bot.GetPlayerID() === plan.holderId;
}

// ---------------------------------------------------------------------------------------------
// Entry points (called under pcall from mode_team_roam_generic and ability_item_usage_generic)

/** Team roam bid: PLAN_DESIRE while gathering, casting or walking; HIGH while engaging; else 0. */
export function Desire(bot: Unit): number {
    Update();
    if (!InPlan(bot) || !bot.IsAlive()) return 0;
    const p = plan!;
    return p.phase === "engage" ? ENGAGE_DESIRE : PLAN_DESIRE;
}

/**
 * Every team roam GetDesire, before any early return (help-core, help-ally): the holder of a gathering or
 * casting plan moves its smoke into the main inventory.
 */
export function ItemTick(bot: Unit): void {
    Update();
    if (plan === null || !bot.IsAlive() || bot.GetPlayerID() !== plan.holderId) return;
    if (plan.phase === "gather" || plan.phase === "cast") SwapIn(bot);
}

/** Ability item usage: the holder should use its smoke now. */
export function WantCast(bot: Unit): boolean {
    return plan !== null && plan.phase === "cast" && bot.GetPlayerID() === plan.holderId && !bot.HasModifier(SMOKE_MODIFIER);
}

function MoveTo(bot: Unit, loc: Vector): void {
    const id = bot.GetPlayerID();
    const now = DotaTime();
    if (lastMove[id] !== undefined && now - lastMove[id] < MOVE_GAP) return;
    lastMove[id] = now;
    bot.Action_MoveToLocation(loc);
}

export function Think(bot: Unit): void {
    if (plan === null || !InPlan(bot) || jmz.CanNotUseAction(bot)) return;
    const p = plan;
    const id = bot.GetPlayerID();
    const now = DotaTime();
    if (p.phase === "gather") {
        // Spread a little around the point by player id so the squad does not stack on one spot.
        const a = (id % 5) * 1.2566;
        const spot = Vector(p.gather.x + Math.cos(a) * 120, p.gather.y + Math.sin(a) * 120, p.gather.z);
        if (Dist(bot.GetLocation(), spot) > 150) MoveTo(bot, spot);
        return;
    }
    if (p.phase === "cast") {
        if (id === p.holderId) {
            const item = SmokeItem(bot);
            if (item !== null && jmz.CanCastAbility(item) && !bot.HasModifier(SMOKE_MODIFIER) && now - lastCast >= CAST_GAP) {
                lastCast = now;
                bot.Action_UseAbility(item as any);
            }
            return;
        }
        const holder = ById(p.holderId);
        if (holder !== null && Dist(bot.GetLocation(), holder.GetLocation()) > 400) MoveTo(bot, holder.GetLocation());
        return;
    }
    const info = EnemyInfoOf(p.targetId);
    const unit = info !== null && info.visible ? info.unit : null;
    if (p.phase === "engage" && unit !== null && !unit.IsNull() && unit.IsAlive()) {
        bot.SetTarget(unit);
        bot.Action_AttackUnit(unit, false);
        return;
    }
    // move (or engage with the target out of sight): walk together, the leaders a little ahead of the centre.
    const centre = Centroid(Members(p));
    if (centre === null || Dist(centre, p.targetLoc) < ENGAGE_RANGE) {
        MoveTo(bot, p.targetLoc);
        return;
    }
    const lead = Toward(centre, p.targetLoc, 600);
    if (Dist(bot.GetLocation(), p.targetLoc) > Dist(lead, p.targetLoc)) MoveTo(bot, p.targetLoc);
    else MoveTo(bot, lead);
}

InstallSwapTrace();
