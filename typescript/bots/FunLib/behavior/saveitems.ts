/**
 * Flag `saveitems` (2026-12-07, user backlog): escape items used to survive, from ability_item_usage_generic.lua
 * ahead of OHA's own use of each item.
 *
 *   Eul's Scepter / Wind Waker on self:
 *     burst  the bot lost >= BURST of its max health within HIST s, is below LOW, and a visible enemy hero is within
 *            ENEMY_NEAR (e.g. an Invoker Cold Snap + Chaos Meteor combo): 2.5 s untargetable, debuffs dispelled.
 *     root   the bot is rooted or ensnared by a hard spell (ROOTS) with an enemy hero within ENEMY_NEAR and below
 *            ROOT_HP: Eul's dispels the root and lifts it out of the follow-up.
 *   Force Staff / Hurricane Pike on self: flag `spells` has a hard dodge on (leave / keepout / wall / spread), the bot
 *     faces the dodge's exit point within FACE_DEG and the exit is more than FORCE_MIN away: the push covers it.
 * OHA already forces a retreating ally (or itself) facing home, so ally saves stay with OHA.
 *
 * Debug (Utils.DebugMode), one line per cast decision:
 *   SAVEITEM team=2 hero=lion t=812.4 item=eul why=burst lost=0.38 hp=0.22
 *   SAVEITEM team=2 hero=lion t=815.0 item=force why=spells rule=leave dist=520
 */
import { BotMode, Unit } from "bots/ts_libs/dota";
import * as Utils from "bots/FunLib/utils";
import * as Spells from "./spells";

const HIST = 2;
const SAMPLE = 0.1;
const BURST = 0.3;
const LOW = 0.45;
const ENEMY_NEAR = 900;
const ROOT_HP = 0.6;
const FACE_DEG = 30;
const FORCE_MIN = 350;

const ROOTS: Record<string, boolean> = {
    modifier_abyssal_underlord_pit_of_malice_ensare: true,
    modifier_invoker_cold_snap_freeze: true,
    modifier_crystal_maiden_frostbite: true,
    modifier_treant_overgrowth: true,
    modifier_ember_spirit_searing_chains: true,
    modifier_naga_siren_ensnare: true,
    modifier_meepo_earthbind: true,
};

const hist: Record<number, { t: number; hp: number }[]> = {};

function Hp(u: Unit): number {
    return u.GetHealth() / Math.max(1, u.GetMaxHealth());
}

function Short(u: Unit): string {
    return u.GetUnitName().replace("npc_dota_hero_", "");
}

function EnemyNear(bot: Unit): boolean {
    for (const e of bot.GetNearbyHeroes(ENEMY_NEAR, true, BotMode.None)) {
        if (e !== null && e !== undefined && e.CanBeSeen() && !e.IsIllusion()) return true;
    }
    return false;
}

/** Highest health fraction in the last HIST s minus now (sampled every SAMPLE s, kept per bot). */
function Lost(bot: Unit): number {
    const id = bot.GetPlayerID();
    const now = DotaTime();
    let h = hist[id];
    if (h === undefined) {
        h = [];
        hist[id] = h;
    }
    const hp = Hp(bot);
    if (h.length === 0 || now - h[h.length - 1].t >= SAMPLE) h.push({ t: now, hp });
    while (h.length > 0 && now - h[0].t > HIST) h.shift();
    let top = hp;
    for (const s of h) if (s.hp > top) top = s.hp;
    return top - hp;
}

function Trace(bot: Unit, text: string): void {
    if (Utils.DebugMode) print(`SAVEITEM team=${GetTeam()} hero=${Short(bot)} t=${DotaTime().toFixed(1)} ${text}`);
}

/** Eul's / Wind Waker on self now? Called every item think while the item is castable. */
export function SelfEul(bot: Unit): boolean {
    if (!bot.IsAlive() || bot.IsMagicImmune()) return false;
    const lost = Lost(bot);
    const hp = Hp(bot);
    if (!EnemyNear(bot)) return false;
    if (lost >= BURST && hp < LOW) {
        Trace(bot, `item=eul why=burst lost=${lost.toFixed(2)} hp=${hp.toFixed(2)}`);
        return true;
    }
    if (hp < ROOT_HP) {
        const n = bot.NumModifiers();
        for (let i = 0; i < n; i++) {
            const name = bot.GetModifierName(i);
            if (name !== null && name !== undefined && ROOTS[name] === true) {
                Trace(bot, `item=eul why=root mod=${name} hp=${hp.toFixed(2)}`);
                return true;
            }
        }
    }
    return false;
}

/** Force Staff / Hurricane Pike on self now (flag `spells` hard dodge towards its exit)? */
export function SelfForce(bot: Unit): boolean {
    if (!bot.IsAlive() || bot.IsRooted()) return false;
    const exit = Spells.HardExit(bot);
    if (exit === undefined) return false;
    const l = bot.GetLocation();
    const dx = exit.x - l.x;
    const dy = exit.y - l.y;
    const dist = Math.sqrt(dx * dx + dy * dy);
    if (dist <= FORCE_MIN) return false;
    const want = (Math.atan2(dy, dx) * 180) / Math.PI;
    let diff = Math.abs(((want - bot.GetFacing()) % 360) + 360) % 360;
    if (diff > 180) diff = 360 - diff;
    if (diff > FACE_DEG) return false;
    Trace(bot, `item=force why=spells rule=${exit.rule} dist=${Math.floor(dist)}`);
    return true;
}
