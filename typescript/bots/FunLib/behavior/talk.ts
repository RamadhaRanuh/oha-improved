/**
 * Bot chat that reacts to the game and to what humans type in all chat (flag `smartchat`).
 * Replaces OHA's canned reply and taunt code (X.SetTalkMessage) for a flagged team.
 *
 * Events: kills (taunt, revenge on whoever killed this bot, throwing a human's own trash talk back,
 * kill streaks, first blood), deaths (tilt lines, flaming the bot's own team, or a calm "wp"), won and
 * lost fights, the team turning cocky or desperate (behavior/mood), an ancient getting low, the horn.
 * Replies: every human all-chat message is classified (behavior/talk_text) and answered by the bot it
 * names, else the bot that last fought that human, else a random bot weighted by persona. Each human
 * has a heat that rises with their trash talk and falls with "wp" / "lol"; high heat and tilt pick the
 * harsh lines (Trash_Talk_Level 3). Lines come from behavior/talk_lines plus Customize/trash_talk.lua.
 *
 * Levels (Customize.Trash_Talk_Level; Allow_Trash_Talk = false silences everything):
 *   1: replies, death lines and team lines only, mild lines; 2: also kill taunts; 3: also harsh lines.
 *
 * Messages wait a typing delay and go out from the speaking bot's own think (Tick), one burst message
 * at a time; at most TEAM_PER_MIN messages a minute per team and one message per bot every BOT_GAP s.
 * Only a share of chat chances become messages: Customize.Chat_Rate (default 0.2) for the bots' own lines,
 * Customize.Chat_Reply_Rate (default 0.5) for replies to a human. Lines worth typing pass more often
 * (RATE_BOOST: first blood, shutdowns, multi-kills, comebacks, ...); a generic "ez" passes at the base rate.
 *
 * Game sense (2026-11-21): lines follow what is happening, not only who died. Shutting down an enemy on
 * a 3+ kill streak, a multi-kill (3+ kills within MULTI_WINDOW s), a kill on a hero 3+ levels higher, kills
 * and won fights while the team is behind (no "ez" at 5-15), the team turning a game around or throwing a
 * lead, towers taken and lost (by lane), picking up the Aegis, and a core's last hits at 10:00 when they
 * are good. Placeholders {up} / {down} (kill difference) are set only while the team is that far ahead /
 * behind, and {lh} / {dn} only when the speaker's last hits are worth bragging about, so lines that use them
 * are picked only when they are true.
 *
 * Voices: each bot types in its own language (English, Indonesian or Filipino; a team leans to one
 * region per game) and style (normal, rager, dry, silent), apart from its play persona.
 * Memory: kills on the same enemy ("3 times now"), the same death spot, the first-blood victim, dying to
 * the same enemy again, and a human who is smurfing.
 * Spam: now and then a burst of "xd|XDD|LMAO" instead of a kill or fight line, or a teammate laughing along.
 * Banter: roasts of the victim's hero (talk_lines HERO_TARGET) or the killer's own catchphrase, a "feeder"
 * roast for a human with 6+ deaths, laughing when a human dies to creeps or a tower, and bot-to-bot
 * squabbles: a bot flames a teammate by name, that teammate talks back, a third tells both to shut up.
 * Typing: about 9 characters a second, a typo now and then followed by a "*fix", nothing typed while the
 * bot is taking hero damage (short "?" and "ez" excepted), one "wrong chat" slip in some games, "brb"
 * excuses after a death, and a bot that types "muted" when a human spams and then ignores human chat.
 *
 * Debug (Utils.DebugMode): the all-chat of enemy bots counts as human, so bot-vs-bot games exercise the
 * replies, and every message sent is traced:
 *   VOICE team=2 hero=axe lang=id style=rager
 *   TALK team=2 hero=axe t=612 kind=kill to=crystal_maiden text=sit down cm
 */
import { Unit } from "bots/ts_libs/dota";
import Customize = require("bots/Customize/general");
import * as Utils from "bots/FunLib/utils";
import * as Rng from "./rng";
import * as Persona from "./persona";
import * as Mood from "./mood";
import { Kind, LINES, HERO_TARGET, HERO_SELF } from "./talk_lines";
import * as Text from "./talk_text";

declare function require(this: void, path: string): unknown;

const UPDATE_PERIOD = 0.5;
const BOT_GAP = 3;
const TEAM_PER_MIN = 5; // was 10 (user 2026-11-21: too much chat)
// Share of chat chances that become a message (user 2026-11-21: "msg every 5 instance or smth"). Customize
// Chat_Rate (default 0.2) for lines of the bots' own (kills, deaths, fights, banter, spam bursts) and
// Chat_Reply_Rate (default 0.5) for replies to a human's message; "muted" is never dropped.
const CHAT_RATE = 0.2;
const CHAT_REPLY_RATE = 0.5;
/** Kinds that pass the rate gate more often: rate x boost, at most 1. */
const RATE_BOOST: Partial<Record<Kind, number>> = {
    first_blood: 4,
    multi_kill: 4,
    shutdown: 4,
    throwback: 4,
    comeback: 4,
    laning_brag: 4,
    aegis: 3,
    death_smurf: 3,
    throw: 3,
    kill_underdog: 3,
    revenge: 2.5,
    fight_won_behind: 2.5,
    banter_back: 3, // a flame that went out gets its answer
    banter_pile: 3,
    game_start: 5,
    wrong_chat: 5,
    our_ancient_low: 5,
    their_ancient_low: 5,
    tower_taken: 1.5,
    tower_lost: 1.5,
    kill_behind: 1.5,
    afk_excuse: 2,
};
const MULTI_WINDOW = 18; // seconds: 3+ kills by one bot within this are a multi-kill
const SHUTDOWN_STREAK = 3; // kills since their last death that make killing an enemy a shutdown
const UNDERDOG_LEVELS = 3;
const TOWER_GAP = 90; // seconds between tower lines
const SWING_GAP = 300; // seconds between comeback / throw lines
const BRAG_TIME = 600;
const BRAG_PER_MIN = 4.5; // last hits a minute a core needs before {lh} is set
const KILL_GAP_VAR = 5; // kill difference that sets {up} / {down}
const REPLY_GAP = 4;
const FIGHT_WINDOW = 12;
const FIGHT_GAP = 30;
const TEAM_LINE_GAP = 300;
const HEAT_DECAY = 120; // seconds per point of heat lost while the human is quiet
const QUOTE_MAX = 32;
const RECENT_MAX = 40;
const SAME_SPOT = 900; // a death this close to an earlier death of the same hero is "the same spot"
const STALE = 25; // queued messages older than this (held through a fight) are dropped
const SPAM_COUNT = 6; // human messages within a minute that get a bot to type "muted"
const SPAM_HEAT = 8;
const AFK_GAP = 600;
const SMURF_GAP = 300;
const FEEDER_GAP = 240; // seconds between "feeder" roasts of the same human
const CREEP_GAP = 60; // seconds between "died to creeps" lines

/** Language weights of a team's bots, by the region the team leans to this game. */
const REGIONS: Record<Text.Lang, number>[] = [
    { en: 1, id: 3, ph: 0.3 }, // Indonesian lobby
    { en: 1, id: 0.3, ph: 3 }, // Filipino lobby
    { en: 2, id: 1, ph: 1 }, // mixed
];
const REGION_CHANCE = [0.4, 0.3, 0.3];

/** Chance a persona taunts after a kill. */
const KILL_TALK: Record<Persona.PersonaName, number> = { hothead: 0.7, bully: 0.6, playmaker: 0.5, greedy: 0.3, guardian: 0.15 };
/** Weight of a persona when a random bot is picked to speak. */
const TALKATIVE: Record<Persona.PersonaName, number> = { hothead: 1, bully: 0.9, playmaker: 0.7, greedy: 0.5, guardian: 0.3 };
/** Chance of replying, by intent. */
const REPLY_CHANCE: Record<Text.Intent, number> = {
    qmark: 0.6,
    report: 0.85,
    bot: 0.95,
    mom: 0.9,
    ez: 0.95,
    insult: 0.9,
    challenge: 0.85,
    excuse: 0.7,
    chill: 0.7,
    end: 0.75,
    gg: 0.7,
    compliment: 0.55,
    laugh: 0.45,
    greet: 0.6,
    question: 0.6,
    unknown: 0.3,
};
const PILE_ON: Text.Intent[] = ["insult", "ez", "bot", "report", "mom"];

interface Human {
    heat: number;
    quote: string | undefined;
    lastMsg: number;
    lastReply: number;
    lastBot: number; // our bot that last killed or was killed by this human, -1 for none
    greeted: boolean;
    msgTimes: number[];
}

interface Queued {
    due: number;
    made: number;
    text: string;
    kind: Kind;
    to: number;
}

interface ChatEvent {
    player_id: number;
    string: string;
    team_only: boolean;
}

const humans: Record<number, Human> = {};
const queues: Record<number, Queued[]> = {};
const lastSpoke: Record<number, number> = {};
const killerOf: Record<number, number> = {};
const counts: Record<number, { kills: number; deaths: number }> = {};
let sentTimes: number[] = [];
let recent: string[] = [];
let enemyDeaths: number[] = [];
let ourDeaths: number[] = [];
let lastUpdate = -999;
let lastFightTalk = -999;
let lastTeamLine = -999;
let teamMood: Mood.TeamMood = "even";
let started = false;
let ancientOurs = false;
let ancientTheirs = false;
let callbackInstalled = false;
let custom: Partial<Record<Kind, string[]>> | undefined;

const voices: Record<number, Text.Voice> = {};
let region = -1;
const killsOn: Record<string, number> = {}; // "bot:victim" -> kills
const deathsTo: Record<string, number> = {}; // "bot:killer" -> deaths
const deathSpots: Record<number, { x: number; y: number }[]> = {};
let fbVictim = -1;
const lastSmurf: Record<number, number> = {};
const lastAfk: Record<number, number> = {};
const lastFeeder: Record<number, number> = {};
let lastCreepDeath = -999;
const muted: Record<number, boolean> = {}; // our bots that "muted all" and ignore human chat
let muteDone = false;
let wrongChatAt = -1;
const lastFlush: Record<number, number> = {};
const streak: Record<number, number> = {}; // kills since the player's last death
const endedStreak: Record<number, number> = {}; // the streak the player had when they last died
const killTimes: Record<number, number[]> = {};
let towerAlive: Record<string, boolean> | undefined; // "team:tower" -> alive at the last update
let lastTowerLine = -999;
let side: "ahead" | "behind" | undefined; // the team's last clear side of the game
let lastSwing = -999;
const hadAegis: Record<number, boolean> = {};
let bragDone = false;

function Rand(): number {
    return Rng.Float(0, 1);
}

function RateOf(kind: Kind): number {
    const reply = kind.substring(0, 6) === "reply_";
    const v = reply ? Customize.Chat_Reply_Rate : Customize.Chat_Rate;
    const base = typeof v === "number" ? Math.max(0, Math.min(1, v)) : reply ? CHAT_REPLY_RATE : CHAT_RATE;
    return Math.min(1, base * (RATE_BOOST[kind] ?? 1));
}

/** Our scoreboard lead (behavior/mood: kills, levels, towers in rough gold); 0 without a bot to ask. */
function TeamLead(): number {
    const bots = OurBots();
    for (const k in bots) return Mood.Info(bots[Number(k)]).lead;
    return 0;
}

/** Which side of the game the team is clearly on: a lead of 2500, or 150 per game minute later on. */
function Side(): "ahead" | "behind" | "even" {
    const need = Math.max(2500, 150 * (DotaTime() / 60));
    const lead = TeamLead();
    return lead >= need ? "ahead" : lead <= -need ? "behind" : "even";
}

function TeamKills(team: number): number {
    let k = 0;
    for (const pid of GetTeamPlayers(team)) k += GetHeroKills(pid);
    return k;
}

function Level(): number {
    if (Customize.Allow_Trash_Talk === false) return 0;
    const l = Customize.Trash_Talk_Level;
    return typeof l === "number" ? l : 1;
}

/** Customize/trash_talk.lua: the user's own lines, by kind. The game/Customize copy wins, as for general.lua. */
function Custom(): Partial<Record<Kind, string[]>> {
    if (custom !== undefined) return custom;
    custom = {};
    for (const path of ["game/Customize/trash_talk", GetScriptDirectory() + "/Customize/trash_talk"]) {
        const [ok, mod] = pcall(require, path);
        if (ok && typeof mod === "object" && mod !== null) {
            custom = mod as Partial<Record<Kind, string[]>>;
            break;
        }
    }
    return custom;
}

function HumanOf(pid: number): Human {
    let h = humans[pid];
    if (h === undefined) {
        h = { heat: 0, quote: undefined, lastMsg: -999, lastReply: -999, lastBot: -1, greeted: false, msgTimes: [] };
        humans[pid] = h;
    }
    return h;
}

function Kda(pid: number): string {
    return `${GetHeroKills(pid)}-${GetHeroDeaths(pid)}`;
}

function NickOf(pid: number): string {
    return Text.Nick(GetSelectedHeroName(pid) ?? "");
}

/** Our team's bots: player id -> unit. */
function OurBots(): Record<number, Unit> {
    const out: Record<number, Unit> = {};
    for (let i = 1; i <= 5; i++) {
        const m = GetTeamMember(i);
        if (m !== null && m !== undefined && m.IsHero() && !m.IsIllusion() && IsPlayerBot(m.GetPlayerID())) out[m.GetPlayerID()] = m;
    }
    return out;
}

function PersonaOf(pid: number): Persona.PersonaName {
    const b = OurBots()[pid];
    return b !== undefined ? Persona.Get(b) : "playmaker";
}

function Tilted(pid: number): boolean {
    const b = OurBots()[pid];
    return b !== undefined && Mood.Info(b).mood === "tilted";
}

function WeightedPick<T extends string>(weights: Record<T, number>, keys: T[]): T {
    let total = 0;
    for (const k of keys) total += weights[k];
    let roll = Rand() * total;
    for (const k of keys) {
        if (roll < weights[k]) return k;
        roll -= weights[k];
    }
    return keys[keys.length - 1];
}

/**
 * The bot's chat voice, drawn the first time it is needed: a language from the team's region this game,
 * and a style (at most one rager and one silent bot a team, at most two dry ones). Hotheads lean to rager,
 * guardians to silent.
 */
function VoiceOf(pid: number): Text.Voice {
    const known = voices[pid];
    if (known !== undefined) return known;
    if (region < 0) {
        const r = Rand();
        region = r < REGION_CHANCE[0] ? 0 : r < REGION_CHANCE[0] + REGION_CHANCE[1] ? 1 : 2;
    }
    const lang = WeightedPick(REGIONS[region], ["en", "id", "ph"]);
    let ragers = 0;
    let silents = 0;
    let dries = 0;
    for (const k in voices) {
        const s = voices[Number(k)].style;
        if (s === "rager") ragers++;
        else if (s === "silent") silents++;
        else if (s === "dry") dries++;
    }
    const persona = PersonaOf(pid);
    let style: Text.ChatStyle = "normal";
    if (persona === "hothead" && ragers === 0 && Rand() < 0.6) style = "rager";
    else if (persona === "guardian" && silents === 0 && Rand() < 0.35) style = "silent";
    else {
        const r = Rand();
        if (silents === 0 && r < 0.12) style = "silent";
        else if (ragers === 0 && r < 0.27) style = "rager";
        else if (dries < 2 && r < 0.55) style = "dry";
    }
    const v: Text.Voice = { lang, style };
    voices[pid] = v;
    if (Utils.DebugMode) print(`VOICE team=${GetTeam()} hero=${(GetSelectedHeroName(pid) ?? "").replace("npc_dota_hero_", "")} lang=${lang} style=${style}`);
    return v;
}

/** How often a bot talks compared with the others, from its persona and voice. */
function Talkative(pid: number, unit: Unit): number {
    const s = VoiceOf(pid).style;
    return TALKATIVE[Persona.Get(unit)] * (s === "rager" ? 1.4 : s === "silent" ? 0.05 : Text.STYLE_RATE[s]);
}

/**
 * A random bot of ours, weighted by persona and voice; `prefer` (when given) triples a bot's weight.
 * With `forHumans`, bots that muted all are left out.
 */
function PickSpeaker(exclude: number, prefer?: (pid: number) => boolean, forHumans = false): number {
    const bots = OurBots();
    let total = 0;
    const ids: number[] = [];
    const weights: number[] = [];
    for (const k in bots) {
        const pid = Number(k);
        if (pid === exclude || (forHumans && muted[pid])) continue;
        let w = Talkative(pid, bots[pid]);
        if (prefer !== undefined && prefer(pid)) w *= 3;
        ids.push(pid);
        weights.push(w);
        total += w;
    }
    if (ids.length === 0) return -1;
    let roll = Rand() * total;
    for (let i = 0; i < ids.length; i++) {
        if (roll < weights[i]) return ids[i];
        roll -= weights[i];
    }
    return ids[ids.length - 1];
}

function Vars(speaker: number, target: number, n?: number, ally?: number, extra?: Record<string, string>): Record<string, string> {
    const minute = Math.max(0, Math.floor(DotaTime() / 60));
    const v: Record<string, string> = { me: NickOf(speaker), mk: Kda(speaker), lvl: `${GetHeroLevel(speaker)}`, min: `${minute}` };
    if (n !== undefined) v.n = `${n}`;
    const ours = TeamKills(GetTeam());
    const theirs = TeamKills(GetOpposingTeam());
    v.score = `${ours}-${theirs}`;
    // Set only while true, so a line using them is picked only then.
    if (ours - theirs >= KILL_GAP_VAR) v.up = `${ours - theirs}`;
    if (theirs - ours >= KILL_GAP_VAR) v.down = `${theirs - ours}`;
    const u = OurBots()[speaker];
    if (u !== undefined && minute >= 5 && u.GetLastHits() >= BRAG_PER_MIN * minute) {
        v.lh = `${u.GetLastHits()}`;
        v.dn = `${u.GetDenies()}`;
    }
    if (extra !== undefined) for (const k in extra) v[k] = extra[k];
    const allies: number[] = [];
    for (const pid of GetTeamPlayers(GetTeam())) if (pid !== speaker) allies.push(pid);
    if (ally !== undefined && ally >= 0) v.ally = NickOf(ally);
    else if (allies.length > 0) v.ally = NickOf(allies[Math.min(allies.length - 1, Math.floor(Rand() * allies.length))]);
    if (target >= 0) {
        v.t = NickOf(target);
        v.tk = Kda(target);
        v.d = `${GetHeroDeaths(target)}`;
        v.tlvl = `${GetHeroLevel(target)}`;
        const h = humans[target];
        if (h !== undefined && h.quote !== undefined) v.q = h.quote;
    }
    return v;
}

/** Hero-specific lines: roasts of the target's hero, or the speaker's own hero catchphrases. */
function HeroLines(kind: Kind, speaker: number, target: number): string[] {
    if (kind === "hero_taunt" && target >= 0) return HERO_TARGET[HeroKey(target)] ?? [];
    if (kind === "hero_self") return HERO_SELF[HeroKey(speaker)] ?? [];
    return [];
}

function HeroKey(pid: number): string {
    return (GetSelectedHeroName(pid) ?? "").replace("npc_dota_hero_", "");
}

function Pool(kind: Kind, persona: Persona.PersonaName, harshOnly: boolean, hero: string[] = []): string[] {
    const set = LINES[kind];
    const harsh = Level() >= 3 && set.harsh !== undefined ? set.harsh : [];
    const extra = Custom()[kind] ?? [];
    if (harshOnly && harsh.length + extra.length > 0) return [...harsh, ...extra];
    const own = set.persona !== undefined ? set.persona[persona] ?? [] : [];
    // Hero lines count three times, so the hero roast usually wins over the generic ones.
    return [...set.mild, ...harsh, ...own, ...own, ...extra, ...hero, ...hero, ...hero];
}

function TeamBudget(now: number): boolean {
    sentTimes = sentTimes.filter(t => now - t < 60);
    return sentTimes.length < TEAM_PER_MIN;
}

const NO_LAUGH: Kind[] = [
    "spam", "death_tilt", "death_calm", "death_again", "afk_excuse", "muted", "muted_same", "wrong_chat", "our_ancient_low", "desperate",
    "fight_lost", "throw", "tower_lost", "laning_brag",
];

/** Queues a line of `kind` from `speaker` (a bot of ours) about `target` (any player, -1 for none). */
function Say(speaker: number, kind: Kind, target: number, extraDelay = 0, n?: number, ally?: number, extra?: Record<string, string>): boolean {
    if (speaker < 0) return false;
    const now = DotaTime();
    if (now - (lastSpoke[speaker] ?? -999) < BOT_GAP || !TeamBudget(now)) return false;
    const voice = VoiceOf(speaker);
    const always = kind === "muted" || kind === "muted_same";
    if (!always && Rand() >= RateOf(kind)) return false;
    if (voice.style === "silent" && Text.SILENT_KINDS.indexOf(kind) < 0) return false;
    if (!always && Rand() >= Text.STYLE_RATE[voice.style] && voice.style !== "silent") return false;
    if (muted[speaker] && (kind.substring(0, 6) === "reply_" || kind === "pile_on" || kind === "throwback")) return false;
    const persona = PersonaOf(speaker);
    const tilted = Tilted(speaker);
    const h = target >= 0 ? humans[target] : undefined;
    const harshOnly = Level() >= 3 && (tilted || (h !== undefined && h.heat >= 3)) && Rand() < 0.6;
    const vars = Vars(speaker, target, n, ally, extra);
    const hero = HeroLines(kind, speaker, target);
    const line =
        Text.Choose(Text.VoicePool(Pool(kind, persona, harshOnly, hero), voice), recent, vars, Rand) ??
        Text.Choose(Text.VoicePool(Pool(kind, persona, false, hero), voice), recent, vars, Rand);
    if (line === undefined) return false;
    recent.push(line);
    if (recent.length > RECENT_MAX) recent = recent.slice(recent.length - RECENT_MAX);

    const rager = voice.style === "rager";
    const caps = rager ? Rand() < (tilted ? 0.6 : 0.35) : (tilted || persona === "hothead") && Rand() < (tilted ? 0.45 : 0.15);
    const fast = tilted || rager ? 0.6 : 1;
    const parts = Text.Bursts(Text.Fill(line, vars));
    // A laugh after the line, the way each language laughs; a rager's "!!!".
    if (parts.length > 0 && NO_LAUGH.indexOf(kind) < 0 && Text.LangOf(line) === "en") {
        const last = parts.length - 1;
        if (voice.lang === "id" && Rand() < 0.15) parts[last] += Rand() < 0.5 ? " wkwk" : " wkwkwk";
        else if (voice.lang === "ph" && Rand() < 0.12) parts[last] += Rand() < 0.5 ? " haha" : " HAHAHA";
    }
    if (rager && parts.length > 0 && Rand() < 0.3) {
        const last = parts[parts.length - 1];
        const end = last.substring(last.length - 1);
        if (end !== "?" && end !== "!") parts[parts.length - 1] = last + "!!!";
    }
    let due = now + extraDelay;
    const q = queues[speaker] ?? [];
    for (let i = 0; i < parts.length; i++) {
        const typo = Text.Typo(parts[i], kind === "spam" ? 0 : voice.style === "dry" ? 0.03 : 0.07, Rand);
        const text = caps ? typo.text.toUpperCase() : typo.text;
        if (kind === "spam") due += i === 0 ? 0.4 + Rand() * 0.8 : 0.35 + Rand() * 0.35;
        else due += i === 0 ? Text.TypingTime(text, Rand) * fast : (0.3 + text.length * 0.09) * fast;
        q.push({ due, made: now, text, kind, to: target });
        if (typo.fix !== undefined && Rand() < 0.6) {
            due += 0.7 + Rand() * 0.9;
            q.push({ due, made: now, text: caps ? typo.fix.toUpperCase() : typo.fix, kind, to: target });
        }
    }
    queues[speaker] = q;
    lastSpoke[speaker] = due;
    if (kind.substring(0, 6) === "reply_" || kind === "pile_on") {
        if (h !== undefined) h.lastReply = now;
    }
    return true;
}

/** Remembers where `victim` died (at the killing bot's spot) and returns true when it died near there before. */
function SameSpot(victim: number, at: Unit | undefined): boolean {
    if (at === undefined) return false;
    const loc = at.GetLocation();
    const spots = deathSpots[victim] ?? [];
    let same = false;
    for (const s of spots) if ((s.x - loc.x) * (s.x - loc.x) + (s.y - loc.y) * (s.y - loc.y) <= SAME_SPOT * SAME_SPOT) same = true;
    spots.push({ x: loc.x, y: loc.y });
    deathSpots[victim] = spots;
    return same;
}

/** Chance a bot spams a burst instead of a normal line, by style (dry and silent bots never spam). */
function SpamChance(pid: number): number {
    const s = VoiceOf(pid).style;
    return s === "rager" ? 0.3 : s === "normal" ? 0.12 : 0;
}

/** Another bot (not dry or silent) laughs at what just happened, with chance `p`. */
function SpamAlong(exclude: number, target: number, p: number): void {
    if (Rand() >= p) return;
    const pid = PickSpeaker(exclude, other => VoiceOf(other).style === "rager");
    if (pid >= 0 && SpamChance(pid) > 0) Say(pid, "spam", target, 1 + Rand() * 1.5);
}

function OnKill(bot: number, victim: number, firstBlood: boolean): void {
    const key = `${bot}:${victim}`;
    const n = (killsOn[key] ?? 0) + 1;
    killsOn[key] = n;
    const b = OurBots()[bot];
    const sameSpot = SameSpot(victim, b);
    if (firstBlood) fbVictim = victim;
    const now = DotaTime();
    const times = (killTimes[bot] ?? []).filter(t => now - t <= MULTI_WINDOW);
    times.push(now);
    killTimes[bot] = times;
    if (Level() < 2) return;
    const persona = PersonaOf(bot);
    let p = KILL_TALK[persona] + (teamMood === "cocky" ? 0.15 : 0);
    let kind: Kind = "kill";
    let count = n;
    const h = humans[victim];
    const ended = endedStreak[victim] ?? 0;
    if (firstBlood) {
        kind = "first_blood";
        p = 0.8;
    } else if (times.length >= 3) {
        kind = "multi_kill";
        count = times.length;
        p = 0.9;
    } else if (ended >= SHUTDOWN_STREAK && Rand() < 0.8) {
        kind = "shutdown";
        count = ended;
        p = 0.85;
    } else if (GetHeroLevel(victim) - GetHeroLevel(bot) >= UNDERDOG_LEVELS && Rand() < 0.6) {
        kind = "kill_underdog";
        p = Math.max(p, 0.7);
    } else if (h !== undefined && h.quote !== undefined && !muted[bot] && Rand() < 0.7) {
        kind = "throwback";
        p = 0.95;
    } else if (killerOf[bot] === victim || (b !== undefined && Mood.Info(b).grudge === victim)) {
        kind = "revenge";
        p = 0.85;
    } else if (sameSpot && Rand() < 0.5) {
        kind = "same_spot";
        p = Math.max(p, 0.6);
    } else if (n >= 3 && Rand() < 0.55) {
        kind = "kill_again";
        p = Math.max(p, 0.65);
    } else if (victim === fbVictim && Rand() < 0.3) {
        kind = "remember_fb";
    } else if (IsFeeder(victim) && DotaTime() - (lastFeeder[victim] ?? -999) >= FEEDER_GAP && Rand() < 0.45) {
        kind = "feeder";
        p = Math.max(p, 0.6);
        lastFeeder[victim] = DotaTime();
    } else if (GetHeroKills(bot) >= 5 && GetHeroDeaths(bot) <= 2 && Rand() < 0.35) {
        kind = "streak";
    } else if (HERO_TARGET[HeroKey(victim)] !== undefined && Rand() < 0.25) {
        kind = "hero_taunt";
    } else if (HERO_SELF[HeroKey(bot)] !== undefined && Rand() < 0.15) {
        kind = "hero_self";
    }
    // Behind in the game, a kill is a fight back, not "ez".
    if (kind === "kill" && Side() === "behind" && Rand() < 0.75) kind = "kill_behind";
    // Sometimes the killer just spams "xd XDD LMAO" instead of a line.
    if (kind === "kill" && Rand() < SpamChance(bot)) {
        kind = "spam";
        p = 1;
    }
    if (Rand() < p && Say(bot, kind, victim, 0, count)) {
        if (kind === "throwback" && h !== undefined) h.quote = undefined;
        // A teammate laughs along at the funny ones.
        const funny =
            kind === "throwback" || kind === "same_spot" || kind === "kill_again" || kind === "first_blood" || kind === "feeder" || kind === "hero_taunt" || kind === "multi_kill" || kind === "shutdown";
        SpamAlong(bot, victim, funny ? 0.3 : 0.08);
    }
}

function OnDeath(bot: number, killer: number): void {
    const now = DotaTime();
    const persona = PersonaOf(bot);
    const tilted = Tilted(bot);
    let n = 0;
    if (killer >= 0) {
        const key = `${bot}:${killer}`;
        n = (deathsTo[key] ?? 0) + 1;
        deathsTo[key] = n;
        const kills = GetHeroKills(killer);
        if (kills >= 8 && kills >= 3 * Math.max(1, GetHeroDeaths(killer)) && now - (lastSmurf[killer] ?? -999) >= SMURF_GAP && Rand() < 0.4) {
            lastSmurf[killer] = now;
            if (Say(bot, "death_smurf", killer)) return;
        }
        if (n >= 3 && Rand() < 0.5 && Say(bot, "death_again", killer, 0, n)) return;
    }
    if (now - (lastAfk[bot] ?? -999) >= AFK_GAP && Rand() < 0.06) {
        lastAfk[bot] = now;
        if (Say(bot, "afk_excuse", -1, 1 + Rand() * 3)) return;
    }
    if (tilted || persona === "hothead") {
        if (Rand() < 0.55) {
            if (Rand() < 0.4) FlameTeam(bot, killer);
            else Say(bot, "death_tilt", killer);
        }
    } else if (persona === "guardian") {
        if (Rand() < 0.25) Say(bot, "death_calm", killer);
    } else if (Rand() < 0.25) {
        Say(bot, "death_tilt", killer);
    }
}

/** A human dying far more than they kill: 6+ deaths and at least twice their kills plus 3. */
function IsFeeder(pid: number): boolean {
    const d = GetHeroDeaths(pid);
    return d >= 6 && d >= 2 * GetHeroKills(pid) + 3;
}

/** `bot` flames a teammate by name; that teammate (a bot) may talk back, and a third bot may laugh at both. */
function FlameTeam(bot: number, killer: number): void {
    const mates: number[] = [];
    const ours = OurBots();
    for (const k in ours) {
        const pid = Number(k);
        if (pid !== bot) mates.push(pid);
    }
    const ally = mates.length > 0 ? mates[Math.min(mates.length - 1, Math.floor(Rand() * mates.length))] : -1;
    if (!Say(bot, "flame_team", killer, 0, undefined, ally) || ally < 0) return;
    if (Rand() >= 0.4 || !Say(ally, "banter_back", bot, 2 + Rand() * 2)) return;
    if (Rand() < 0.3) {
        const third = PickSpeaker(bot, pid => pid !== ally);
        if (third >= 0 && third !== ally) Say(third, "banter_pile", -1, 5 + Rand() * 2);
    }
}

/** An enemy hero died to creeps, a tower or neutrals: someone on our team points and laughs. */
function OnCreepDeath(victim: number, now: number): void {
    if (Level() < 2 || now - lastCreepDeath < CREEP_GAP || Rand() >= 0.35) return;
    const pid = PickSpeaker(-1);
    if (pid < 0) return;
    lastCreepDeath = now;
    Say(pid, Rand() < SpamChance(pid) ? "spam" : "died_to_creeps", victim, 1 + Rand() * 2);
}

function Scan(now: number): void {
    const ours = GetTeamPlayers(GetTeam());
    const theirs = GetTeamPlayers(GetOpposingTeam());
    const ourScorers: number[] = [];
    const theirScorers: number[] = [];
    const ourDied: number[] = [];
    const theirDied: number[] = [];
    let ourKills = 0;
    let theirKills = 0;
    const track = (pid: number, scorers: number[], died: number[]): number => {
        const k = GetHeroKills(pid);
        const d = GetHeroDeaths(pid);
        const c = counts[pid];
        if (c !== undefined) {
            if (k > c.kills) {
                scorers.push(pid);
                streak[pid] = (streak[pid] ?? 0) + (k - c.kills);
            }
            if (d > c.deaths) {
                died.push(pid);
                endedStreak[pid] = streak[pid] ?? 0;
                streak[pid] = 0;
            }
        }
        counts[pid] = { kills: k, deaths: d };
        return k;
    };
    for (const pid of ours) ourKills += track(pid, ourScorers, ourDied);
    for (const pid of theirs) theirKills += track(pid, theirScorers, theirDied);
    for (const victim of theirDied) {
        enemyDeaths.push(now);
        const killer = ourScorers.length > 0 ? ourScorers[0] : -1;
        if (killer >= 0) {
            HumanOf(victim).lastBot = killer;
            if (IsPlayerBot(killer)) OnKill(killer, victim, ourKills === 1 && theirKills === 0);
        } else if (!IsPlayerBot(victim) || Utils.DebugMode) {
            OnCreepDeath(victim, now);
        }
    }
    for (const victim of ourDied) {
        ourDeaths.push(now);
        const killer = theirScorers.length > 0 ? theirScorers[0] : -1;
        killerOf[victim] = killer;
        if (killer >= 0) HumanOf(killer).lastBot = victim;
        if (IsPlayerBot(victim)) OnDeath(victim, killer);
    }
}

function Fights(now: number): void {
    enemyDeaths = enemyDeaths.filter(t => now - t <= FIGHT_WINDOW);
    ourDeaths = ourDeaths.filter(t => now - t <= FIGHT_WINDOW);
    if (now - lastFightTalk < FIGHT_GAP) return;
    if (enemyDeaths.length >= 3 && ourDeaths.length <= 1) {
        const speaker = PickSpeaker(-1);
        const won: Kind = Side() === "behind" ? "fight_won_behind" : "fight_won";
        if (Say(speaker, won === "fight_won" && Rand() < SpamChance(speaker) * 1.5 ? "spam" : won, -1)) {
            lastFightTalk = now;
            SpamAlong(speaker, -1, 0.3);
        }
    } else if (ourDeaths.length >= 3 && enemyDeaths.length <= 1) {
        if (Say(PickSpeaker(-1, pid => Tilted(pid) || PersonaOf(pid) === "hothead"), "fight_lost", -1)) lastFightTalk = now;
    }
}

function TeamLines(now: number): void {
    const bots = OurBots();
    let any: Unit | undefined;
    for (const k in bots) {
        any = bots[Number(k)];
        break;
    }
    if (any === undefined) return;
    const next = Mood.Info(any).team;
    if (next !== teamMood) {
        teamMood = next;
        if (next !== "even" && now - lastTeamLine >= TEAM_LINE_GAP) {
            const speaker = next === "desperate" ? PickSpeaker(-1, pid => PersonaOf(pid) === "hothead") : PickSpeaker(-1);
            if (Say(speaker, next, -1)) lastTeamLine = now;
        }
    }
    const ancient = (team: number): number => {
        const a = GetAncient(team);
        return a !== null && a !== undefined ? a.GetHealth() / Math.max(1, a.GetMaxHealth()) : 1;
    };
    if (!ancientOurs && ancient(GetTeam()) < 0.25) {
        ancientOurs = true;
        Say(PickSpeaker(-1), "our_ancient_low", -1);
    }
    if (!ancientTheirs && ancient(GetOpposingTeam()) < 0.25) {
        ancientTheirs = true;
        Say(PickSpeaker(-1), "their_ancient_low", -1);
    }
    Swing(now);
    TowerLines(now);
    for (const k in bots) {
        const pid = Number(k);
        const has = bots[pid].IsAlive() && bots[pid].FindItemSlot("item_aegis") >= 0;
        if (has && !hadAegis[pid]) Say(pid, "aegis", -1, 1 + Rand() * 2);
        hadAegis[pid] = has;
    }
    if (!bragDone && now >= BRAG_TIME) {
        bragDone = true;
        // The core with the most last hits, if they are worth it ({lh} is set only then).
        let best = -1;
        let most = -1;
        for (const k in bots) {
            const lh = bots[Number(k)].GetLastHits();
            if (lh > most) {
                most = lh;
                best = Number(k);
            }
        }
        if (best >= 0 && Rand() < 0.6) Say(best, "laning_brag", -1);
    }
}

/** The team turned the game around (behind -> ahead) or threw its lead (ahead -> behind). */
function Swing(now: number): void {
    const s = Side();
    if (s === "even") return;
    const before = side;
    side = s;
    if (before === undefined || before === s || now - lastSwing < SWING_GAP) return;
    lastSwing = now;
    if (s === "ahead") Say(PickSpeaker(-1), "comeback", -1, 1 + Rand() * 2);
    else Say(PickSpeaker(-1, pid => Tilted(pid) || PersonaOf(pid) === "hothead"), "throw", -1, 1 + Rand() * 2);
}

const LANES = ["top", "top", "top", "mid", "mid", "mid", "bot", "bot", "bot", "base", "base"];
const TIERS = [1, 2, 3, 1, 2, 3, 1, 2, 3, 4, 4];

/** A tower fell since the last update: ours ("tower_lost") or theirs ("tower_taken"), by lane and tier. */
function TowerLines(now: number): void {
    const first = towerAlive === undefined;
    const alive: Record<string, boolean> = towerAlive ?? {};
    let fell: { ours: boolean; i: number } | undefined;
    for (const team of [GetTeam(), GetOpposingTeam()]) {
        for (let i = 0; i <= 10; i++) {
            const t = GetTower(team, i);
            const up = t !== null && t !== undefined && t.IsAlive();
            const key = `${team}:${i}`;
            if (!first && alive[key] === true && !up) fell = { ours: team === GetTeam(), i };
            alive[key] = up;
        }
    }
    towerAlive = alive;
    if (fell === undefined || now - lastTowerLine < TOWER_GAP || Rand() >= 0.6) return;
    const extra = { lane: LANES[fell.i] };
    const speaker = fell.ours ? PickSpeaker(-1, pid => Tilted(pid) || PersonaOf(pid) === "hothead") : PickSpeaker(-1);
    if (Say(speaker, fell.ours ? "tower_lost" : "tower_taken", -1, 1 + Rand() * 2, TIERS[fell.i], undefined, extra)) lastTowerLine = now;
}

function ReplyKind(intent: Text.Intent): Kind {
    if (intent === "gg" || intent === "end") {
        const bots = OurBots();
        let lead = 0;
        for (const k in bots) {
            lead = Mood.Info(bots[Number(k)]).lead;
            break;
        }
        return `reply_${intent}_${lead >= 0 ? "ahead" : "behind"}` as Kind;
    }
    return `reply_${intent}` as Kind;
}

function OnChat(c: ChatEvent): void {
    const pid = c.player_id;
    if (Utils.DebugMode)
        print(`CHATIN team=${GetTeam()} t=${Math.floor(DotaTime())} pid=${pid} bot=${IsPlayerBot(pid)} ally=${IsTeamPlayer(pid)} teamonly=${c.team_only} text=${c.string}`);
    if (pid === undefined || c.team_only || IsTeamPlayer(pid)) return;
    if (IsPlayerBot(pid) && !Utils.DebugMode) return;
    const now = DotaTime();
    const text = c.string ?? "";
    const intent = Text.Classify(text);
    const h = HumanOf(pid);
    h.heat = Math.max(0, h.heat - Math.floor((now - h.lastMsg) / HEAT_DECAY));
    h.lastMsg = now;
    if (Text.TRASH_INTENTS.indexOf(intent) >= 0) {
        h.heat += intent === "ez" ? 2 : 1;
        if (intent !== "qmark" && text.length <= QUOTE_MAX) h.quote = text.toLowerCase();
    } else if (intent === "compliment" || intent === "laugh" || intent === "greet") {
        h.heat = Math.max(0, h.heat - 1);
    }
    h.msgTimes = h.msgTimes.filter(t => now - t < 60);
    h.msgTimes.push(now);
    if (intent === "greet") {
        if (h.greeted) return;
        h.greeted = true;
    }

    // A human who spams gets one bot (not a rager) to type "muted" and ignore human chat from then on.
    if (!muteDone && (h.msgTimes.length >= SPAM_COUNT || h.heat >= SPAM_HEAT)) {
        const muter = PickSpeaker(-1, pid => VoiceOf(pid).style === "dry" || VoiceOf(pid).style === "normal", true);
        if (muter >= 0 && VoiceOf(muter).style !== "rager" && Say(muter, "muted", -1, 1 + Rand() * 2)) {
            muteDone = true;
            muted[muter] = true;
            if (Rand() < 0.35) {
                const second = PickSpeaker(muter, undefined, true);
                if (second >= 0 && VoiceOf(second).style !== "rager" && Say(second, "muted_same", -1, 3 + Rand() * 2)) muted[second] = true;
            }
            return;
        }
    }
    if (now - h.lastReply < REPLY_GAP) return;

    // Who answers: the bot the message names, else the bot that last fought this human, else a random one
    // (bots typing the human's language first). A bot that muted all never answers.
    const bots = OurBots();
    const ids: number[] = [];
    const nicks: string[] = [];
    for (const k in bots) {
        ids.push(Number(k));
        nicks.push(NickOf(Number(k)));
    }
    if (ids.length === 0) return;
    const named = Text.FindAddressed(text, nicks);
    if (named >= 0 && muted[ids[named]]) return;
    const lang = Text.LangOf(text);
    let speaker =
        named >= 0
            ? ids[named]
            : bots[h.lastBot] !== undefined && !muted[h.lastBot]
              ? h.lastBot
              : PickSpeaker(-1, lang !== "en" ? pid => VoiceOf(pid).lang === lang : undefined, true);
    if (speaker < 0) return;

    const persona = PersonaOf(speaker);
    let p = REPLY_CHANCE[intent] * (persona === "guardian" ? 0.6 : persona === "hothead" ? 1.2 : 1);
    if (named >= 0) p = Math.max(p, 0.85);
    if (Rand() >= p) return;
    if (!Say(speaker, ReplyKind(intent), pid)) return;
    if (PILE_ON.indexOf(intent) >= 0 && Level() >= 2) {
        const r = Rand();
        if (r < 0.15) Say(PickSpeaker(speaker, undefined, true), "pile_on", pid, 2.5);
        else if (r < 0.25) {
            // Or another bot just laughs at the human.
            const other = PickSpeaker(speaker, undefined, true);
            if (other >= 0 && SpamChance(other) > 0) Say(other, "spam", pid, 2 + Rand() * 1.5);
        }
    }
}

function Update(): void {
    const now = DotaTime();
    if (now - lastUpdate < UPDATE_PERIOD) return;
    lastUpdate = now;
    if (!started && now >= 0) {
        started = true;
        if (Rand() < 0.35) Say(PickSpeaker(-1), "game_start", -1, Rand() * 4);
        // Half the games, one bot types a team-chat line in all chat somewhere between 6:00 and 30:00.
        wrongChatAt = Rand() < 0.5 ? 360 + Rand() * 1440 : -1;
    }
    if (wrongChatAt > 0 && now >= wrongChatAt) {
        const enemies = GetTeamPlayers(GetOpposingTeam());
        const target = enemies.length > 0 ? enemies[Math.min(enemies.length - 1, Math.floor(Rand() * enemies.length))] : -1;
        if (Say(PickSpeaker(-1), "wrong_chat", target)) wrongChatAt = -1;
        else wrongChatAt = now + 30;
    }
    Scan(now);
    Fights(now);
    TeamLines(now);
}

function Flush(bot: Unit): void {
    const pid = bot.GetPlayerID();
    const q = queues[pid];
    const now = DotaTime();
    const dt = Math.max(0, Math.min(2, now - (lastFlush[pid] ?? now)));
    lastFlush[pid] = now;
    if (q === undefined || q.length === 0) return;
    // Old messages held through a long fight are dropped; nobody types "ez" 30 seconds late.
    while (q.length > 0 && now - q[0].made > STALE) q.shift();
    // Hands are busy while the bot takes hero damage: hold everything but a quick "?" / "ez".
    if (q.length > 0 && bot.IsAlive() && bot.WasRecentlyDamagedByAnyHero(2.5) && q[0].text.length > 3) {
        for (const m of q) m.due += dt;
        if (q[0].due < now + 1) q[0].due = now + 1;
        return;
    }
    while (q.length > 0 && q[0].due <= now) {
        const m = q.shift() as Queued;
        bot.ActionImmediate_Chat(m.text, true);
        sentTimes.push(now);
        if (Utils.DebugMode) {
            const to = m.to >= 0 ? (GetSelectedHeroName(m.to) ?? "").replace("npc_dota_hero_", "") : "-";
            print(`TALK team=${GetTeam()} hero=${bot.GetUnitName().replace("npc_dota_hero_", "")} t=${Math.floor(now)} kind=${m.kind} to=${to} text=${m.text}`);
        }
    }
}

/** Called from each bot's courier think (every 0.5 s, alive or dead). Returns true (SafeCall reads nil as an error). */
export function Tick(bot: Unit): boolean {
    if (Level() <= 0 || !bot.IsHero() || bot.IsIllusion()) return true;
    if (!callbackInstalled) {
        callbackInstalled = true;
        InstallChatCallback((c: ChatEvent) => OnChat(c));
    }
    Update();
    Flush(bot);
    return true;
}
