/**
 * Ward traces for every team (Utils.DebugMode only, flag-independent: they change no decision). Called from
 * behavior/trace Tick, which every bot runs each frame; the state here is per team (one Lua VM per team).
 *
 *   WARD team=2 hero=lion t=612 type=obs|sen x=-1234 y=567 pick=2/9
 *     A new allied observer or sentry ward. hero: the allied hero nearest to it (within HERO_NEAR), else "unknown".
 *     pick: the rank of the chosen spot among the weighted candidates (flag `wards`, behavior/wards NotePick),
 *     "-" when the spot did not come from that choice. Fixes the gap where CAST misses last-charge item casts.
 *
 *   WARDSEE team=2 t=600 enemyListed=3/1 enemyListedVisible=1/1 enemyInvis=2/0 enemyLocOk=4 enemyNearOurSentry=1
 *           ownAllied=2/2 enemyInUnitsList=0 sample=-1234,567
 *     Every 30 s of game time (on the 30 s boundary, so both teams print the same t). Counts are observer/sentry.
 *     enemyListed: GetUnitList(UNIT_LIST_ENEMY_WARDS). enemyListedVisible: of those, CanBeSeen() true.
 *     enemyInvis: of those, IsInvisible() true. enemyLocOk: of those, a GetLocation() that is not nil or (0, 0).
 *     enemyNearOurSentry: of those, within TRUE_SIGHT of one of our sentries (revealed by us).
 *     ownAllied: GetUnitList(UNIT_LIST_ALLIED_WARDS). enemyInUnitsList: enemy wards in UNIT_LIST_ENEMIES.
 *     sample: the first listed enemy ward's location. Reading: team A's enemyListed against team B's ownAllied
 *     at the same t; see docs/BEHAVIOR_CHANGES.md (flag `wards`).
 */
import { Unit, UnitType } from "bots/ts_libs/dota";
import * as Utils from "bots/FunLib/utils";

const OBS = "npc_dota_observer_wards";
const SEN = "npc_dota_sentry_wards";
const SCAN = 0.5;
const SEE_PERIOD = 30;
const HERO_NEAR = 800;
const TRUE_SIGHT = 1000;
const PICK_KEEP = 90; // s a noted pick stays attached to its bot

let scanAt = -999;
let seeSlot = -999;
let known: Record<string, boolean> = {};
const picks: Record<number, { text: string; at: number }> = {};

function Kind(u: Unit): string {
    const n = u.GetUnitName();
    if (n === OBS) return "obs";
    if (n === SEN) return "sen";
    return "";
}

function Short(u: Unit): string {
    return u.GetUnitName().replace("npc_dota_hero_", "");
}

/** Flag `wards`: the bot chose its observer spot as rank `rank` of `n` weighted candidates. */
export function NotePick(id: number, rank: number, n: number): void {
    picks[id] = { text: `${rank}/${n}`, at: DotaTime() };
}

function Nearest(w: Unit): Unit | null {
    let best: Unit | null = null;
    let bestD = HERO_NEAR;
    for (const h of GetUnitList(UnitType.AlliedHeroes)) {
        if (h === null || h === undefined || !h.IsAlive() || h.IsIllusion()) continue;
        const d = GetUnitToUnitDistance(h, w);
        if (d <= bestD) {
            bestD = d;
            best = h;
        }
    }
    return best;
}

function Scan(now: number): void {
    const seen: Record<string, boolean> = {};
    for (const w of GetUnitList(UnitType.AlliedWards)) {
        if (w === null || w === undefined || w.IsNull()) continue;
        const kind = Kind(w);
        if (kind === "") continue;
        const l = w.GetLocation();
        const key = `${kind}:${Math.floor(l.x / 16)}:${Math.floor(l.y / 16)}`;
        seen[key] = true;
        if (known[key] === true) continue;
        const h = Nearest(w);
        let pick = "-";
        if (h !== null && kind === "obs") {
            const p = picks[h.GetPlayerID()];
            if (p !== undefined && now - p.at <= PICK_KEEP) {
                pick = p.text;
                delete picks[h.GetPlayerID()];
            }
        }
        print(`WARD team=${GetTeam()} hero=${h !== null ? Short(h) : "unknown"} t=${Math.floor(now)} type=${kind} x=${Math.floor(l.x)} y=${Math.floor(l.y)} pick=${pick}`);
    }
    known = seen;
}

function SafeBool(f: () => boolean): boolean {
    const [ok, v] = pcall(f);
    return ok && v === true;
}

function See(now: number): void {
    const enemy = GetUnitList(UnitType.EnemyWards);
    const own = GetUnitList(UnitType.AlliedWards);
    const ourSentries: Unit[] = [];
    let ownObs = 0;
    let ownSen = 0;
    for (const w of own) {
        if (w === null || w === undefined) continue;
        const k = Kind(w);
        if (k === "obs") ownObs++;
        else if (k === "sen") {
            ownSen++;
            ourSentries.push(w);
        }
    }
    let lObs = 0;
    let lSen = 0;
    let vObs = 0;
    let vSen = 0;
    let iObs = 0;
    let iSen = 0;
    let locOk = 0;
    let nearSentry = 0;
    let sample = "-";
    for (const w of enemy) {
        if (w === null || w === undefined) continue;
        const k = Kind(w);
        if (k === "") continue;
        const obs = k === "obs";
        if (obs) lObs++;
        else lSen++;
        if (SafeBool(() => w.CanBeSeen())) {
            if (obs) vObs++;
            else vSen++;
        }
        if (SafeBool(() => w.IsInvisible())) {
            if (obs) iObs++;
            else iSen++;
        }
        const [ok, l] = pcall(() => w.GetLocation());
        if (ok && l !== undefined && l !== null && (l.x !== 0 || l.y !== 0)) {
            locOk++;
            if (sample === "-") sample = `${Math.floor(l.x)},${Math.floor(l.y)}`;
            for (const s of ourSentries) {
                if (GetUnitToLocationDistance(s, l) <= TRUE_SIGHT) {
                    nearSentry++;
                    break;
                }
            }
        }
    }
    let inUnits = 0;
    for (const u of GetUnitList(UnitType.Enemies)) {
        if (u !== null && u !== undefined && Kind(u) !== "") inUnits++;
    }
    print(
        `WARDSEE team=${GetTeam()} t=${Math.floor(now)} enemyListed=${lObs}/${lSen} enemyListedVisible=${vObs}/${vSen} enemyInvis=${iObs}/${iSen} enemyLocOk=${locOk} enemyNearOurSentry=${nearSentry} ownAllied=${ownObs}/${ownSen} enemyInUnitsList=${inUnits} sample=${sample}`
    );
}

/** Returns true. Every bot of the team calls it; the team prints once per period. */
export function Tick(): boolean {
    if (!Utils.DebugMode) return true;
    const now = DotaTime();
    if (now - scanAt >= SCAN) {
        scanAt = now;
        Scan(now);
    }
    const slot = Math.floor(now / SEE_PERIOD);
    if (slot !== seeSlot) {
        const first = seeSlot === -999;
        seeSlot = slot;
        if (!first) See(slot * SEE_PERIOD);
    }
    return true;
}
