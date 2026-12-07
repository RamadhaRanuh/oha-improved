/**
 * No duplicate team items (flag `teamitems`).
 *
 * Human lobbies of 2026-11-20: in both lost games three bot supports finished Shiva's Guard, two had
 * Guardian Greaves and two or three Spirit Vessel, while no support had BKB, Aeon Disk or Lotus Orb.
 * Auras and these debuffs do not stack, so the second copy is wasted gold.
 *
 * When a bot starts the next item of its build (item_purchase_generic.lua, where
 * currBuyingItemInPurchaseList is set), Pick checks the item's family. If a teammate owns an item of the
 * family, or another bot of ours started one first, the bot swaps it for the first alternative of its
 * role (support pos 4-5, or core) that it does not own, does not plan later, and no teammate claimed.
 * With no alternative left the item is dropped from the list.
 *
 * Team state (claims) lives here: required modules are shared by a team's bots (one VM per team).
 *
 * Debug (Utils.DebugMode), one line per swap or drop:
 *   TEAMITEMS team=2 hero=npc_dota_hero_lion t=1830 item=item_shivas_guard to=item_lotus_orb owner=npc_dota_hero_jakiro
 */
import { Unit, UnitType } from "bots/ts_libs/dota";
import * as Utils from "bots/FunLib/utils";
import * as jmz from "bots/FunLib/jmz_func";

const FAMILY: Record<string, string> = {
    item_shivas_guard: "shivas",
    item_pipe: "pipe",
    item_guardian_greaves: "greaves",
    item_mekansm: "greaves",
    item_crimson_guard: "crimson",
    item_vladmir: "vladmir",
    item_assault: "assault",
    item_spirit_vessel: "vessel",
    item_veil_of_discord: "veil",
    // One Lotus Orb per team (2026-12-07): in the 2026-12-06 human lobbies two bots finished Lotus in 2 of 3 games,
    // partly because Lotus is the first support alternative below. A second Lotus now takes the next alternative.
    // Items that are fine twice (Hex, Eul's / Wind Waker, Glimmer, Force Staff, BKB) stay out of FAMILY.
    item_lotus_orb: "lotus",
};

const SUPPORT_ALT = ["item_lotus_orb", "item_aeon_disk", "item_glimmer_cape", "item_force_staff", "item_black_king_bar", "item_wind_waker"];
const CORE_ALT = ["item_black_king_bar", "item_aeon_disk", "item_sphere", "item_lotus_orb", "item_force_staff"];

const claims: Record<string, number> = {}; // family -> player id of the bot that started it first

function Owns(u: Unit, item: string): boolean {
    return u.FindItemSlot(item) >= 0;
}

/** The ally (not `bot`) that owns an item of the family or claimed it, or undefined. */
function Holder(bot: Unit, family: string): Unit | undefined {
    const myId = bot.GetPlayerID();
    for (const a of GetUnitList(UnitType.AlliedHeroes)) {
        if (a === null || a.IsNull() || a.IsIllusion() || a.GetPlayerID() === myId) continue;
        for (const item in FAMILY) {
            if (FAMILY[item] === family && Owns(a, item)) return a;
        }
    }
    const claimer = claims[family];
    if (claimer !== undefined && claimer !== myId) {
        for (const a of GetUnitList(UnitType.AlliedHeroes)) {
            if (a !== null && !a.IsNull() && !a.IsIllusion() && a.GetPlayerID() === claimer) return a;
        }
    }
    return undefined;
}

/** True when `item` is a team item (aura / debuff that does not stack) a teammate owns or started first (flag `bank`). */
export function TeammateHolds(bot: Unit, item: string): boolean {
    const family = FAMILY[item];
    return family !== undefined && Holder(bot, family) !== undefined;
}

function Planned(list: string[], item: string): boolean {
    for (const v of list) if (v === item) return true;
    return false;
}

function Log(bot: Unit, item: string, to: string, owner: Unit): void {
    if (!Utils.DebugMode) return;
    print(`TEAMITEMS team=${GetTeam()} hero=${bot.GetUnitName()} t=${Math.floor(DotaTime())} item=${item} to=${to} owner=${owner.GetUnitName()}`);
}

/**
 * The item the bot should start instead of `item` (the same item when there is no clash), or
 * undefined to drop it. `rest` is the bot's remaining build list (any order).
 */
export function Pick(bot: Unit, item: string, rest: string[]): string | undefined {
    const family = FAMILY[item];
    if (family === undefined) return item;
    const holder = Holder(bot, family);
    if (holder === undefined) {
        claims[family] = bot.GetPlayerID();
        return item;
    }
    const pos = jmz.GetPosition(bot);
    const alts = pos >= 4 ? SUPPORT_ALT : CORE_ALT;
    for (const alt of alts) {
        if (Owns(bot, alt) || Planned(rest, alt)) continue;
        const altFamily = FAMILY[alt];
        if (altFamily !== undefined && Holder(bot, altFamily) !== undefined) continue;
        Log(bot, item, alt, holder);
        return alt;
    }
    Log(bot, item, "none", holder);
    return undefined;
}
