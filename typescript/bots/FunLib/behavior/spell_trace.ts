/**
 * Spell traces for every team (Utils.DebugMode only, flag-independent: they change no decision). Called from
 * behavior/trace Tick, which every bot runs each frame. Step 1 of the spell-awareness initiative (2026-12-07):
 * find out what the bots can sense of enemy spells, and how they behave inside them, before any behaviour change.
 *
 *   SPELLMOD team=2 hero=axe t=612.3 mod=modifier_lich_chainfrost_slow dur=1.8 mv=120 hp=0.62>0.40 [died=1]
 *     A modifier episode on a bot hero, printed when it ends (or when the bot dies with it: died=1). t: when it
 *     started. mv: distance the bot moved between start and end (low mv inside a ground spell = stood still).
 *     Item modifiers, modifiers already present at the first scan of a life (passives) and episodes over
 *     MAX_EPISODE s are left out. Buffs are included; the analysis filters by name.
 *   SPELLPROJ team=2 hero=axe t=612.3 ability=lich_chain_frost caster=lich dist=540
 *     A non-attack tracking projectile coming at a bot hero (first sight per ability per bot per PROJ_GAP s).
 *   SPELLZONE team=2 t=612.3 ability=jakiro_macropyre caster=jakiro x=-1234 y=567 r=260 dur=7.0 in=2
 *     A GetAvoidanceZones() entry, printed when it disappears. t: first seen. in: our heroes inside it then.
 *   SPELLLINE team=2 t=612.3 ability=mirana_arrow caster=mirana x=-1234 y=567 speed=857 r=115
 *     A GetLinearProjectiles() entry (first sight per ability and caster per LINE_GAP s).
 *   SPELLUNIT team=2 t=612.3 name=npc_dota_thinker x=-1234 y=567 list=enemies|all
 *     An enemy (or teamless) unit that is not a hero, creep, building, ward or courier: spell thinkers such as
 *     Pit of Malice, if the API lists them (first sight per name and place, every UNIT_SCAN s).
 */
import { Unit, UnitType } from "bots/ts_libs/dota";

const MOD_SCAN = 0.25;
const MAX_EPISODE = 60;
const PROJ_SCAN = 0.1;
const PROJ_GAP = 2;
const TEAM_SCAN = 0.1;
const LINE_GAP = 1.5;
const UNIT_SCAN = 0.5;

interface Episode {
    t: number;
    x: number;
    y: number;
    hp: number;
}

interface BotState {
    alive: boolean;
    modAt: number;
    projAt: number;
    base: Record<string, boolean>; // present at the first scan of this life
    mods: Record<string, Episode>;
    projSeen: Record<string, number>;
}

interface Zone {
    t: number;
    seen: number;
    inside: number;
    text: string;
}

const states: Record<number, BotState> = {};
let teamAt = -999;
let zones: Record<string, Zone> = {};
const lineSeen: Record<string, number> = {};
let unitAt = -999;
const unitSeen: Record<string, number> = {};

function ScanUnits(now: number): void {
    for (const [list, kind] of [[UnitType.Enemies, "enemies"], [UnitType.All, "all"]] as [UnitType, string][]) {
        for (const u of GetUnitList(list)) {
            if (u === null || u === undefined || u.IsHero() || u.IsCreep() || u.IsBuilding()) continue;
            if (kind === "all" && (u.GetTeam() === GetTeam() || u.GetTeam() === GetOpposingTeam())) continue;
            const name = u.GetUnitName();
            if (name.includes("ward") || name.includes("courier")) continue;
            const l = u.GetLocation();
            const key = `${name}@${Math.floor(l.x / 100)},${Math.floor(l.y / 100)}`;
            if (unitSeen[key] !== undefined && now - unitSeen[key] < 10) continue;
            unitSeen[key] = now;
            print(`SPELLUNIT team=${GetTeam()} t=${now.toFixed(1)} name=${name} x=${Math.floor(l.x)} y=${Math.floor(l.y)} list=${kind}`);
        }
    }
}

function Short(name: string): string {
    return name.replace("npc_dota_hero_", "");
}

function Hp(u: Unit): number {
    return u.GetHealth() / Math.max(1, u.GetMaxHealth());
}

function Mods(bot: Unit): string[] {
    const out: string[] = [];
    const n = bot.NumModifiers();
    for (let i = 0; i < n; i++) {
        const name = bot.GetModifierName(i);
        if (name !== null && name !== undefined && !name.startsWith("modifier_item_")) out.push(name);
    }
    return out;
}

function EndEpisode(bot: Unit, name: string, e: Episode, now: number, died: boolean): void {
    const dur = now - e.t;
    if (dur > MAX_EPISODE) return;
    const l = bot.GetLocation();
    const mv = Math.floor(Math.sqrt((l.x - e.x) ** 2 + (l.y - e.y) ** 2));
    print(
        `SPELLMOD team=${GetTeam()} hero=${Short(bot.GetUnitName())} t=${e.t.toFixed(1)} mod=${name} dur=${dur.toFixed(1)} mv=${mv} hp=${e.hp.toFixed(2)}>${(died ? 0 : Hp(bot)).toFixed(2)}${died ? " died=1" : ""}`
    );
}

function ScanMods(bot: Unit, s: BotState, now: number): void {
    const cur = Mods(bot);
    const first = Object.keys(s.base).length === 0 && Object.keys(s.mods).length === 0;
    const here: Record<string, boolean> = {};
    const l = bot.GetLocation();
    for (const name of cur) {
        here[name] = true;
        if (first) {
            s.base[name] = true;
            continue;
        }
        if (s.base[name] === true || s.mods[name] !== undefined) continue;
        s.mods[name] = { t: now, x: l.x, y: l.y, hp: Hp(bot) };
    }
    if (first && cur.length === 0) s.base["(none)"] = true; // the first scan happened
    for (const name of Object.keys(s.mods)) {
        if (here[name]) continue;
        EndEpisode(bot, name, s.mods[name], now, false);
        delete s.mods[name];
    }
}

function ScanProjectiles(bot: Unit, s: BotState, now: number): void {
    const l = bot.GetLocation();
    for (const p of bot.GetIncomingTrackingProjectiles()) {
        if (p.is_attack || p.ability === null || p.ability === undefined) continue;
        const name = p.ability.GetName();
        if (s.projSeen[name] !== undefined && now - s.projSeen[name] < PROJ_GAP) continue;
        s.projSeen[name] = now;
        const caster = p.caster !== null && p.caster !== undefined ? Short(p.caster.GetUnitName()) : "unknown";
        const dist = Math.floor(Math.sqrt((p.location.x - l.x) ** 2 + (p.location.y - l.y) ** 2));
        print(`SPELLPROJ team=${GetTeam()} hero=${Short(bot.GetUnitName())} t=${now.toFixed(1)} ability=${name} caster=${caster} dist=${dist}`);
    }
}

function OurHeroesIn(x: number, y: number, r: number): number {
    let n = 0;
    for (let i = 1; i <= 5; i++) {
        const h = GetTeamMember(i);
        if (h === null || h === undefined || !h.IsAlive()) continue;
        const l = h.GetLocation();
        if ((l.x - x) ** 2 + (l.y - y) ** 2 <= r * r) n++;
    }
    return n;
}

function ScanTeam(now: number): void {
    const next: Record<string, Zone> = {};
    for (const z of GetAvoidanceZones()) {
        const name = z.ability !== null && z.ability !== undefined ? z.ability.GetName() : "unknown";
        const key = `${name}@${Math.floor(z.location.x / 50)},${Math.floor(z.location.y / 50)}`;
        const old = zones[key];
        if (old !== undefined) {
            old.seen = now;
            next[key] = old;
            continue;
        }
        const caster = z.caster !== null && z.caster !== undefined ? Short(z.caster.GetUnitName()) : "unknown";
        next[key] = {
            t: now,
            seen: now,
            inside: OurHeroesIn(z.location.x, z.location.y, z.radius),
            text: `ability=${name} caster=${caster} x=${Math.floor(z.location.x)} y=${Math.floor(z.location.y)} r=${Math.floor(z.radius)}`,
        };
    }
    for (const key of Object.keys(zones)) {
        if (next[key] !== undefined) continue;
        const z = zones[key];
        print(`SPELLZONE team=${GetTeam()} t=${z.t.toFixed(1)} ${z.text} dur=${(z.seen - z.t).toFixed(1)} in=${z.inside}`);
    }
    zones = next;

    for (const p of GetLinearProjectiles()) {
        const name = p.ability !== null && p.ability !== undefined ? p.ability.GetName() : "unknown";
        const caster = p.caster !== null && p.caster !== undefined ? Short(p.caster.GetUnitName()) : "unknown";
        const key = `${name}@${caster}`;
        if (lineSeen[key] !== undefined && now - lineSeen[key] < LINE_GAP) continue;
        lineSeen[key] = now;
        const speed = Math.floor(Math.sqrt(p.velocity.x ** 2 + p.velocity.y ** 2));
        print(
            `SPELLLINE team=${GetTeam()} t=${now.toFixed(1)} ability=${name} caster=${caster} x=${Math.floor(p.location.x)} y=${Math.floor(p.location.y)} speed=${speed} r=${Math.floor(p.radius)}`
        );
    }
}

/** Every frame, from behavior/trace Tick (bot is a real hero of this team). */
export function Tick(bot: Unit): void {
    const now = DotaTime();
    if (now - teamAt >= TEAM_SCAN) {
        teamAt = now;
        ScanTeam(now);
    }
    if (now - unitAt >= UNIT_SCAN) {
        unitAt = now;
        ScanUnits(now);
    }
    const id = bot.GetPlayerID();
    let s = states[id];
    if (s === undefined) {
        s = { alive: false, modAt: -999, projAt: -999, base: {}, mods: {}, projSeen: {} };
        states[id] = s;
    }
    if (!bot.IsAlive()) {
        if (s.alive) {
            for (const name of Object.keys(s.mods)) EndEpisode(bot, name, s.mods[name], now, true);
            s.mods = {};
            s.base = {};
        }
        s.alive = false;
        return;
    }
    s.alive = true;
    if (now - s.modAt >= MOD_SCAN) {
        s.modAt = now;
        ScanMods(bot, s, now);
    }
    if (now - s.projAt >= PROJ_SCAN) {
        s.projAt = now;
        ScanProjectiles(bot, s, now);
    }
}
