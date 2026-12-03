/**
 * Use the ultimate in fights (flag `ultfight`).
 *
 * 80 bot-vs-bot games (7.42a): 65% of deaths at level 6+ with the ult off cooldown had no ult cast in the
 * last 10 s, and 44% of heroes near an enemy kill with the ult ready never cast it. Most ults are gated on
 * jmz IsInTeamFight (2 heroes in attack mode), which the losing side of a fight has in 9% of its deaths.
 * Three parts, all for the flagged team only:
 *   - teamfight: jmz_func IsInTeamFight also counts a small fight while the hero's ability script runs
 *                (jmz_func.lua, J.UltFightScope set by ability_item_usage_generic.lua).
 *   - lastgasp:  LastGasp, run before the hero's SkillsComplement: a bot about to die (hp < 0.3, hit by a
 *                hero in the last 2 s, an enemy hero within 700) casts a castable ult on the best enemy,
 *                point or itself, by the ult's behaviour flags. Escapes and ally-only ults are skipped.
 *   - herorule:  per-hero ult rules in BotLib (crystal_maiden, faceless_void, witch_doctor, zuus, puck,
 *                lion, medusa, marci) mark the bot with jmz UltFightMark when they choose the ult.
 *
 * Debug (Utils.DebugMode), one line when the ult goes on cooldown (or into its cast phase) within 2 s of
 * a mark (lastgasp first, then herorule, then teamfight: a widened team-fight test came out true):
 *   ULTFIGHT team=2 t=1234 hero=crystal_maiden ability=crystal_maiden_freezing_field why=lastgasp enemies=2 allies=1 hp=0.21
 */
import * as jmz from "bots/FunLib/jmz_func";
import * as Utils from "bots/FunLib/utils";
import { Ability, BotMode, Unit, Vector } from "bots/ts_libs/dota";

const GASP_HP = 0.3;
const GASP_HIT = 2; // s since a hero last damaged the bot
const GASP_RANGE = 700; // an enemy hero this close
const MARK_WINDOW = 2; // s from a mark to the cast it explains
const LOG_GAP = 2; // s between two lines of one bot
const ULT_REFRESH = 10; // s between ult slot scans
const GASP_RETRY = 1.5; // s before another last-gasp order (an order the engine drops must not starve the hero script)

// DOTA_ABILITY_BEHAVIOR and DOTA_UNIT_TARGET_TEAM bits (the engine's values; GetBehavior returns them).
const B_NO_TARGET = 4;
const B_UNIT_TARGET = 8;
const B_POINT = 16;
const B_VECTOR = 1073741824;
const T_FRIENDLY = 1;
const T_ENEMY = 2;

/** Ults the generic cast gets wrong: self-movement escapes or initiations, ally or both-team targets with a choice, combo spells. */
const SKIP: Record<string, boolean> = {
    storm_spirit_ball_lightning: true,
    wisp_relocate: true,
    void_spirit_astral_step: true,
    rattletrap_hookshot: true,
    ember_spirit_fire_remnant: true,
    ember_spirit_activate_fire_remnant: true,
    morphling_replicate: true,
    morphling_morph_replicate: true,
    tinker_rearm: true,
    invoker_invoke: true,
    rubick_spell_steal: true,
    terrorblade_sunder: true,
    legion_commander_duel: true,
    huskar_life_break: true,
    axe_culling_blade: true,
    templar_assassin_psionic_trap: true,
    abyssal_underlord_dark_portal: true,
    dawnbreaker_solar_guardian: true,
};

/** Friendly unit-target ults that are right on oneself when about to die. */
const SELF_CAST: Record<string, boolean> = {
    oracle_false_promise: true,
};

const ultOf: Record<number, { ability: Ability | undefined; at: number }> = {};
const readyBefore: Record<number, boolean> = {};
const gaspAt: Record<number, number> = {};
const logAt: Record<number, number> = {};

function Has(field: number, bit: number): boolean {
    return Math.floor(field / bit) % 2 === 1;
}

function Usable(a: Ability | null | undefined): a is Ability {
    return a !== null && a !== undefined && !a.IsNull() && !a.IsHidden() && a.GetLevel() > 0;
}

/** The bot's trained, visible ultimate (scanned every ULT_REFRESH s, or when the cached one is gone). */
export function Ult(bot: Unit): Ability | undefined {
    const id = bot.GetPlayerID();
    const now = DotaTime();
    const c = ultOf[id];
    if (c !== undefined && now - c.at < ULT_REFRESH && (c.ability === undefined || Usable(c.ability))) return c.ability;
    let found: Ability | undefined;
    for (let i = 0; i < 16; i++) {
        const a = bot.GetAbilityInSlot(i);
        if (Usable(a) && a.IsUltimate() && !a.GetName().startsWith("special_bonus")) {
            found = a;
            break;
        }
    }
    ultOf[id] = { ability: found, at: now };
    return found;
}

function RealEnemies(bot: Unit, radius: number): Unit[] {
    const out: Unit[] = [];
    for (const e of bot.GetNearbyHeroes(radius, true, BotMode.None)) {
        if (jmz.IsValidHero(e) && !jmz.IsSuspiciousIllusion(e)) out.push(e);
    }
    return out;
}

function Log(bot: Unit, ult: Ability, why: string, now: number): void {
    const id = bot.GetPlayerID();
    if (logAt[id] !== undefined && now - logAt[id] < LOG_GAP) return;
    logAt[id] = now;
    let allies = 0;
    for (const a of bot.GetNearbyHeroes(1200, false, BotMode.None)) {
        if (a !== bot && jmz.IsValidHero(a)) allies++;
    }
    const hero = bot.GetUnitName().replace("npc_dota_hero_", "");
    print(
        `ULTFIGHT team=${GetTeam()} t=${Math.floor(now)} hero=${hero} ability=${ult.GetName()} why=${why} enemies=${RealEnemies(bot, 1200).length} allies=${allies} hp=${jmz.GetHP(bot).toFixed(2)}`
    );
}

/**
 * Trace only: once per think, before the bot's ability script. A ult that was ready at the last think and
 * is now in its cast phase, channelling or on cooldown was cast; print it when a mark explains it.
 */
export function Observe(bot: Unit): void {
    if (!Utils.DebugMode) return;
    const ult = Ult(bot);
    if (ult === undefined) return;
    const id = bot.GetPlayerID();
    const now = DotaTime();
    const busy = ult.IsInAbilityPhase() || ult.IsChanneling() || ult.GetCooldownTimeRemaining() > 0;
    const was = readyBefore[id] === true;
    readyBefore[id] = !busy;
    if (!was || !busy) return;

    let why: string | undefined;
    const gasp = gaspAt[id];
    const rule = bot.ultfightRuleAt;
    const wide = bot.ultfightWideAt;
    if (gasp !== undefined && now - gasp <= MARK_WINDOW) why = "lastgasp";
    else if (rule !== undefined && now - rule <= MARK_WINDOW) why = "herorule";
    else if (wide !== undefined && now - wide <= MARK_WINDOW) why = "teamfight";
    if (why !== undefined) Log(bot, ult, why, now);
}

function Lowest(units: Unit[]): Unit | undefined {
    let best: Unit | undefined;
    let hp = 2;
    for (const u of units) {
        const h = jmz.GetHP(u);
        if (h < hp) {
            hp = h;
            best = u;
        }
    }
    return best;
}

function Nearest(bot: Unit, units: Unit[]): Unit | undefined {
    let best: Unit | undefined;
    let d = 1e9;
    for (const u of units) {
        const x = GetUnitToUnitDistance(bot, u);
        if (x < d) {
            d = x;
            best = u;
        }
    }
    return best;
}

/**
 * Before the hero's ability script: a bot about to die casts its ult. Returns true when it ordered a cast
 * (the hero script is then skipped for this think).
 */
export function LastGasp(bot: Unit): boolean {
    if (bot.GetLevel() < 6 || bot.IsInvisible() || jmz.CanNotUseAbility(bot)) return false;
    const last = gaspAt[bot.GetPlayerID()];
    if (last !== undefined && DotaTime() - last < GASP_RETRY) return false;
    if (jmz.GetHP(bot) >= GASP_HP || !bot.WasRecentlyDamagedByAnyHero(GASP_HIT)) return false;
    if (bot.DistanceFromFountain() < 600) return false;
    const close = RealEnemies(bot, GASP_RANGE);
    if (close.length === 0) return false;
    const ult = Ult(bot);
    if (ult === undefined || !ult.IsFullyCastable() || ult.IsPassive() || ult.IsToggle()) return false;
    const name = ult.GetName();
    if (SKIP[name] === true || name.startsWith("techies_")) return false;

    const behavior = ult.GetBehavior();
    if (Has(behavior, B_VECTOR)) return false;
    const team = ult.GetTargetTeam();
    let range = ult.GetCastRange();
    if (range <= 0) range = GASP_RANGE;
    const now = DotaTime();
    const id = bot.GetPlayerID();

    if (Has(behavior, B_UNIT_TARGET)) {
        if (SELF_CAST[name] === true) {
            bot.Action_UseAbilityOnEntity(ult, bot);
        } else {
            if (!Has(team, T_ENEMY)) return false; // ally-only target
            const inRange: Unit[] = [];
            for (const e of RealEnemies(bot, range + 150)) {
                if (jmz.CanCastOnNonMagicImmune(e)) inRange.push(e);
            }
            const target = Lowest(inRange);
            if (target === undefined) return false;
            bot.Action_UseAbilityOnEntity(ult, target);
        }
    } else if (Has(behavior, B_POINT)) {
        if (team !== 0 && Has(team, T_FRIENDLY) && !Has(team, T_ENEMY)) return false;
        let radius = ult.GetAOERadius();
        if (radius <= 0) radius = 200;
        let loc: Vector | undefined;
        const aoe = bot.FindAoELocation(true, true, bot.GetLocation(), range, radius, 0, 0);
        if (aoe !== undefined && aoe.count >= 1 && GetUnitToLocationDistance(bot, aoe.targetloc) <= range + 100) {
            loc = aoe.targetloc;
        } else {
            const e = Nearest(bot, RealEnemies(bot, range + 100));
            if (e !== undefined) loc = e.GetLocation();
        }
        if (loc === undefined) return false;
        bot.Action_UseAbilityOnLocation(ult, loc);
    } else if (Has(behavior, B_NO_TARGET)) {
        const radius = ult.GetAOERadius();
        if (radius > 0) {
            const e = Nearest(bot, close);
            if (e === undefined || GetUnitToUnitDistance(bot, e) > radius) return false;
        }
        bot.Action_UseAbility(ult);
    } else {
        return false;
    }
    gaspAt[id] = now;
    return true;
}
