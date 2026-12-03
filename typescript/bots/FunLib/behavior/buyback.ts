/**
 * Late-game buyback (flag `buyback`).
 *
 * Human lobbies of 2026-11-20 (console.9098056290 / 9098166020): the bots lost two ~60-minute games with
 * 5-18k unspent gold each, after dying 40-70 times. Plain OHA's BuybackUsageComplement
 * (ability_item_usage_generic.lua) buys back in three narrow cases, and its ancient case compares
 * `ancient:GetHealth() < 0.8` (absolute hp), so it never fires. This module replaces that decision
 * for the flagged team:
 *   - ancient: an enemy hero is next to our ancient (any time, respawn left >= MIN_LEFT_ANCIENT).
 *   - base:    after BASE_FROM, 2+ enemy heroes are in our base (near a tier-3/tier-4 tower, barracks
 *              or the ancient) and fewer of us are alive in the base than them. A bot that bought back
 *              stands in the fountain and counts as a defender, so the next bot only buys when still short.
 *   - fight:   after FIGHT_FROM, an ally fight (2+ allies and 2+ enemies within FIGHT_RADIUS of an
 *              ally) we are not losing on numbers, close to our ancient or with a ready TP / Travel Boots.
 *              At most FIGHT_MAX fight buybacks per FIGHT_WINDOW s for the team.
 * Every case needs at least MIN_LEFT s of respawn left, so a bot about to respawn keeps its gold.
 *
 * ReserveCost keeps the buyback gold in hand after RESERVE_FROM (or level RESERVE_LEVEL), so a late
 * death does not find the bot broke after a purchase.
 *
 * Respawn time: GetRespawnTime() is read at death and again later; when it goes down it is the time
 * left, otherwise the time left is the first value minus the time since death.
 *
 * Team state (the fight buyback count) lives here: required modules are shared by a team's bots.
 *
 * Debug (Utils.DebugMode), one line per buyback, and at most once per 10 s per dead hero why not:
 *   BUYBACK team=2 hero=npc_dota_hero_axe t=2345 why=base left=52 cost=2100 gold=6400 enemies=3 allies=1
 *   BUYBACKNO team=2 hero=npc_dota_hero_axe t=2345 why=no_threat left=52 cost=2100 gold=6400
 */
import { Tower, Barracks, Unit, UnitType, Vector } from "bots/ts_libs/dota";
import * as Utils from "bots/FunLib/utils";

const BASE_FROM = 20 * 60;
const FIGHT_FROM = 30 * 60;
const RESERVE_FROM = 30 * 60;
const RESERVE_LEVEL = 20;
const MIN_LEFT = 20;
const MIN_LEFT_ANCIENT = 10;
const MIN_LEFT_FIGHT = 30;
const ANCIENT_RADIUS = 1400;
const BASE_STRUCT_RADIUS = 1600; // an enemy this close to a base structure is in our base
const DEFENDER_RADIUS = 5500; // allies this close to our ancient (fountain included) defend the base
const FIGHT_RADIUS = 1200;
const FIGHT_WALK = 6500; // a fight this close to our ancient is reachable without a TP
const FIGHT_WINDOW = 20;
const FIGHT_MAX = 2;
const LOG_GAP = 10;

const deathAt: Record<number, number> = {};
const firstLeft: Record<number, number> = {};
const fightBuys: number[] = [];
const logAt: Record<number, number> = {};

function Dist(a: Vector | undefined, b: Vector | undefined): number {
    // A unit the game has no position for (e.g. an enemy that just went out of sight) is never near
    // (BEHAVIOR_ERROR buyback ... attempt to index local 'a', ev-rel12-lastditch 2026-12-03).
    if (a === undefined || b === undefined) return Infinity;
    const dx = a.x - b.x;
    const dy = a.y - b.y;
    return Math.sqrt(dx * dx + dy * dy);
}

function Valid(u: Unit | null | undefined): u is Unit {
    return u !== null && u !== undefined && !u.IsNull() && u.IsAlive();
}

/** Seconds until the dead bot respawns. */
export function TimeLeft(bot: Unit, now: number): number {
    const id = bot.GetPlayerID();
    const r = bot.GetRespawnTime();
    if (deathAt[id] === undefined) {
        deathAt[id] = now;
        firstLeft[id] = r;
        return r;
    }
    if (r < firstLeft[id] - 0.5) return r; // the engine counts down
    return firstLeft[id] - (now - deathAt[id]);
}

/** Forget the death record once the bot is alive again. */
export function OnAlive(bot: Unit): void {
    const id = bot.GetPlayerID();
    delete deathAt[id];
    delete firstLeft[id];
}

function BaseStructures(): Unit[] {
    const team = GetTeam();
    const list: Unit[] = [];
    for (const t of [Tower.Top3, Tower.Mid3, Tower.Bot3, Tower.Base1, Tower.Base2]) {
        const u = GetTower(team, t);
        if (Valid(u)) list.push(u);
    }
    for (const b of [Barracks.TopMelee, Barracks.TopRanged, Barracks.MidMelee, Barracks.MidRanged, Barracks.BotMelee, Barracks.BotRanged]) {
        const u = GetBarracks(team, b);
        if (Valid(u)) list.push(u);
    }
    const ancient = GetAncient(team);
    if (Valid(ancient)) list.push(ancient);
    return list;
}

function VisibleEnemies(): Unit[] {
    const out: Unit[] = [];
    for (const e of GetUnitList(UnitType.EnemyHeroes)) {
        if (Valid(e) && !e.IsIllusion()) out.push(e);
    }
    return out;
}

function AliveAllies(bot: Unit): Unit[] {
    const out: Unit[] = [];
    for (const a of GetUnitList(UnitType.AlliedHeroes)) {
        if (Valid(a) && !a.IsIllusion() && a !== bot) out.push(a);
    }
    return out;
}

function HasReadyTeleport(bot: Unit): boolean {
    for (const name of ["item_travel_boots", "item_travel_boots_2", "item_tpscroll"]) {
        const slot = bot.FindItemSlot(name);
        if (slot < 0) continue;
        const item = bot.GetItemInSlot(slot);
        if (item !== null && item.GetCooldownTimeRemaining() <= 0) return true;
    }
    return false;
}

function Log(bot: Unit, line: string, now: number, always: boolean): void {
    if (!Utils.DebugMode) return;
    const id = bot.GetPlayerID();
    if (!always) {
        if (logAt[id] !== undefined && now - logAt[id] < LOG_GAP) return;
        logAt[id] = now;
    }
    print(line);
}

/**
 * Called for a dead bot that may buy back now (cooldown ready, gold enough checked here too).
 * Returns the reason to buy back, or undefined.
 */
export function Consider(bot: Unit): string | undefined {
    const now = DotaTime();
    const name = bot.GetUnitName();
    const team = GetTeam();
    const left = TimeLeft(bot, now); // first, so the death is recorded even while buyback is not possible
    if (!bot.HasBuyback()) return undefined;
    const cost = bot.GetBuybackCost();
    const gold = bot.GetGold();
    if (cost < 0 || gold < cost || bot.GetBuybackCooldown() > 0) return undefined;

    const head = `team=${team} hero=${name} t=${Math.floor(now)}`;
    const tail = `left=${Math.floor(left)} cost=${cost} gold=${gold}`;
    if (left < MIN_LEFT_ANCIENT) return undefined;

    const enemies = VisibleEnemies();
    const allies = AliveAllies(bot);
    const ancient = GetAncient(team);

    // ancient
    if (Valid(ancient)) {
        let atAncient = 0;
        for (const e of enemies) if (GetUnitToUnitDistance(e, ancient) <= ANCIENT_RADIUS) atAncient++;
        if (atAncient >= 1) {
            Log(bot, `BUYBACK ${head} why=ancient ${tail} enemies=${atAncient}`, now, true);
            return "ancient";
        }
    }
    if (left < MIN_LEFT) return undefined;

    // base
    if (now >= BASE_FROM && Valid(ancient)) {
        const structs = BaseStructures();
        let inBase = 0;
        for (const e of enemies) {
            for (const s of structs) {
                if (GetUnitToUnitDistance(e, s) <= BASE_STRUCT_RADIUS) {
                    inBase++;
                    break;
                }
            }
        }
        let defenders = 0;
        for (const a of allies) if (GetUnitToUnitDistance(a, ancient) <= DEFENDER_RADIUS) defenders++;
        if (inBase >= 2 && defenders < inBase) {
            Log(bot, `BUYBACK ${head} why=base ${tail} enemies=${inBase} allies=${defenders}`, now, true);
            return "base";
        }
    }

    // fight
    if (now >= FIGHT_FROM && left >= MIN_LEFT_FIGHT && Valid(ancient)) {
        while (fightBuys.length > 0 && now - fightBuys[0] > FIGHT_WINDOW) fightBuys.shift();
        if (fightBuys.length < FIGHT_MAX) {
            let best: { allies: number; enemies: number; loc: Vector } | undefined;
            for (const a of allies) {
                const loc = a.GetLocation();
                let ne = 0;
                for (const e of enemies) if (Dist(e.GetLocation(), loc) <= FIGHT_RADIUS) ne++;
                if (ne < 2) continue;
                let na = 0;
                for (const b of allies) if (Dist(b.GetLocation(), loc) <= FIGHT_RADIUS) na++;
                if (na < 2) continue;
                if (best === undefined || na + ne > best.allies + best.enemies) best = { allies: na, enemies: ne, loc };
            }
            if (best !== undefined && best.allies + 1 >= best.enemies) {
                const near = Dist(best.loc, ancient.GetLocation()) <= FIGHT_WALK;
                if (near || HasReadyTeleport(bot)) {
                    fightBuys.push(now);
                    Log(bot, `BUYBACK ${head} why=fight ${tail} enemies=${best.enemies} allies=${best.allies} near=${near}`, now, true);
                    return "fight";
                }
                Log(bot, `BUYBACKNO ${head} why=fight_far ${tail}`, now, false);
                return undefined;
            }
        }
    }

    Log(bot, `BUYBACKNO ${head} why=no_threat ${tail}`, now, false);
    return undefined;
}

/** Gold a purchase must leave in hand: the buyback cost late in the game, when buyback is ready soon. */
export function ReserveCost(bot: Unit, cost: number, itemCost: number): number {
    if (DotaTime() < RESERVE_FROM && bot.GetLevel() < RESERVE_LEVEL) return cost;
    if (bot.GetBuybackCooldown() > 10) return cost;
    const bb = bot.GetBuybackCost();
    if (bb <= 0) return cost;
    return Math.max(cost, itemCost + bb);
}
