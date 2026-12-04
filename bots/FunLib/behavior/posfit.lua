--[[ Generated with https://github.com/TypeScriptToLua/TypeScriptToLua ]]
local ____exports = {}
--- A hero stays in a position's pool from this weight on.
____exports.POOL_MIN_WEIGHT = 50
--- Fewer pickable heroes than this: plain OHA's pool for that position.
____exports.POOL_MIN_SIZE = 6
--- Lowest pos-2 weight for a melee mid.
____exports.MELEE_MID_MIN = 60
--- Lowest pos-2 weight for a melee mid when the enemy's (guessed) mid is ranged.
____exports.MELEE_VS_RANGED_MID_MIN = 75
--- An enemy hero counts as their mid from this pos-2 weight on, when pos 2 is also its best position.
____exports.ENEMY_MID_GUESS_MIN = 60
--- Weight points per score point of the fit term: weight 100 adds 2, weight 50 adds 0.
____exports.FIT_SCALE = 25
--- Spread of the random term (roll 0..1 times this), so the same hero does not win every draft. With nothing to
-- counter, 1.5 let one hero take 23% of a position and 2 takes 20% at most (npm test models it); the counter
-- score is about +-0.9 per enemy (median |advantage| 0.77, square-rooted), so counters still lead later picks.
____exports.FIT_JITTER = 2
--- The fit term added to a candidate's counter and synergy score.
function ____exports.FitBonus(weight)
    return (weight - ____exports.POOL_MIN_WEIGHT) / ____exports.FIT_SCALE
end
--- Fit term plus the random term; `roll` is uniform in [0, 1).
function ____exports.FitScore(weight, roll)
    return ____exports.FitBonus(weight) + roll * ____exports.FIT_JITTER
end
--- Lowest pos-2 weight a mid candidate needs: none for a ranged hero, MELEE_MID_MIN for a melee one,
-- MELEE_VS_RANGED_MID_MIN for a melee one when the enemy's mid is known (guessed) to be ranged.
function ____exports.MidMinWeight(ranged, enemyMidRanged)
    if ranged then
        return 0
    end
    if enemyMidRanged == true then
        return ____exports.MELEE_VS_RANGED_MID_MIN
    end
    return ____exports.MELEE_MID_MIN
end
--- Whether a hero with this weight for `position` (1-5) goes into the position's pool.
function ____exports.PoolKeeps(weight, position, ranged)
    if weight < ____exports.POOL_MIN_WEIGHT then
        return false
    end
    if position == 2 and weight < ____exports.MidMinWeight(ranged, nil) then
        return false
    end
    return true
end
--- Best guess of the enemy's mid among the enemy heroes picked so far: the hero with the highest pos-2
-- weight, at least ENEMY_MID_GUESS_MIN and the hero's best position (ties count). Undefined when none.
-- The enemy's real positions live in its own Lua state; in dr-gfc* this guess named a hero in 32% of
-- mid picks and was the real mid 80% of the time (ranged or melee right 90%).
function ____exports.GuessEnemyMid(enemies, weights)
    local best = nil
    local bestW = -1
    for ____, hero in ipairs(enemies) do
        do
            local __continue11
            repeat
                local w = weights[hero]
                if w == nil then
                    __continue11 = true
                    break
                end
                local mid = w[2]
                local top = true
                for ____, v in ipairs(w) do
                    if v > mid then
                        top = false
                    end
                end
                if top and mid >= ____exports.ENEMY_MID_GUESS_MIN and mid > bestW then
                    best = hero
                    bestW = mid
                end
                __continue11 = true
            until true
            if not __continue11 then
                break
            end
        end
    end
    return best
end
return ____exports
