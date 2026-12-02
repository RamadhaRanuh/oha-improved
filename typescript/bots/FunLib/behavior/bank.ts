/**
 * Spend the bank after the build (flag `bank`).
 *
 * Human lobbies of 2026-11-20 (FretBots bonus gold on): each bot team ended with 48-66k unspent gold,
 * 10-13k per bot, while the humans held about 11k in all. item_purchase_generic.lua buys nothing once a
 * hero's sBuyList (BotLib/hero_*.lua) is finished, so the bonus gold piled up while the bots lost fights.
 *
 * Think runs from item_purchase_generic.lua when the bot's purchase list is empty. It walks a short
 * late-game pool for the bot's position and returns the first item the bot does not have, never tried,
 * never sold, and no teammate holds as a team aura (teamitems' families), once the gold covers the item
 * and the reserve (buyback cost + net worth / 40, the same reserve OHA keeps late). The caller puts it
 * on the purchase list, so OHA's own component buying (GetItemComponents via aba_item) builds it.
 *   - Each pool item is started at most once a game, so nothing is bought twice or re-bought after a sale.
 *   - An item that needs a main slot when slots 0-5 are full: at the fountain, the cheapest main item that
 *     is not protected (TP, wards, gem, BKB, Aghanim's, moon shard, boots, Blink, ...), not bought by the
 *     bank, not in the bot's pool, not a component of the new item and cheaper than SELL_RATIO of it is
 *     sold first, at most once per SELL_GAP s, and only when the new item and the reserve are in hand.
 *   - Aghanim's Shard is bought directly (consumed on purchase). Moon shard needs a free slot in 0-8; a
 *     held moon shard is swapped into the main inventory and eaten by the bot itself, then the item it
 *     displaced goes back to the freed main slot.
 *
 * Team state is not needed: the team-item check reads teammates' inventories (behavior/teamitems).
 *
 * Debug (Utils.DebugMode), one line per buy, sell or consume:
 *   BANK team=2 t=2710 hero=npc_dota_hero_juggernaut gold=9120 action=buy item=item_satanic why=free_slot
 *   BANK team=2 t=2731 hero=npc_dota_hero_juggernaut gold=8810 action=sell item=item_magic_wand why=for_item_butterfly
 */
import { BotMode, BotScriptEnums, Item, Unit } from "bots/ts_libs/dota";
import * as Utils from "bots/FunLib/utils";
import * as jmz from "bots/FunLib/jmz_func";
import * as TeamItems from "bots/FunLib/behavior/teamitems";

const SHARD = "item_aghanims_shard";
const MOON = "item_moon_shard";
const BLESSING = "item_ultimate_scepter_2";
const SCEPTER = "item_ultimate_scepter";
const BOOTS1 = "item_travel_boots";
const BOOTS2 = "item_travel_boots_2";
const PHYSICAL = "physical"; // Abyssal Blade for a melee hero, Bloodthorn for a ranged one

const CORE_1 = [SHARD, "item_black_king_bar", BLESSING, "item_satanic", "item_butterfly", PHYSICAL, "item_skadi", "item_heart", MOON, BOOTS2];
const CORE_2 = [SHARD, "item_black_king_bar", BLESSING, "item_refresher", "item_sheepstick", "item_bloodthorn", "item_octarine_core", "item_heart", MOON, BOOTS2];
const CORE_3 = [SHARD, "item_black_king_bar", BLESSING, "item_assault", "item_heart", "item_shivas_guard", "item_lotus_orb", "item_pipe", "item_refresher", MOON, BOOTS2];
const SUPPORT = [
    SHARD,
    "item_black_king_bar",
    "item_glimmer_cape",
    "item_force_staff",
    "item_lotus_orb",
    "item_pipe",
    BLESSING,
    "item_aeon_disk",
    "item_sheepstick",
    "item_octarine_core",
    BOOTS2,
    MOON,
];

const NEVER_SELL: Record<string, boolean> = {
    item_tpscroll: true,
    item_ward_observer: true,
    item_ward_sentry: true,
    item_ward_dispenser: true,
    item_gem: true,
    item_black_king_bar: true,
    item_ultimate_scepter: true,
    item_ultimate_scepter_2: true,
    item_ultimate_scepter_roshan: true,
    item_aghanims_shard: true,
    item_aghanims_shard_roshan: true,
    item_moon_shard: true,
    item_aegis: true,
    item_rapier: true,
    item_cheese: true,
    item_refresher_shard: true,
    item_bloodstone: true,
    item_smoke_of_deceit: true,
    item_dust: true,
    item_famango: true,
    item_great_famango: true,
    item_greater_famango: true,
    item_boots: true,
    item_phase_boots: true,
    item_power_treads: true,
    item_arcane_boots: true,
    item_tranquil_boots: true,
    item_travel_boots: true,
    item_travel_boots_2: true,
    item_guardian_greaves: true,
    item_boots_of_bearing: true,
    item_blink: true,
    item_overwhelming_blink: true,
    item_swift_blink: true,
    item_arcane_blink: true,
};

const SELL_RATIO = 0.7; // sell only an item worth less than 70% of the one it makes room for
const SELL_GAP = 60;
const SHOP_RANGE = 300; // DistanceFromFountain within which a sale goes through (OHA sells at 300)
const THINK_GAP = 2;
const CONSUME_GAP = 3;
const SWAP_GAP = 12; // aba_global_overrides lets one swap through per 11 s
const ENEMY_RADIUS = 1200;
const SHARD_RETRY = 60;

interface State {
    started: Record<string, boolean>;
    sold: Record<string, boolean>;
    nextThink: number;
    lastSell: number;
    lastConsume: number;
    lastSwap: number;
    displaced: string | undefined; // the main item a moon shard swap put into the backpack
    shardWait: number; // a refused Shard purchase is tried again after SHARD_RETRY s
}

const states: Record<number, State> = {};

function StateOf(bot: Unit): State {
    const id = bot.GetPlayerID();
    let st = states[id];
    if (st === undefined) {
        st = { started: {}, sold: {}, nextThink: -999, lastSell: -999, lastConsume: -999, lastSwap: -999, displaced: undefined, shardWait: -999 };
        states[id] = st;
    }
    return st;
}

function Log(bot: Unit, action: string, item: string, why: string): void {
    if (!Utils.DebugMode) return;
    print(
        `BANK team=${GetTeam()} t=${Math.floor(DotaTime())} hero=${bot.GetUnitName()} gold=${bot.GetGold()} action=${action} item=${item} why=${why}`
    );
}

/** Gold kept in hand: the buyback plus OHA's late-game margin. */
function Reserve(bot: Unit): number {
    return Math.max(0, bot.GetBuybackCost()) + Math.floor(bot.GetNetWorth() / 40);
}

function Owned(bot: Unit, item: string): boolean {
    if (item === SHARD) return bot.HasModifier("modifier_item_aghanims_shard");
    if (item === MOON && bot.HasModifier("modifier_item_moon_shard_consumed")) return true;
    if (item === BLESSING) {
        if (bot.HasModifier("modifier_item_ultimate_scepter_consumed")) return true;
        if (bot.HasScepter() && bot.FindItemSlot(SCEPTER) < 0) return true;
    }
    return bot.FindItemSlot(item) >= 0;
}

/** Where the new item has to fit: nowhere (consumed, or an upgrade in place), any of slots 0-8, or a main slot. */
function SlotNeed(bot: Unit, item: string): "none" | "any" | "main" {
    if (item === SHARD) return "none";
    if (item === BOOTS2) return "none";
    if (item === BLESSING) return bot.FindItemSlot(SCEPTER) >= 0 ? "none" : "any";
    if (item === MOON) return "any";
    return "main";
}

function FreeSlots(bot: Unit, from: number, to: number): number {
    let n = 0;
    for (let i = from; i <= to; i++) if (bot.GetItemInSlot(i) === null) n++;
    return n;
}

function Eligible(bot: Unit, st: State, item: string, now: number): boolean {
    if (st.started[item] === true || st.sold[item] === true) return false;
    if (item === SHARD && now < st.shardWait) return false;
    if (Owned(bot, item)) return false;
    if (item === BOOTS2 && bot.FindItemSlot(BOOTS1) < 0) return false;
    if (item === SHARD && GetItemStockCount(SHARD) <= 0) return false;
    if (TeamItems.TeammateHolds(bot, item)) return false;
    return true;
}

/** True when `part` goes into `item`, at any depth of its recipe. */
function IsComponent(part: string, item: string, depth: number): boolean {
    if (depth > 3) return false;
    const ways = GetItemComponents(item);
    if (ways === undefined) return false;
    for (const way of ways) {
        for (const c of way) {
            if (c === part) return true;
            if (IsComponent(part, c, depth + 1)) return true;
        }
    }
    return false;
}

/** The cheapest main-inventory item that may be sold to make room for `item`, if one is cheap enough. */
function SellCandidate(bot: Unit, st: State, item: string, cost: number): Item | undefined {
    let best: Item | undefined;
    let bestCost = cost * SELL_RATIO;
    for (let i = 0; i <= 5; i++) {
        const it = bot.GetItemInSlot(i);
        if (it === null) continue;
        const name = it.GetName();
        if (NEVER_SELL[name] === true || st.started[name] === true || InPool(bot, name)) continue;
        if (name.includes("token")) continue;
        const c = GetItemCost(name);
        if (c >= bestCost) continue;
        if (IsComponent(name, item, 0)) continue;
        best = it;
        bestCost = c;
    }
    return best;
}

function Resolve(bot: Unit, item: string): string {
    if (item !== PHYSICAL) return item;
    return bot.GetAttackRange() <= 250 ? "item_abyssal_blade" : "item_bloodthorn";
}

function PoolOf(bot: Unit): string[] {
    const pos = jmz.GetPosition(bot);
    if (pos === 1) return CORE_1;
    if (pos === 2) return CORE_2;
    if (pos === 3) return CORE_3;
    return SUPPORT;
}

function InPool(bot: Unit, name: string): boolean {
    for (const raw of PoolOf(bot)) if (Resolve(bot, raw) === name) return true;
    return false;
}

function EnemyNear(bot: Unit): boolean {
    const enemies = bot.GetNearbyHeroes(ENEMY_RADIUS, true, BotMode.None);
    return enemies !== undefined && enemies.length > 0;
}

/** Eat a held moon shard: swap it into the main inventory first, and put the displaced item back afterwards. */
function Moon(bot: Unit, st: State, now: number): void {
    if (bot.HasModifier("modifier_item_moon_shard_consumed")) {
        if (st.displaced === undefined) return;
        const back = bot.FindItemSlot(st.displaced);
        if (back < 6 || back > 8) {
            st.displaced = undefined;
            return;
        }
        if (now < st.lastSwap + SWAP_GAP) return;
        for (let i = 0; i <= 5; i++) {
            if (bot.GetItemInSlot(i) === null) {
                st.lastSwap = now;
                bot.ActionImmediate_SwapItems(back, i);
                return;
            }
        }
        return;
    }
    const slot = bot.FindItemSlot(MOON);
    if (slot < 0 || slot > 8 || !bot.IsAlive() || EnemyNear(bot)) return;
    if (slot <= 5) {
        if (now < st.lastConsume + CONSUME_GAP) return;
        const it = bot.GetItemInSlot(slot);
        if (it === null) return;
        st.lastConsume = now;
        Log(bot, "consume", MOON, "self");
        bot.Action_UseAbilityOnEntity(it, bot);
        return;
    }
    if (now < st.lastSwap + SWAP_GAP) return;
    let to = -1;
    let toCost = 1e9;
    for (let i = 0; i <= 5; i++) {
        const it = bot.GetItemInSlot(i);
        if (it === null) {
            to = i;
            break;
        }
        const name = it.GetName();
        if (NEVER_SELL[name] === true && name !== "item_tpscroll") continue;
        const c = GetItemCost(name);
        if (c < toCost) {
            to = i;
            toCost = c;
        }
    }
    if (to < 0) return;
    const out = bot.GetItemInSlot(to);
    st.displaced = out === null ? undefined : out.GetName();
    st.lastSwap = now;
    bot.ActionImmediate_SwapItems(slot, to);
}

/**
 * Called when the bot's purchase list is empty. Returns the item to put on the list (OHA's purchase code
 * buys its components), or undefined. May sell one main item or buy Aghanim's Shard itself.
 */
export function Think(bot: Unit): string | undefined {
    if (!bot.IsHero() || bot.IsIllusion()) return undefined;
    const now = DotaTime();
    const st = StateOf(bot);
    Moon(bot, st, now);
    if (now < st.nextThink) return undefined;
    st.nextThink = now + THINK_GAP;

    const gold = bot.GetGold();
    const reserve = Reserve(bot);
    for (const raw of PoolOf(bot)) {
        const item = Resolve(bot, raw);
        if (!Eligible(bot, st, item, now)) continue;
        const cost = GetItemCost(item);
        const need = SlotNeed(bot, item);
        if (need === "any" && FreeSlots(bot, 0, 8) === 0) continue;
        let sell: Item | undefined;
        if (need === "main" && FreeSlots(bot, 0, 5) === 0) {
            sell = SellCandidate(bot, st, item, cost);
            if (sell === undefined) continue;
        }
        if (gold < cost + reserve) return undefined; // wait for the gold for this one
        if (item === SHARD) {
            if (bot.ActionImmediate_PurchaseItem(SHARD) === BotScriptEnums.PURCHASE_ITEM_SUCCESS) {
                st.started[SHARD] = true;
                Log(bot, "buy", SHARD, "consumable");
                return undefined;
            }
            st.shardWait = now + SHARD_RETRY;
            continue;
        }
        let why = need === "none" ? "upgrade" : need === "any" ? "consumable" : "free_slot";
        if (sell !== undefined) {
            if (now < st.lastSell + SELL_GAP || !bot.IsAlive() || bot.DistanceFromFountain() > SHOP_RANGE) return undefined;
            const name = sell.GetName();
            Log(bot, "sell", name, `for_${item}`);
            bot.ActionImmediate_SellItem(sell);
            st.sold[name] = true;
            st.lastSell = now;
            why = "sold";
        }
        st.started[item] = true;
        Log(bot, "buy", item, why);
        return item;
    }
    return undefined;
}
