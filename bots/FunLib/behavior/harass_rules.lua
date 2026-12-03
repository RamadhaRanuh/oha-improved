--[[ Generated with https://github.com/TypeScriptToLua/TypeScriptToLua ]]
local ____exports = {}
--- A hero with at most this attack range is melee (as behavior/lasthit reads it).
____exports.MELEE_RANGE = 300
--- Our health share must be above this to harass: ranged / melee.
____exports.HP_MIN_RANGED = 0.5
____exports.HP_MIN_MELEE = 0.6
--- Enemy lane creeps within CREEP_NEAR of us: at most this many (creep aggro).
____exports.CREEPS_MAX = 2
--- A target may be this far beyond our attack range: ranged / melee.
____exports.REACH_RANGED = 150
____exports.REACH_MELEE = 50
function ____exports.IsMelee(attackRange)
    return attackRange <= ____exports.MELEE_RANGE
end
--- How far (unit centres) an enemy hero may be for a harass hit.
function ____exports.Reach(attackRange)
    return attackRange + (____exports.IsMelee(attackRange) and ____exports.REACH_MELEE or ____exports.REACH_RANGED)
end
--- The enemy hero to hit: within `reach`, not under its tower, the lowest health share (then the closest).
-- Returns [index, ""] or [-1, reason]: "tower" when the only ones within reach are under their tower, else "notarget".
function ____exports.PickTarget(cands, reach)
    local best = -1
    local towered = false
    do
        local i = 0
        while i < #cands do
            do
                local __continue5
                repeat
                    local c = cands[i + 1]
                    if c.dist > reach then
                        __continue5 = true
                        break
                    end
                    if c.underTower then
                        towered = true
                        __continue5 = true
                        break
                    end
                    if best < 0 or c.hp < cands[best + 1].hp or c.hp == cands[best + 1].hp and c.dist < cands[best + 1].dist then
                        best = i
                    end
                    __continue5 = true
                until true
                if not __continue5 then
                    break
                end
            end
            i = i + 1
        end
    end
    if best >= 0 then
        return {best, ""}
    end
    return {-1, towered and "tower" or "notarget"}
end
--- "" when a harass hit is safe, else the first reason it is not: hp_low | tower | creeps | outnumbered.
function ____exports.SafetySkip(s)
    if s.hp <= (s.melee and ____exports.HP_MIN_MELEE or ____exports.HP_MIN_RANGED) then
        return "hp_low"
    end
    if s.atTower then
        return "tower"
    end
    if s.creepsNear > ____exports.CREEPS_MAX then
        return "creeps"
    end
    if s.enemiesNear > s.alliesNear then
        return "outnumbered"
    end
    return ""
end
--- How long after our hit could land on a lane creep that creep must stay out of our last-hit window for a harass
-- hit to be free: one attack period (the cooldown a harass hit costs), within 1.2..2.0 s.
function ____exports.LhAhead(secondsPerAttack)
    return math.min(
        2,
        math.max(1.2, secondsPerAttack + 0.1)
    )
end
return ____exports
