/**
 * Flag `posfit` (bots/hero_selection.lua): bots draft heroes that fit the position they will play.
 *
 * Plain OHA keeps a hero in a position's pool when its weight (FunLib/aba_hero_pos_weights) beats
 * RandomInt(5, 50), so a weight-25 mid got in about 43% of the time, and the weight only scaled the
 * counter score, which is 0 before the enemy has picked. In free-draft batches (true positions from
 * DRAFTPICK) 27% of mids had a weight under 50 and won 36% against 55%; a melee mid against a ranged mid
 * won 45%. With the flag, for the flagged team's bot picks only:
 *   - pool: weight >= 50 for the position (a melee mid >= 60), else plain OHA's rule if fewer than 6 heroes;
 *   - score: counter + synergy + (weight - 50) / 25 + a small random term, then plain OHA's top-5 fuzz;
 *   - mid: a melee candidate needs 60, or 75 when the enemy's guessed mid is ranged.
 *
 * Pure (no game API), so npm test runs the same source as JavaScript.
 */

/** A hero stays in a position's pool from this weight on. */
export const POOL_MIN_WEIGHT = 50;
/** Fewer pickable heroes than this: plain OHA's pool for that position. */
export const POOL_MIN_SIZE = 6;
/** Lowest pos-2 weight for a melee mid. */
export const MELEE_MID_MIN = 60;
/** Lowest pos-2 weight for a melee mid when the enemy's (guessed) mid is ranged. */
export const MELEE_VS_RANGED_MID_MIN = 75;
/** An enemy hero counts as their mid from this pos-2 weight on, when pos 2 is also its best position. */
export const ENEMY_MID_GUESS_MIN = 60;
/** Weight points per score point of the fit term: weight 100 adds 2, weight 50 adds 0. */
export const FIT_SCALE = 25;
/**
 * Spread of the random term (roll 0..1 times this), so the same hero does not win every draft. With nothing to
 * counter, 1.5 let one hero take 23% of a position and 2 takes 20% at most (npm test models it); the counter
 * score is about +-0.9 per enemy (median |advantage| 0.77, square-rooted), so counters still lead later picks.
 */
export const FIT_JITTER = 2;

/** The fit term added to a candidate's counter and synergy score. */
export function FitBonus(weight: number): number {
    return (weight - POOL_MIN_WEIGHT) / FIT_SCALE;
}

/** Fit term plus the random term; `roll` is uniform in [0, 1). */
export function FitScore(weight: number, roll: number): number {
    return FitBonus(weight) + roll * FIT_JITTER;
}

/**
 * Lowest pos-2 weight a mid candidate needs: none for a ranged hero, MELEE_MID_MIN for a melee one,
 * MELEE_VS_RANGED_MID_MIN for a melee one when the enemy's mid is known (guessed) to be ranged.
 */
export function MidMinWeight(ranged: boolean, enemyMidRanged: boolean | undefined): number {
    if (ranged) return 0;
    if (enemyMidRanged === true) return MELEE_VS_RANGED_MID_MIN;
    return MELEE_MID_MIN;
}

/** Whether a hero with this weight for `position` (1-5) goes into the position's pool. */
export function PoolKeeps(weight: number, position: number, ranged: boolean): boolean {
    if (weight < POOL_MIN_WEIGHT) return false;
    if (position === 2 && weight < MidMinWeight(ranged, undefined)) return false;
    return true;
}

/**
 * Best guess of the enemy's mid among the enemy heroes picked so far: the hero with the highest pos-2
 * weight, at least ENEMY_MID_GUESS_MIN and the hero's best position (ties count). Undefined when none.
 * The enemy's real positions live in its own Lua state; in dr-gfc* this guess named a hero in 32% of
 * mid picks and was the real mid 80% of the time (ranged or melee right 90%).
 */
export function GuessEnemyMid(enemies: string[], weights: { [hero: string]: number[] | undefined }): string | undefined {
    let best: string | undefined = undefined;
    let bestW = -1;
    for (const hero of enemies) {
        const w = weights[hero];
        if (w === undefined) continue;
        const mid = w[1];
        let top = true;
        for (const v of w) if (v > mid) top = false;
        if (top && mid >= ENEMY_MID_GUESS_MIN && mid > bestW) {
            best = hero;
            bestW = mid;
        }
    }
    return best;
}
