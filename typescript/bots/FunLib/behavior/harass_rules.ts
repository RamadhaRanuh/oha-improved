/**
 * Pure rules of the laning harass (flag `harass`, behavior/harass): no game API, so typescript/tests/harass.test.js
 * runs the same source in Node.
 */

/** A hero with at most this attack range is melee (as behavior/lasthit reads it). */
export const MELEE_RANGE = 300;
/** Our health share must be above this to harass: ranged / melee. */
export const HP_MIN_RANGED = 0.5;
export const HP_MIN_MELEE = 0.6;
/** Enemy lane creeps within CREEP_NEAR of us: at most this many (creep aggro). */
export const CREEPS_MAX = 2;
/** A target may be this far beyond our attack range: ranged / melee. */
export const REACH_RANGED = 150;
export const REACH_MELEE = 50;

export function IsMelee(attackRange: number): boolean {
    return attackRange <= MELEE_RANGE;
}

/** How far (unit centres) an enemy hero may be for a harass hit. */
export function Reach(attackRange: number): number {
    return attackRange + (IsMelee(attackRange) ? REACH_MELEE : REACH_RANGED);
}

export interface Candidate {
    dist: number;
    hp: number; // health share 0..1
    underTower: boolean; // within its own tower's range
}

/**
 * The enemy hero to hit: within `reach`, not under its tower, the lowest health share (then the closest).
 * Returns [index, ""] or [-1, reason]: "tower" when the only ones within reach are under their tower, else "notarget".
 */
export function PickTarget(cands: Candidate[], reach: number): [number, string] {
    let best = -1;
    let towered = false;
    for (let i = 0; i < cands.length; i++) {
        const c = cands[i];
        if (c.dist > reach) continue;
        if (c.underTower) {
            towered = true;
            continue;
        }
        if (best < 0 || c.hp < cands[best].hp || (c.hp === cands[best].hp && c.dist < cands[best].dist)) best = i;
    }
    if (best >= 0) return [best, ""];
    return [-1, towered ? "tower" : "notarget"];
}

export interface Safety {
    hp: number; // our health share
    melee: boolean;
    creepsNear: number; // enemy lane creeps within CREEP_NEAR of us
    enemiesNear: number; // enemy heroes near us
    alliesNear: number; // allied heroes near us, ourselves included
    atTower: boolean; // we are within an enemy tower's range, or it hit us just now
}

/** "" when a harass hit is safe, else the first reason it is not: hp_low | tower | creeps | outnumbered. */
export function SafetySkip(s: Safety): string {
    if (s.hp <= (s.melee ? HP_MIN_MELEE : HP_MIN_RANGED)) return "hp_low";
    if (s.atTower) return "tower";
    if (s.creepsNear > CREEPS_MAX) return "creeps";
    // Enemies near us may be at most the allied heroes near us + 1 (ourselves counted as that +1).
    if (s.enemiesNear > s.alliesNear) return "outnumbered";
    return "";
}

/**
 * How long after our hit could land on a lane creep that creep must stay out of our last-hit window for a harass
 * hit to be free: one attack period (the cooldown a harass hit costs), within 1.2..2.0 s.
 */
export function LhAhead(secondsPerAttack: number): number {
    return Math.min(2.0, Math.max(1.2, secondsPerAttack + 0.1));
}
