/**
 * Vision work for the flagged team (flag `wards`): dewarding where we fight, push or defend, checking our towers
 * for enemy wards, a sentry stock on the supports, observers on the push / defend approach, and observer spots
 * that change from game to game. Why: in the user's human lobbies people ward deep and deward, and plain OHA
 * bots never hunt an enemy ward (ev-rel13..16, 128 games: sentries only re-covered our own dewarded spots;
 * the most used observer spot was warded in 92% / 80% of games per side).
 *
 * Called from (all under SafeCall / pcall):
 *   - mode_ward_generic (pos 4/5): Desire / Think run a plan (deward sentry or approach observer) ahead of OHA's
 *     own ward choice; ObserverSpot replaces OHA's closest-spot choice; PlantedObserver records a used spot.
 *   - mode_team_roam_generic (every bot): KillDesire / KillThink attack a revealed enemy ward within KILL_RANGE.
 *   - item_purchase_generic (pos 4/5): WantSentry keeps SENTRY_KEEP sentries after 8:00 while fewer than 6
 *     non-ward items need a main slot; Refill moves a backpack item into an empty main slot, or, when a
 *     ward in a main slot keeps a real item in the backpack, sells the ward at the fountain.
 *
 * Plans (one per bot, PLAN_DESIRE, at most PLAN_MAX s):
 *   1. push / defend (behavior/group PlanTarget, flag `group`): a sentry over an enemy ward or a likely spot within
 *      PATH_NEAR of the walk from the bot to the target (the bot within PLAN_REACH of the target);
 *   2. fight (after 8:00): 3+ allies within FIGHT_RADIUS of the bot and an enemy hero seen near them: a sentry
 *      within FIGHT_SPOT of their centre;
 *   3. approach observer: a push / defend target, the bot within PLAN_REACH, no allied observer within OBS_GAP of
 *      the target: an observer on a spot within PLAN_NEAR of the target;
 *   4. tower check, every TOWER_GAP_MIN-MAX s after 8:00, one bot of the team at a time: our lowest standing
 *      tower in the lane the enemy pressures most (enemy heroes seen within PRESSURE_NEAR in the last
 *      PRESSURE_SEEN s), else our nearest standing T1/T2; a sentry on an enemy ward or a likely spot within
 *      TOWER_NEAR of it.
 *   A sentry spot is skipped when an allied sentry is within SENTRY_GAP, when the team checked it in the last
 *   CHECK_MEMORY s, when 2+ enemy heroes were seen within DANGER_NEAR of it in the last DANGER_SEEN s, or when an
 *   enemy tower is within TOWER_DANGER. After the sentry goes down, the planter attacks what it reveals for up
 *   to KILL_PHASE s.
 *   Likely spots: every observer spot of aba_ward_utility's lists, both teams' (an enemy's defensive spots near
 *   its towers and offensive spots near ours are the spots it uses). With the cheat (WardCheat, below) the
 *   enemy wards listed by GetUnitList(UNIT_LIST_ENEMY_WARDS) come first, at their exact location.
 *   Safety (every plan, every think): alive, health >= MIN_HP, not retreating, no enemy hero visible within
 *   SAFE_NEAR, not hit by a hero in the last 3 s, not in a team fight, not attacking a hero. Retreat, attack
 *   and last-hit decisions win: the plan ends as soon as one of these fails.
 *
 * Observer spots (ObserverSpot): the candidates are OHA's available spots plus the pooled spots of both teams'
 * lists, within OBS_REACH (any distance before the horn), with no allied observer within OBS_SPREAD and no
 * visible enemy sentry within 1100; each weighs its situation value (push / defend approach, Roshan pits,
 * enemy half 0.5, enemy third only when ahead or pushing), a recency penalty for spots this team used and a
 * distance cost (behavior/wards_rules), and one is drawn with behavior/rng (seeded from real time, so not the
 * same every game), offset by up to JITTER units onto passable ground. The choice sticks until it is planted,
 * leaves the candidates or STICK s pass.
 *
 * WardCheat: Customize.Behavior.<Radiant|Dire>.WardCheat, else Customize.Behavior.WardCheat; default true. On, a
 * plan may target an enemy ward listed by the API even when our team cannot see it (only matters if the API
 * lists such wards; see WARDSEE in behavior/ward_trace). Printed once per team: WARDCHEAT team=2 on|off.
 *
 * Debug (Utils.DebugMode):
 *   DEWARD team=2 hero=lion t=1234 target=obs|sen|spot x= y= why=fight|tower|push|defend known=cheat|guess
 *   WARDKILL team=2 hero=lion t=1240 target=obs|sen
 *   WARDPLAN team=2 hero=lion t=1230 kind=sen|obs why=... x= y=   (a plan starts; ends: WARDPLAN ... end=<why>)
 */
import { BotMode, Item, Lane, Team, Tower, Unit, UnitType, Vector } from "bots/ts_libs/dota";
import * as jmz from "bots/FunLib/jmz_func";
import * as Utils from "bots/FunLib/utils";
// eslint-disable-next-line @typescript-eslint/no-var-requires
import Customize = require("bots/Customize/general");
import * as Rng from "./rng";
import * as Rules from "./wards_rules";
import * as WardTrace from "./ward_trace";
import * as Group from "./group";
import { IsOn } from "./flags";

const OBS = "npc_dota_observer_wards";
const SEN = "npc_dota_sentry_wards";
const PLAN_DESIRE = 0.8;
const KILL_DESIRE = 0.65;
const PLAN_MAX = 35;
const PLAN_REACH = 3000;
const PATH_NEAR = 1000;
const FIGHT_RADIUS = 2000;
const FIGHT_ENEMY = 2500;
const FIGHT_SPOT = 1200;
const OBS_GAP = 1600;
const TOWER_FROM = 8 * 60;
const TOWER_GAP_MIN = 120;
const TOWER_GAP_MAX = 180;
const TOWER_NEAR = 1600;
const TOWER_REACH = 6000;
const PRESSURE_NEAR = 3000;
const PRESSURE_SEEN = 10;
const SENTRY_GAP = 900;
const CHECK_MEMORY = 180;
const DANGER_NEAR = 1200;
const DANGER_SEEN = 5;
const TOWER_DANGER = 900;
const KILL_PHASE = 8;
const KILL_RANGE = 800;
const KILL_REVEAL = 1100; // the planter attacks revealed wards this close to its sentry
const SAFE_NEAR = 1200;
const MIN_HP = 0.5;
const KILL_MIN_HP = 0.4;
const CAST_NEAR = 450; // ward cast range 500
const SWAP_GAP = 3;
const STOW_MIN_COST = 400; // a backpack item this valuable stuck behind a main-slot ward gets the ward sold
const STUCK_SELL = 20; // s the ward must block the slot before it is sold
const SELL_RANGE = 200; // DistanceFromFountain for a sale, as OHA's own sell rule
const REFILL_PAUSE = 60; // s without Refill after two swaps that did not hold
const OBS_REACH = 3000; // OHA walks to a spot within 3200; minus JITTER so a jittered spot stays in reach
const OBS_SPREAD = 3200; // as OHA: no allied observer within 2 x vision
const ENEMY_SENTRY_NEAR = 1100;
const JITTER = 150;
const STICK = 45;
const USED_NEAR = 400;
const ROSHAN_FROM = 15 * 60;
const AHEAD_KILLS = 5;

interface SpotIn {
    location: Vector;
}
interface Wrapped {
    location: Vector;
    base: SpotIn;
    plant_time_obs: number;
    plant_time_sentry: number;
}
interface Plan {
    kind: "sen" | "obs";
    why: string;
    known: string;
    target: string; // obs | sen | spot
    loc: Vector;
    since: number;
    ordered: boolean;
    plantedAt: number;
    charges: number;
    tower: boolean;
}
interface Kill {
    ward: Unit;
    kind: string;
    at: number;
}

const plans: Record<number, Plan | undefined> = {};
const kills: Record<number, Kill | undefined> = {};
const swapAt: Record<number, number> = {};
const refillAt: Record<number, { item: string; at: number; from: string; ok: boolean | undefined } | undefined> = {};
const refillFails: Record<number, number> = {};
const slotsAt: Record<number, number> = {};
const stuckSince: Record<number, number | undefined> = {};
const sticky: Record<number, { spot: Wrapped; at: number } | undefined> = {};
const used: { x: number; y: number; t: number }[] = [];
const checked: { x: number; y: number; t: number }[] = [];
let towerOwner = -1;
let towerNextAt = -1;
let cheatLogged = false;
let pool: Vector[] | null = null;

function Short(u: Unit): string {
    return u.GetUnitName().replace("npc_dota_hero_", "");
}

function Dist(a: Vector, b: Vector): number {
    return Rules.Dist(a, b);
}

function Log(text: string): void {
    if (Utils.DebugMode) print(text);
}

export function CheatOn(): boolean {
    const behavior = Customize.Behavior;
    let on = true;
    if (behavior !== undefined) {
        const teamFlags = GetTeam() === Team.Radiant ? behavior.Radiant : behavior.Dire;
        if (teamFlags !== undefined && typeof teamFlags.WardCheat === "boolean") on = teamFlags.WardCheat;
        else if (typeof behavior.WardCheat === "boolean") on = behavior.WardCheat;
    }
    if (!cheatLogged) {
        cheatLogged = true;
        Log(`WARDCHEAT team=${GetTeam()} ${on ? "on" : "off"}`);
    }
    return on;
}

// ---------------------------------------------------------------------------------------------
// World reads

function KindOf(u: Unit): string {
    const n = u.GetUnitName();
    if (n === OBS) return "obs";
    if (n === SEN) return "sen";
    return "";
}

function Wards(type: UnitType, kind: string): Unit[] {
    const out: Unit[] = [];
    for (const w of GetUnitList(type)) {
        if (w !== null && w !== undefined && !w.IsNull() && (kind === "" ? KindOf(w) !== "" : KindOf(w) === kind)) out.push(w);
    }
    return out;
}

function NearAny(list: Unit[], loc: Vector, radius: number): boolean {
    for (const u of list) if (GetUnitToLocationDistance(u, loc) <= radius) return true;
    return false;
}

/** Enemy heroes seen in the last `seen` s: their last known spots. */
function EnemySpots(seen: number): Vector[] {
    const out: Vector[] = [];
    for (const id of GetTeamPlayers(GetOpposingTeam())) {
        if (!IsHeroAlive(id)) continue;
        const info = GetHeroLastSeenInfo(id);
        const i = info !== undefined && info !== null ? info[0] : undefined;
        if (i !== undefined && i !== null && i.time_since_seen <= seen) out.push(i.location);
    }
    return out;
}

function Danger(loc: Vector): boolean {
    let n = 0;
    for (const e of EnemySpots(DANGER_SEEN)) if (Dist(e, loc) <= DANGER_NEAR) n++;
    if (n >= 2) return true;
    for (const b of GetUnitList(UnitType.EnemyBuildings)) {
        if (b !== null && b !== undefined && b.IsTower() && b.IsAlive() && GetUnitToLocationDistance(b, loc) <= TOWER_DANGER) return true;
    }
    return false;
}

function VisibleEnemyNear(bot: Unit, radius: number): boolean {
    for (const h of bot.GetNearbyHeroes(radius, true, BotMode.None)) {
        if (jmz.IsValidHero(h) && !jmz.IsSuspiciousIllusion(h)) return true;
    }
    return false;
}

function Safe(bot: Unit, minHp: number): string {
    if (!bot.IsAlive()) return "dead";
    if (jmz.GetHP(bot) < minHp) return "hp";
    if (bot.GetActiveMode() === BotMode.Retreat || jmz.IsRetreating(bot)) return "retreat";
    if (VisibleEnemyNear(bot, SAFE_NEAR)) return "enemy";
    if (bot.WasRecentlyDamagedByAnyHero(3)) return "hit";
    if (jmz.IsInTeamFight(bot, 1500)) return "fight";
    if (bot.GetActiveMode() === BotMode.Attack) return "attack";
    return "";
}

function Pool(): Vector[] {
    return pool !== null ? pool : [];
}

/** Every observer spot of aba_ward_utility's lists (both teams), deduplicated; built once from the first call. */
function BuildPool(spots: SpotIn[] | undefined): void {
    if (pool !== null || spots === undefined) return;
    const out: Vector[] = [];
    for (const s of spots) {
        const l = s !== undefined && s !== null ? s.location : undefined;
        if (l === undefined || l === null || l.y === undefined || l.y === 0 || l.x === 0) continue; // a broken Vector(x - y) entry
        let dup = false;
        for (const o of out) {
            if (Dist(o, l) < 150) {
                dup = true;
                break;
            }
        }
        if (!dup && IsLocationPassable(l)) out.push(l);
    }
    pool = out;
}

function LastUsed(loc: Vector): number | undefined {
    let last: number | undefined = undefined;
    for (const u of used) if (Rules.Dist(u, loc) <= USED_NEAR && (last === undefined || u.t > last)) last = u.t;
    return last;
}

function Checked(loc: Vector, now: number): boolean {
    for (const c of checked) if (now - c.t < CHECK_MEMORY && Rules.Dist(c, loc) <= 500) return true;
    return false;
}

function Ahead(): boolean {
    return jmz.GetNumOfTeamTotalKills(false) - jmz.GetNumOfTeamTotalKills(true) >= AHEAD_KILLS;
}

function PlanTarget(): { kind: "push" | "defend"; lane: Lane; loc: Vector } | null {
    if (!IsOn("group")) return null;
    return Group.PlanTarget();
}

// ---------------------------------------------------------------------------------------------
// Items

interface Held {
    item: Item;
    slot: number;
    dispenser: boolean;
}

function FindWard(bot: Unit, kind: "obs" | "sen"): Held | null {
    const name = kind === "obs" ? "item_ward_observer" : "item_ward_sentry";
    for (let i = 0; i <= 8; i++) {
        const it = bot.GetItemInSlot(i);
        if (it === null || it === undefined) continue;
        const n = it.GetName();
        if (n === name) return { item: it, slot: i, dispenser: false };
        if (n === "item_ward_dispenser") {
            const [ok, c] = pcall(() => (kind === "obs" ? it.GetCurrentCharges() : it.GetSecondaryCharges()));
            if (!ok || (c as number) > 0) return { item: it, slot: i, dispenser: true };
        }
    }
    return null;
}

function SentryCount(bot: Unit): number {
    let n = 0;
    for (let i = 0; i <= 16; i++) {
        const it = bot.GetItemInSlot(i);
        if (it === null || it === undefined) continue;
        const name = it.GetName();
        if (name === "item_ward_sentry") n += it.GetCurrentCharges();
        else if (name === "item_ward_dispenser") {
            const [ok, c] = pcall(() => it.GetSecondaryCharges());
            if (ok) n += c as number;
        }
    }
    return n;
}

function WardCharges(h: Held, kind: "obs" | "sen"): number {
    const [ok, c] = pcall(() => (h.dispenser && kind === "sen" ? h.item.GetSecondaryCharges() : h.item.GetCurrentCharges()));
    return ok ? (c as number) : 0;
}

const NO_SWAP: Record<string, boolean> = {
    item_smoke_of_deceit: true,
    item_ward_observer: true,
    item_ward_sentry: true,
    item_ward_dispenser: true,
    item_gem: true,
    item_aegis: true,
    item_cheese: true,
    item_rapier: true,
    item_tpscroll: true,
};

/** A ward in the backpack goes to the main inventory (an empty slot, else the cheapest swappable item). */
function SwapIn(bot: Unit, h: Held): void {
    if (h.slot <= 5) return;
    const id = bot.GetPlayerID();
    const now = DotaTime();
    if (swapAt[id] !== undefined && now - swapAt[id] < SWAP_GAP) return;
    let best = -1;
    let bestCost = 1e9;
    for (let i = 0; i <= 5; i++) {
        const it = bot.GetItemInSlot(i);
        if (it === null || it === undefined) {
            best = i;
            break;
        }
        const n = it.GetName();
        if (NO_SWAP[n] === true) continue;
        const c = GetItemCost(n);
        if (c < bestCost) {
            bestCost = c;
            best = i;
        }
    }
    if (best < 0) return;
    swapAt[id] = now;
    bot.ActionImmediate_SwapItems(h.slot, best);
}

const WARD_ITEM: Record<string, boolean> = { item_ward_observer: true, item_ward_sentry: true, item_ward_dispenser: true };

/** Items in slots 0-8 that are not wards: what needs a main slot of its own. */
function RealItems(bot: Unit): number {
    let n = 0;
    for (let i = 0; i <= 8; i++) {
        const it = bot.GetItemInSlot(i);
        if (it !== null && it !== undefined && WARD_ITEM[it.GetName()] !== true) n++;
    }
    return n;
}

/**
 * item_purchase_generic (pos 4/5, OHA's own sentry / observer buys): false while 6 items worth STOW_MIN_COST need a
 * main slot, since a new ward would push one into the backpack (the engine keeps wards in main slots). Without
 * this, OHA bought a sentry a minute after Refill sold one (smoke-wsell1, Earthshaker 26:43 -> 27:43).
 */
export function RoomForWard(bot: Unit): boolean {
    let n = 0;
    for (let i = 0; i <= 8; i++) {
        const it = bot.GetItemInSlot(i);
        if (it === null || it === undefined) continue;
        const name = it.GetName();
        if (WARD_ITEM[name] !== true && !name.startsWith("item_recipe") && GetItemCost(name) >= STOW_MIN_COST) n++;
    }
    return n < 6;
}

/**
 * item_purchase_generic (pos 4/5): an empty main slot takes the most valuable backpack item (not a ward, recipe or
 * smoke). Why: in the 2026-12-06 human lobbies 6 of 6 supports ended with a sentry in a main slot and 5 of 6 with
 * Glimmer Cape (also Force Staff, Urn, Halberd) in the backpack. The engine keeps a bot's wards in the main
 * inventory (a ward swapped to the backpack was back within 15 s, smoke-wardswap), so the sentry stock pushed
 * real items out; nothing brought them back once the stack was used up.
 */
export function Refill(bot: Unit): void {
    const id = bot.GetPlayerID();
    const now = DotaTime();
    // Slot layout once a minute, to see a ward holding a main slot over a real backpack item.
    if (Utils.DebugMode && (slotsAt[id] === undefined || now - slotsAt[id] >= 60)) {
        slotsAt[id] = now;
        const names: string[] = [];
        for (let i = 0; i <= 8; i++) {
            const it = bot.GetItemInSlot(i);
            names.push(it === null || it === undefined ? "-" : it.GetName().replace("item_", ""));
        }
        Log(`WARDSLOTS team=${GetTeam()} hero=${Short(bot)} t=${Math.floor(now)} main=${names.slice(0, 6).join(",")} bp=${names.slice(6).join(",")}`);
    }
    // Result of the last swap, read a think later (FindItemSlot right after ActionImmediate_SwapItems still sees
    // the old slots: every 12-10 lobby WARDREFILL line said ok=false).
    const last = refillAt[id];
    if (last !== undefined && last.ok === undefined && now - last.at >= 1) {
        last.ok = bot.FindItemSlot(last.item) <= 5;
        if (!last.ok) refillFails[id] = (refillFails[id] ?? 0) + 1;
        else refillFails[id] = 0;
        Log(`WARDREFILL team=${GetTeam()} hero=${Short(bot)} t=${Math.floor(now)} item=${last.item} from=${last.from} ok=${last.ok}`);
    }
    // A swap that does not hold (the engine moving the ward back) twice in a row: stop trying for a while.
    if ((refillFails[id] ?? 0) >= 2) {
        if (last !== undefined && now - last.at < REFILL_PAUSE) return;
        refillFails[id] = 0;
    }
    if (swapAt[id] !== undefined && now - swapAt[id] < SWAP_GAP) return;
    let empty = -1;
    let ward = -1;
    for (let i = 0; i <= 5; i++) {
        const it = bot.GetItemInSlot(i);
        if (it === null || it === undefined) {
            empty = i;
            break;
        }
        if (ward < 0 && WARD_ITEM[it.GetName()] === true) ward = i;
    }
    let best = -1;
    let bestValue = 0;
    for (let i = 6; i <= 8; i++) {
        const it = bot.GetItemInSlot(i);
        if (it === null || it === undefined) continue;
        const n = it.GetName();
        if (NO_SWAP[n] === true || n.startsWith("item_recipe")) continue;
        const v = GetItemCost(n);
        if (v > bestValue) {
            bestValue = v;
            best = i;
        }
    }
    if (empty >= 0) {
        stuckSince[id] = undefined;
        if (best < 0) return;
        const name = bot.GetItemInSlot(best)!.GetName();
        swapAt[id] = now;
        refillAt[id] = { item: name, at: now, from: "empty", ok: undefined };
        bot.ActionImmediate_SwapItems(best, empty);
        return;
    }
    // No empty main slot, a ward in one and a real item in the backpack. A script swap does not hold (the engine
    // put the ward back within a second, 13 of 14 swaps in smoke-wstow5), and OHA's stow needs an empty backpack
    // slot, so this lasted to the end of the 12-10 lobbies (WD observer over Force Staff + Glimmer, Dazzle sentry
    // over Tranquils). Sell the ward at the fountain once it has blocked the slot for STUCK_SELL s.
    if (ward < 0 || best < 0 || bestValue < STOW_MIN_COST) {
        stuckSince[id] = undefined;
        return;
    }
    if (stuckSince[id] === undefined) stuckSince[id] = now;
    if (now - stuckSince[id]! < STUCK_SELL || bot.DistanceFromFountain() > SELL_RANGE) return;
    const wardItem = bot.GetItemInSlot(ward)!;
    const wardName = wardItem.GetName();
    const keep = bot.GetItemInSlot(best)!.GetName();
    swapAt[id] = now;
    stuckSince[id] = undefined;
    bot.ActionImmediate_SellItem(wardItem);
    Log(`WARDSELL team=${GetTeam()} hero=${Short(bot)} t=${Math.floor(now)} ward=${wardName} for=${keep}`);
}

// ---------------------------------------------------------------------------------------------
// Observer spot choice (replaces OHA's closest spot)

function SpotCtx(bot: Unit): Rules.SpotCtx {
    const now = DotaTime();
    const plan = PlanTarget();
    const roshan: Vector[] = [];
    if (now >= ROSHAN_FROM && jmz.IsRoshanAlive()) {
        roshan.push(Utils.RadiantRoshanLoc);
        roshan.push(Utils.DireRoshanLoc);
    }
    return { team: GetTeam(), from: bot.GetLocation(), ahead: Ahead() || (plan !== null && plan.kind === "push"), plan: plan !== null ? plan.loc : null, roshan, now };
}

function ObsOk(loc: Vector, allied: Unit[], enemySentries: Unit[]): boolean {
    return !NearAny(allied, loc, OBS_SPREAD) && !NearAny(enemySentries, loc, ENEMY_SENTRY_NEAR);
}

function Jitter(base: Vector): Vector {
    const d = Rng.Direction(Rng.Float(0, JITTER));
    const l = Vector(base.x + d.x, base.y + d.y, base.z);
    return IsLocationPassable(l) ? l : base;
}

/**
 * The observer spot for this bot: a weighted random draw among OHA's available spots and the pooled spots.
 * Returns a spot table for mode_ward_generic (location jittered, `base` the list entry), or null.
 */
export function ObserverSpot(bot: Unit, avail: SpotIn[], all: SpotIn[]): Wrapped | null {
    BuildPool(all);
    const id = bot.GetPlayerID();
    const now = DotaTime();
    const allied = Wards(UnitType.AlliedWards, "obs");
    const enemySentries = Wards(UnitType.EnemyWards, "sen");
    const pre = now < 0;
    const cands: SpotIn[] = [];
    for (const s of avail) {
        if (s !== undefined && s !== null && s.location !== undefined && ObsOk(s.location, allied, enemySentries)) cands.push(s);
    }
    if (!pre) {
        for (const l of Pool()) {
            let dup = false;
            for (const c of cands) {
                if (Dist(c.location, l) < 300) {
                    dup = true;
                    break;
                }
            }
            const last = LastUsed(l);
            if (!dup && (last === undefined || now - last > 360) && ObsOk(l, allied, enemySentries)) cands.push({ location: l });
        }
    }
    const reach: SpotIn[] = [];
    for (const c of cands) if (pre || GetUnitToLocationDistance(bot, c.location) <= OBS_REACH) reach.push(c);

    const st = sticky[id];
    if (st !== undefined && now - st.at <= STICK) {
        for (const c of reach) {
            if (Dist(c.location, st.spot.base.location) < 1) return st.spot;
        }
    }
    sticky[id] = undefined;
    if (reach.length === 0) return null;

    const ctx = SpotCtx(bot);
    const weights = reach.map(c => (pre ? 1 : Rules.SpotWeight(c.location, LastUsed(c.location), ctx)));
    const [i, rank] = Rules.PickWeighted(weights, Rng.Float(0, 1));
    if (i < 0) return null;
    const base = reach[i];
    let n = 0;
    for (const w of weights) if (w > 0) n++;
    const spot: Wrapped = { location: Jitter(base.location), base, plant_time_obs: 0, plant_time_sentry: 0 };
    sticky[id] = { spot, at: now };
    WardTrace.NotePick(id, rank, n);
    return spot;
}

/** mode_ward_generic placed an observer on `spot` (a spot from ObserverSpot). */
export function PlantedObserver(_bot: Unit, spot: Wrapped): void {
    const l = spot.base !== undefined ? spot.base.location : spot.location;
    const now = DotaTime();
    // mode_ward_generic orders the cast every think while in range: one record per spot per few seconds.
    const last = used.length > 0 ? used[used.length - 1] : undefined;
    if (last !== undefined && Rules.Dist(last, l) < 1 && now - last.t < 5) return;
    used.push({ x: l.x, y: l.y, t: now });
}

// ---------------------------------------------------------------------------------------------
// Plans (deward sentries, approach observers)

interface Cand {
    loc: Vector;
    known: string;
    target: string;
}

/** A sentry target near an area: a listed enemy ward (cheat) first, else the likely spot nearest the centre. */
function SentryTarget(bot: Unit, near: (l: Vector) => boolean, centre: Vector): Cand | null {
    const now = DotaTime();
    const ourSentries = Wards(UnitType.AlliedWards, "sen");
    if (CheatOn()) {
        let best: Cand | null = null;
        let bestD = 1e9;
        for (const w of Wards(UnitType.EnemyWards, "")) {
            const l = w.GetLocation();
            if (!near(l) || NearAny(ourSentries, l, SENTRY_GAP) || Checked(l, now) || Danger(l)) continue;
            if (jmz.CanBeAttacked(w)) continue; // already revealed: KillDesire takes it
            const d = GetUnitToLocationDistance(bot, l);
            if (d < bestD) {
                bestD = d;
                best = { loc: l, known: "cheat", target: KindOf(w) };
            }
        }
        if (best !== null) return best;
    }
    let best: Cand | null = null;
    let bestD = 1e9;
    for (const l of Pool()) {
        if (!near(l) || NearAny(ourSentries, l, SENTRY_GAP) || Checked(l, now) || Danger(l)) continue;
        const d = Dist(l, centre);
        if (d < bestD) {
            bestD = d;
            best = { loc: l, known: "guess", target: "spot" };
        }
    }
    return best;
}

function OurTowers(): { unit: Unit; lane: Lane; tier: number }[] {
    const out: { unit: Unit; lane: Lane; tier: number }[] = [];
    const lanes: [Lane, Tower[]][] = [
        [Lane.Top, [Tower.Top1, Tower.Top2, Tower.Top3]],
        [Lane.Mid, [Tower.Mid1, Tower.Mid2, Tower.Mid3]],
        [Lane.Bot, [Tower.Bot1, Tower.Bot2, Tower.Bot3]],
    ];
    for (const [lane, list] of lanes) {
        for (let i = 0; i < list.length; i++) {
            const t = GetTower(GetTeam(), list[i]);
            if (t !== null && t !== undefined && !t.IsNull() && t.IsAlive()) {
                out.push({ unit: t, lane, tier: i + 1 });
                break; // the lowest standing tower of the lane
            }
        }
    }
    return out;
}

/** The tower to check: the lane the enemy pressures most, else our nearest standing T1/T2. */
function TowerToCheck(bot: Unit): Unit | null {
    const towers = OurTowers();
    const enemies = EnemySpots(PRESSURE_SEEN);
    let best: Unit | null = null;
    let bestN = 0;
    for (const t of towers) {
        let n = 0;
        for (const e of enemies) if (GetUnitToLocationDistance(t.unit, e) <= PRESSURE_NEAR) n++;
        if (n > bestN) {
            bestN = n;
            best = t.unit;
        }
    }
    if (best !== null) return best;
    let bestD = TOWER_REACH;
    for (const t of towers) {
        if (t.tier > 2) continue;
        const d = GetUnitToUnitDistance(bot, t.unit);
        if (d < bestD) {
            bestD = d;
            best = t.unit;
        }
    }
    return best;
}

function Start(bot: Unit, p: Plan): number {
    plans[bot.GetPlayerID()] = p;
    checked.push({ x: p.loc.x, y: p.loc.y, t: DotaTime() });
    Log(`WARDPLAN team=${GetTeam()} hero=${Short(bot)} t=${Math.floor(DotaTime())} kind=${p.kind} why=${p.why} x=${Math.floor(p.loc.x)} y=${Math.floor(p.loc.y)}`);
    return PLAN_DESIRE;
}

function End(bot: Unit, why: string): number {
    const id = bot.GetPlayerID();
    const p = plans[id];
    if (p !== undefined) {
        if (p.tower && towerOwner === id) towerOwner = -1;
        Log(`WARDPLAN team=${GetTeam()} hero=${Short(bot)} t=${Math.floor(DotaTime())} kind=${p.kind} why=${p.why} end=${why}`);
    }
    plans[id] = undefined;
    return 0;
}

function NewPlan(kind: "sen" | "obs", why: string, c: Cand, tower: boolean): Plan {
    return { kind, why, known: c.known, target: c.target, loc: c.loc, since: DotaTime(), ordered: false, plantedAt: -1, charges: -1, tower };
}

function ConsiderPlans(bot: Unit): number {
    const now = DotaTime();
    const me = bot.GetLocation();
    const sentry = FindWard(bot, "sen");
    const target = PlanTarget();

    if (sentry !== null && target !== null && Dist(me, target.loc) <= PLAN_REACH) {
        const c = SentryTarget(bot, l => Rules.DistToSegment(l, me, target.loc) <= PATH_NEAR, target.loc);
        if (c !== null) return Start(bot, NewPlan("sen", target.kind, c, false));
    }

    if (sentry !== null && now >= TOWER_FROM) {
        const allies: Vector[] = [];
        for (const h of GetUnitList(UnitType.AlliedHeroes)) {
            if (h !== null && h !== undefined && h.IsAlive() && !h.IsIllusion()) allies.push(h.GetLocation());
        }
        const enemies = EnemySpots(DANGER_SEEN);
        if (Rules.FightLikely(allies, me, enemies, FIGHT_RADIUS, FIGHT_ENEMY)) {
            const centre = Rules.Centroid(allies, me, FIGHT_RADIUS);
            const cv = Vector(centre.x, centre.y, me.z);
            const c = SentryTarget(bot, l => Dist(l, cv) <= FIGHT_SPOT, cv);
            if (c !== null) return Start(bot, NewPlan("sen", "fight", c, false));
        }
    }

    const obs = FindWard(bot, "obs");
    if (obs !== null && target !== null && Dist(me, target.loc) <= PLAN_REACH) {
        const allied = Wards(UnitType.AlliedWards, "obs");
        if (!NearAny(allied, target.loc, OBS_GAP)) {
            const enemySentries = Wards(UnitType.EnemyWards, "sen");
            const ctx = SpotCtx(bot);
            const cands: Vector[] = [];
            const weights: number[] = [];
            for (const l of Pool()) {
                if (Dist(l, target.loc) > Rules.PLAN_NEAR || NearAny(allied, l, OBS_GAP) || NearAny(enemySentries, l, ENEMY_SENTRY_NEAR) || Danger(l)) continue;
                cands.push(l);
                weights.push(Rules.SpotWeight(l, LastUsed(l), ctx));
            }
            const [i, rank] = Rules.PickWeighted(weights, Rng.Float(0, 1));
            if (i >= 0) {
                let n = 0;
                for (const w of weights) if (w > 0) n++;
                WardTrace.NotePick(bot.GetPlayerID(), rank, n);
                used.push({ x: cands[i].x, y: cands[i].y, t: now });
                return Start(bot, NewPlan("obs", "approach", { loc: Jitter(cands[i]), known: "-", target: "spot" }, false));
            }
        }
    }

    if (sentry !== null && now >= TOWER_FROM) {
        if (towerNextAt < 0) towerNextAt = TOWER_FROM + Rng.Float(0, 60);
        if (now >= towerNextAt && towerOwner < 0) {
            towerNextAt = now + Rng.Float(TOWER_GAP_MIN, TOWER_GAP_MAX);
            const t = TowerToCheck(bot);
            if (t !== null) {
                const tl = t.GetLocation();
                const c = SentryTarget(bot, l => Dist(l, tl) <= TOWER_NEAR, tl);
                if (c !== null) {
                    towerOwner = bot.GetPlayerID();
                    return Start(bot, NewPlan("sen", "tower", c, true));
                }
            }
        }
    }
    return 0;
}

/** mode_ward_generic (pos 4/5, flag `wards`): PLAN_DESIRE while a plan runs, else 0 (OHA's ward choice runs). */
export function Desire(bot: Unit, all: SpotIn[]): number {
    BuildPool(all);
    CheatOn();
    CheckKill(bot);
    const id = bot.GetPlayerID();
    const p = plans[id];
    const unsafe = Safe(bot, MIN_HP);
    if (p !== undefined) {
        if (unsafe !== "") return End(bot, unsafe);
        if (DotaTime() - p.since > PLAN_MAX) return End(bot, "timeout");
        if (p.plantedAt < 0 && Danger(p.loc)) return End(bot, "danger");
        if (p.plantedAt >= 0) {
            if (DotaTime() - p.plantedAt > KILL_PHASE || RevealedNear(p.loc) === null) {
                if (DotaTime() - p.plantedAt > 1.5) return End(bot, "done");
            }
            return PLAN_DESIRE;
        }
        if (FindWard(bot, p.kind) === null && !p.ordered) return End(bot, "noitem");
        return PLAN_DESIRE;
    }
    if (unsafe !== "" || jmz.GetPosition(bot) < 4 || DotaTime() < 0) return 0;
    return ConsiderPlans(bot);
}

function RevealedNear(loc: Vector): Unit | null {
    let best: Unit | null = null;
    let bestD = KILL_REVEAL;
    for (const w of Wards(UnitType.EnemyWards, "")) {
        if (!jmz.CanBeAttacked(w)) continue;
        const d = GetUnitToLocationDistance(w, loc);
        if (d <= bestD) {
            bestD = d;
            best = w;
        }
    }
    return best;
}

function Attack(bot: Unit, w: Unit): void {
    const id = bot.GetPlayerID();
    const k = kills[id];
    if (k === undefined || k.ward !== w) kills[id] = { ward: w, kind: KindOf(w), at: DotaTime() };
    else k.at = DotaTime();
    bot.Action_AttackUnit(w, false);
}

/** WARDKILL: the ward this bot attacked in the last 3 s is gone (null or dead, not just hidden). */
function CheckKill(bot: Unit): void {
    const id = bot.GetPlayerID();
    const k = kills[id];
    if (k === undefined) return;
    const [ok, alive] = pcall(() => !k.ward.IsNull() && k.ward.IsAlive());
    if (ok && alive === true) {
        if (DotaTime() - k.at > 3) kills[id] = undefined;
        return;
    }
    if (DotaTime() - k.at <= 3) Log(`WARDKILL team=${GetTeam()} hero=${Short(bot)} t=${Math.floor(DotaTime())} target=${k.kind}`);
    kills[id] = undefined;
}

export function Think(bot: Unit): void {
    const id = bot.GetPlayerID();
    const p = plans[id];
    if (p === undefined || jmz.CanNotUseAction(bot)) return;
    if (p.plantedAt >= 0) {
        const w = RevealedNear(p.loc);
        if (w !== null) Attack(bot, w);
        return;
    }
    const h = FindWard(bot, p.kind);
    if (h === null) {
        if (p.ordered) p.plantedAt = DotaTime();
        return;
    }
    const charges = WardCharges(h, p.kind);
    if (p.ordered && p.charges >= 0 && charges < p.charges) {
        p.plantedAt = DotaTime();
        return;
    }
    SwapIn(bot, h);
    if (GetUnitToLocationDistance(bot, p.loc) > CAST_NEAR) {
        bot.Action_MoveToLocation(p.loc);
        return;
    }
    if (h.slot > 5 || !jmz.CanCastAbility(h.item)) return;
    if (h.dispenser) {
        const obsMode = h.item.GetToggleState();
        if ((p.kind === "obs") !== obsMode) {
            bot.Action_UseAbilityOnEntity(h.item, bot);
            return;
        }
    }
    bot.Action_UseAbilityOnLocation(h.item, p.loc);
    if (!p.ordered) {
        p.ordered = true;
        p.charges = charges;
        if (p.kind === "sen") {
            Log(
                `DEWARD team=${GetTeam()} hero=${Short(bot)} t=${Math.floor(DotaTime())} target=${p.target} x=${Math.floor(p.loc.x)} y=${Math.floor(p.loc.y)} why=${p.why} known=${p.known}`
            );
        }
    }
}

// ---------------------------------------------------------------------------------------------
// Any bot: attack a revealed enemy ward (team roam)

const killTarget: Record<number, Unit | undefined> = {};

export function KillDesire(bot: Unit): number {
    CheckKill(bot);
    const id = bot.GetPlayerID();
    killTarget[id] = undefined;
    if (Safe(bot, KILL_MIN_HP) !== "" || bot.IsDisarmed()) return 0;
    let best: Unit | null = null;
    let bestD = KILL_RANGE;
    for (const w of Wards(UnitType.EnemyWards, "")) {
        if (!jmz.CanBeAttacked(w)) continue;
        const d = GetUnitToUnitDistance(bot, w);
        if (d > bestD) continue;
        const l = w.GetLocation();
        let tower = false;
        for (const b of GetUnitList(UnitType.EnemyBuildings)) {
            if (b !== null && b !== undefined && b.IsTower() && b.IsAlive() && GetUnitToLocationDistance(b, l) <= TOWER_DANGER) tower = true;
        }
        if (tower) continue;
        bestD = d;
        best = w;
    }
    if (best === null) return 0;
    killTarget[id] = best;
    return KILL_DESIRE;
}

export function KillThink(bot: Unit): void {
    const w = killTarget[bot.GetPlayerID()];
    if (w === undefined || jmz.CanNotUseAction(bot) || !jmz.CanBeAttacked(w)) return;
    Attack(bot, w);
}

// ---------------------------------------------------------------------------------------------
// Sentry stock (item_purchase_generic)

/** True when the support should buy a sentry now. `need`: gold to hold for the buy (buyback reserve included). */
export function WantSentry(bot: Unit, gold: number, need: number, courierBusy: boolean): boolean {
    // A ward always takes a main slot (the engine keeps wards there), so stock sentries only while fewer than 6
    // other items need one: with 6, a sentry would push Glimmer / Force Staff into the backpack.
    const free = RealItems(bot) < 6;
    const cost = GetItemCost("item_ward_sentry");
    return Rules.WantSentry({
        now: DotaTime(),
        pos: jmz.GetPosition(bot),
        charges: SentryCount(bot),
        gold,
        cost,
        need,
        stock: GetItemStockCount("item_ward_sentry"),
        freeSlot: free,
        courierBusy,
    });
}
