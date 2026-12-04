--[[ Generated with https://github.com/TypeScriptToLua/TypeScriptToLua ]]
local ____exports = {}
____exports.RADIANT = 2
--- A spot this far past the river diagonal (x + y = 0) is on one side's half; within it, the river.
____exports.SIDE_MARGIN = 1500
--- A spot this far past the diagonal on the enemy side is in the enemy third (deep).
____exports.DEEP_MARGIN = 5000
--- Observer spot weights.
____exports.RECENT_TIME = 480
____exports.RECENT_FACTOR = 0.15
____exports.USED_FACTOR = 0.6
____exports.DIST_SCALE = 3000
____exports.PLAN_NEAR = 2500
____exports.PLAN_BONUS = 3
____exports.ROSHAN_NEAR = 2000
____exports.ROSHAN_BONUS = 2
____exports.ENEMY_HALF_FACTOR = 0.5
____exports.DEEP_AHEAD_FACTOR = 0.6
--- Sentry stock.
____exports.SENTRY_FROM = 8 * 60
____exports.SENTRY_KEEP = 2
____exports.SENTRY_MARGIN = 200
function ____exports.Dist(a, b)
    local dx = a.x - b.x
    local dy = a.y - b.y
    return math.sqrt(dx * dx + dy * dy)
end
--- Distance from p to the segment a-b.
function ____exports.DistToSegment(p, a, b)
    local vx = b.x - a.x
    local vy = b.y - a.y
    local len2 = vx * vx + vy * vy
    if len2 < 1 then
        return ____exports.Dist(p, a)
    end
    local t = ((p.x - a.x) * vx + (p.y - a.y) * vy) / len2
    t = math.max(
        0,
        math.min(1, t)
    )
    return ____exports.Dist(p, {x = a.x + t * vx, y = a.y + t * vy})
end
--- How far a spot is into the enemy's half for `team` (negative: our half).
function ____exports.EnemyDepth(p, team)
    local d = p.x + p.y
    return team == ____exports.RADIANT and d or -d
end
function ____exports.SideOf(p, team)
    local d = ____exports.EnemyDepth(p, team)
    if d >= ____exports.DEEP_MARGIN then
        return "deep"
    end
    if d >= ____exports.SIDE_MARGIN then
        return "enemy"
    end
    if d <= -____exports.SIDE_MARGIN then
        return "own"
    end
    return "river"
end
--- Situation value of an observer spot (before recency and distance). 0: not allowed now.
function ____exports.SpotValue(p, c)
    local side = ____exports.SideOf(p, c.team)
    local v = 1
    if side == "deep" then
        v = c.ahead and ____exports.DEEP_AHEAD_FACTOR or 0
    elseif side == "enemy" then
        v = ____exports.ENEMY_HALF_FACTOR
    end
    if v <= 0 then
        return 0
    end
    if c.plan ~= nil and ____exports.Dist(p, c.plan) <= ____exports.PLAN_NEAR then
        v = v * ____exports.PLAN_BONUS
    end
    for ____, r in ipairs(c.roshan) do
        if ____exports.Dist(p, r) <= ____exports.ROSHAN_NEAR then
            v = v * ____exports.ROSHAN_BONUS
            break
        end
    end
    return v
end
--- Recency factor from the last time this team planted near the spot (undefined: never this game).
function ____exports.Recency(lastUsed, now)
    if lastUsed == nil then
        return 1
    end
    local ago = now - lastUsed
    if ago < ____exports.RECENT_TIME then
        return ____exports.RECENT_FACTOR + (____exports.USED_FACTOR - ____exports.RECENT_FACTOR) * math.max(0, ago / ____exports.RECENT_TIME)
    end
    return ____exports.USED_FACTOR
end
function ____exports.SpotWeight(p, lastUsed, c)
    local v = ____exports.SpotValue(p, c)
    if v <= 0 then
        return 0
    end
    return v * ____exports.Recency(lastUsed, c.now) / (1 + ____exports.Dist(p, c.from) / ____exports.DIST_SCALE)
end
--- Weighted random pick: index into `weights` for a roll r in [0, 1), -1 when every weight is 0.
-- Returns [index, rank] where rank is 1 for the highest weight (ties: the earlier index ranks first).
function ____exports.PickWeighted(weights, r)
    local total = 0
    for ____, w in ipairs(weights) do
        if w > 0 then
            total = total + w
        end
    end
    if total <= 0 then
        return {-1, 0}
    end
    local acc = 0
    local pick = -1
    local roll = r * total
    do
        local i = 0
        while i < #weights do
            do
                local __continue28
                repeat
                    if weights[i + 1] <= 0 then
                        __continue28 = true
                        break
                    end
                    acc = acc + weights[i + 1]
                    pick = i
                    if roll < acc then
                        break
                    end
                    __continue28 = true
                until true
                if not __continue28 then
                    break
                end
            end
            i = i + 1
        end
    end
    local rank = 1
    do
        local i = 0
        while i < #weights do
            do
                local __continue31
                repeat
                    if i == pick then
                        __continue31 = true
                        break
                    end
                    if weights[i + 1] > weights[pick + 1] or weights[i + 1] == weights[pick + 1] and i < pick then
                        rank = rank + 1
                    end
                    __continue31 = true
                until true
                if not __continue31 then
                    break
                end
            end
            i = i + 1
        end
    end
    return {pick, rank}
end
--- Keep SENTRY_KEEP sentries on a support after SENTRY_FROM, with SENTRY_MARGIN gold left over.
function ____exports.WantSentry(c)
    if c.pos < 4 or c.now < ____exports.SENTRY_FROM then
        return false
    end
    if c.charges >= ____exports.SENTRY_KEEP or c.stock < 1 or not c.freeSlot or c.courierBusy then
        return false
    end
    return c.gold >= math.max(c.cost + ____exports.SENTRY_MARGIN, c.need)
end
--- 3+ allies (the bot included) within `radius` of the bot and an enemy hero seen near them: a fight is likely.
function ____exports.FightLikely(allies, ____self, enemies, radius, enemyRadius)
    local n = 0
    local cx = 0
    local cy = 0
    for ____, a in ipairs(allies) do
        if ____exports.Dist(a, ____self) <= radius then
            n = n + 1
            cx = cx + a.x
            cy = cy + a.y
        end
    end
    if n < 3 then
        return false
    end
    local c = {x = cx / n, y = cy / n}
    for ____, e in ipairs(enemies) do
        if ____exports.Dist(e, c) <= enemyRadius then
            return true
        end
    end
    return false
end
--- The centre of the allies within `radius` of the bot (the bot included).
function ____exports.Centroid(allies, ____self, radius)
    local n = 0
    local cx = 0
    local cy = 0
    for ____, a in ipairs(allies) do
        if ____exports.Dist(a, ____self) <= radius then
            n = n + 1
            cx = cx + a.x
            cy = cy + a.y
        end
    end
    return n > 0 and ({x = cx / n, y = cy / n}) or ____self
end
--- Spot key for memory (team-level): rounded to a 200-unit grid.
function ____exports.Key(p)
    return (tostring(math.floor(p.x / 200)) .. ":") .. tostring(math.floor(p.y / 200))
end
return ____exports
