/**
 * Laning harass between last hits (flag `harass`), called from mode_team_roam_generic after the last-hit bid
 * (behavior/lasthit) came out 0.
 *
 * Why (user critique "weak early game: little harassing"): lasthit wins the creep game (+2.4 LH, +5.8 DN at 10:00),
 * but between last hits the bots stand still. Valve's laning Think rarely right-clicks a hero, and the override
 * laning Think (mode_laning_generic shim, a few heroes only) hits for supports with at most one enemy creep near.
 * Hero scripts already cast their lane-harass nukes in ability_item_usage (J.IsLaning branches), so this module
 * right-clicks only.
 *
 * Before ACTIVE_UNTIL, per Desire call (rules in behavior/harass_rules):
 *   - gates: the bot is laning (mode laning or team roam, within LANE_NEAR of its lane front), not casting,
 *     retreating or in a team fight, and HIT_GAP s have passed since its last harass hit;
 *   - target: a visible enemy hero within attack range + 150 (melee + 50), not under its tower, lowest health
 *     share first;
 *   - safe: our health above 50% (melee 60%), not in enemy tower range, at most 2 enemy lane creeps within
 *     CREEP_NEAR, enemy heroes near us at most allied heroes near us (ourselves included), our attack ready;
 *   - free: no lane creep we would take is about to be ours within one attack period after our hit could land
 *     (lasthit.CreepSoon), so the hit's cooldown costs no last hit or deny.
 * Then one attack order (Action_AttackUnit once), held at HARASS_DESIRE until the attack is released; a ranged
 * hero with enemy creeps within CREEP_NEAR then steps STEP_DIST back for STEP_TIME (drops creep aggro), and
 * laning / lasthit take the lane position back. A last-hit or deny bid always wins: team roam asks lasthit first
 * and calls Yield, which drops a harass hit still in its wind-up.
 * HARASS_DESIRE beats laning (0.45 at most) and loses to a last-hit hold (0.7); team roam's lane cap (> 0.9) and
 * persona / mood scaling (arbiter) leave it alone.
 *
 * Debug (Utils.DebugMode), per harass hit:
 *   HARASS team=2 hero=npc_dota_hero_lina t=95 target=npc_dota_hero_axe kind=hit why=creeps1 hp=0.92 thp=0.71 d=640
 * and once a minute per hero (calls of Desire that did not harass, by first failing rule; cumulative):
 *   HARASSSKIP team=2 hero=npc_dota_hero_lina t=120 acts=6 aborted=1 notarget=180 lh_soon=40 creeps=22 ...
 */
import { BotMode, Lane, Unit, Vector } from "bots/ts_libs/dota";
import * as jmz from "bots/FunLib/jmz_func";
import * as Utils from "bots/FunLib/utils";
import * as LastHit from "./lasthit";
import * as Rules from "./harass_rules";

const ACTIVE_UNTIL = 10 * 60;
const HARASS_DESIRE = 0.6;
const HIT_GAP = 2.5; // s after a released harass hit before the next one
const ABORT_GAP = 1; // s after an aborted one
const STEP_TIME = 0.5;
const STEP_DIST = 250;
const CREEP_NEAR = 500;
const HERO_NEAR = 1200; // heroes counted for outnumbered, and the target scan
const TOWER_RANGE = 850; // enemy tower attack range (700) plus a margin, from the bot
const TOWER_TARGET = 800; // a target this close to its tower is under it
const LANE_NEAR = 1300; // the bot is laning while this close to its lane front
const READY_MAX = 0.3; // our attack must be ready within this many s
const HOLD_EXTRA = 0.5; // s beyond the predicted release before a held hit is dropped
const LOG_GAP = 60;

type Act = "hit" | "keep" | "step";
interface Plan {
    act: Act;
    target?: Unit;
    to?: Vector;
    why?: string;
}
interface State {
    target?: Unit; // an issued hit, until the attack is released
    t0: number;
    atk0: number;
    limit: number;
    nextAt: number;
    stepUntil: number;
    stepTo?: Vector;
    acts: number;
    aborted: number;
    skips: Record<string, number>;
    logAt: number;
    done: boolean; // the last HARASSSKIP line after ACTIVE_UNTIL is out
}

// Keyed by player id: required modules are shared by a team's bots.
const states: Record<number, State> = {};
const plans: Record<number, Plan | undefined> = {};

function StateOf(bot: Unit): State {
    const id = bot.GetPlayerID();
    if (states[id] === undefined) states[id] = { t0: 0, atk0: 0, limit: 0, nextAt: -90, stepUntil: -90, acts: 0, aborted: 0, skips: {}, logAt: DotaTime(), done: false };
    return states[id];
}

function Log(bot: Unit, s: State, final: boolean): void {
    if (!Utils.DebugMode || s.done) return;
    if (!final && DotaTime() - s.logAt < LOG_GAP) return;
    s.logAt = DotaTime();
    if (final) s.done = true;
    const keys: string[] = [];
    for (const k in s.skips) keys.push(k);
    keys.sort();
    let text = "";
    for (const k of keys) text += ` ${k}=${s.skips[k]}`;
    print(`HARASSSKIP team=${GetTeam()} hero=${bot.GetUnitName()} t=${Math.floor(DotaTime())} acts=${s.acts} aborted=${s.aborted}${text}`);
}

function Skip(s: State, reason: string): number {
    s.skips[reason] = (s.skips[reason] || 0) + 1;
    return 0;
}

function Rate(u: Unit): number {
    let a = u.GetAttackSpeed();
    if (a > 10) a = a / 100; // some units report percent
    return Math.max(0.2, a);
}

/** Seconds until our attack may start, and the wind-up (s). */
function AttackTiming(bot: Unit): [number, number] {
    const ap = bot.GetAttackPoint() / Rate(bot);
    const ready = Math.max(0, bot.GetLastAttackTime() - ap + bot.GetSecondsPerAttack() - GameTime());
    return [ready, ap];
}

function Dist(a: Vector, b: Vector): number {
    const dx = a.x - b.x;
    const dy = a.y - b.y;
    return Math.sqrt(dx * dx + dy * dy);
}

/** STEP_DIST away from the enemy creeps near us. */
function StepBack(bot: Unit, creeps: Unit[]): Vector | undefined {
    let x = 0;
    let y = 0;
    let n = 0;
    for (const c of creeps) {
        if (!jmz.IsValid(c)) continue;
        const l = c.GetLocation();
        x += l.x;
        y += l.y;
        n++;
    }
    if (n === 0) return undefined;
    const me = bot.GetLocation();
    const dx = me.x - x / n;
    const dy = me.y - y / n;
    const len = Math.sqrt(dx * dx + dy * dy);
    if (len < 1) return undefined;
    return Vector(me.x + (dx / len) * STEP_DIST, me.y + (dy / len) * STEP_DIST, me.z);
}

/** Drops a harass hit still in its wind-up: team roam calls it when a last-hit bid wins. */
export function Yield(bot: Unit): void {
    const s = StateOf(bot);
    if (s.target !== undefined) {
        s.target = undefined;
        s.aborted++;
        s.nextAt = GameTime() + ABORT_GAP;
    }
    s.stepUntil = -90;
}

/** The bid for team roam (0 when there is nothing to do). */
export function Desire(bot: Unit): number {
    const id = bot.GetPlayerID();
    plans[id] = undefined;
    const s = StateOf(bot);
    const t = DotaTime();
    if (t >= ACTIVE_UNTIL) {
        Log(bot, s, true);
        return 0;
    }
    Log(bot, s, false);
    if (t < 0 || !bot.IsAlive()) {
        s.target = undefined;
        return 0;
    }
    const now = GameTime();

    // An issued hit: hold it until the attack is released, or drop it when it can no longer land.
    if (s.target !== undefined) {
        const tgt = s.target;
        if (bot.GetLastAttackTime() > s.atk0 + 0.001) {
            s.target = undefined;
            s.nextAt = now + HIT_GAP;
            // No step for a release seen late (team roam bid something else in between).
            if (!Rules.IsMelee(bot.GetAttackRange()) && now <= s.t0 + s.limit + STEP_TIME) {
                const to = StepBack(bot, bot.GetNearbyLaneCreeps(CREEP_NEAR, true));
                if (to !== undefined) {
                    s.stepUntil = now + STEP_TIME;
                    s.stepTo = to;
                }
            }
        } else if (!jmz.IsValidHero(tgt) || !tgt.CanBeSeen() || now > s.t0 + s.limit || jmz.IsRetreating(bot) || bot.IsUsingAbility() || bot.IsChanneling()) {
            s.target = undefined;
            s.aborted++;
            s.nextAt = now + ABORT_GAP;
        } else {
            plans[id] = { act: "keep", target: tgt };
            return HARASS_DESIRE;
        }
    }
    if (now < s.stepUntil && s.stepTo !== undefined) {
        plans[id] = { act: "step", to: s.stepTo };
        return HARASS_DESIRE;
    }

    const mode = bot.GetActiveMode();
    if (mode !== BotMode.Laning && mode !== BotMode.TeamRoam) return Skip(s, "mode");
    if (bot.IsUsingAbility() || bot.IsChanneling() || bot.IsDisarmed()) return Skip(s, "busy");
    if (jmz.IsRetreating(bot)) return Skip(s, "retreat");
    const lane = bot.GetAssignedLane();
    if (lane !== Lane.Top && lane !== Lane.Mid && lane !== Lane.Bot) return Skip(s, "lane");
    if (GetUnitToLocationDistance(bot, GetLaneFrontLocation(GetTeam(), lane, 0)) > LANE_NEAR) return Skip(s, "lane");
    if (jmz.IsInTeamFight(bot, 1200)) return Skip(s, "fight");
    if (now < s.nextAt) return Skip(s, "cooldown");

    const range = bot.GetAttackRange();
    const melee = Rules.IsMelee(range);
    const enemies = bot.GetNearbyHeroes(HERO_NEAR, true, BotMode.None);
    const towers = bot.GetNearbyTowers(1600, true);
    const units: Unit[] = [];
    const cands: Rules.Candidate[] = [];
    let enemiesNear = 0;
    for (const e of enemies) {
        if (!jmz.IsValidHero(e)) continue;
        enemiesNear++;
        if (!e.CanBeSeen() || !jmz.CanBeAttacked(e) || jmz.IsSuspiciousIllusion(e)) continue;
        let underTower = false;
        for (const tw of towers) if (tw.IsAlive() && Dist(tw.GetLocation(), e.GetLocation()) <= TOWER_TARGET) underTower = true;
        units.push(e);
        cands.push({ dist: GetUnitToUnitDistance(bot, e), hp: jmz.GetHP(e), underTower });
    }
    const [pick, none] = Rules.PickTarget(cands, Rules.Reach(range));
    if (pick < 0) return Skip(s, none);
    const target = units[pick];

    let atTower = bot.WasRecentlyDamagedByTower(1);
    for (const tw of towers) if (tw.IsAlive() && GetUnitToUnitDistance(bot, tw) <= TOWER_RANGE) atTower = true;
    let alliesNear = 1;
    for (const a of bot.GetNearbyHeroes(HERO_NEAR, false, BotMode.None)) if (a !== bot && jmz.IsValidHero(a)) alliesNear++;
    const creepsNear = bot.GetNearbyLaneCreeps(CREEP_NEAR, true).length;
    const unsafe = Rules.SafetySkip({ hp: jmz.GetHP(bot), melee, creepsNear, enemiesNear, alliesNear, atTower });
    if (unsafe !== "") return Skip(s, unsafe);
    const [ready] = AttackTiming(bot);
    if (ready > READY_MAX) return Skip(s, "atk_cd");
    if (LastHit.CreepSoon(bot, Rules.LhAhead(bot.GetSecondsPerAttack()))) return Skip(s, "lh_soon");

    plans[id] = { act: "hit", target, why: `creeps${creepsNear}` };
    return HARASS_DESIRE;
}

/** Acts on the plan Desire made. */
export function Think(bot: Unit): void {
    const id = bot.GetPlayerID();
    const plan = plans[id];
    if (plan === undefined) return;
    const s = StateOf(bot);
    if (plan.act === "step") {
        if (plan.to !== undefined) bot.Action_MoveToLocation(plan.to);
        return;
    }
    const tgt = plan.target;
    if (tgt === undefined || !jmz.IsValidHero(tgt)) return;
    if (plan.act === "keep" || s.target === tgt) {
        // Held until released; once released (Desire not yet run again) issue nothing, so there is no second hit.
        if (s.target === tgt && bot.GetLastAttackTime() <= s.atk0 + 0.001 && bot.GetAttackTarget() !== tgt) bot.Action_AttackUnit(tgt, true);
        return;
    }
    const [ready, ap] = AttackTiming(bot);
    const d = GetUnitToUnitDistance(bot, tgt);
    const walk = Math.max(0, d - bot.GetAttackRange() - 40) / Math.max(200, bot.GetCurrentMovementSpeed());
    bot.Action_AttackUnit(tgt, true);
    s.target = tgt;
    s.t0 = GameTime();
    s.atk0 = bot.GetLastAttackTime();
    s.limit = Math.max(ready, walk) + ap + HOLD_EXTRA;
    s.acts++;
    if (Utils.DebugMode)
        print(
            `HARASS team=${GetTeam()} hero=${bot.GetUnitName()} t=${Math.floor(DotaTime())} target=${tgt.GetUnitName()} kind=hit why=${plan.why}` +
                ` hp=${string.format("%.2f", jmz.GetHP(bot))} thp=${string.format("%.2f", jmz.GetHP(tgt))} d=${Math.floor(d)}`
        );
}
