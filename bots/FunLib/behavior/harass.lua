--[[ Generated with https://github.com/TypeScriptToLua/TypeScriptToLua ]]
-- Lua Library inline imports
local function __TS__ArraySort(self, compareFn)
    if compareFn ~= nil then
        table.sort(
            self,
            function(a, b) return compareFn(nil, a, b) < 0 end
        )
    else
        table.sort(self)
    end
    return self
end
-- End of Lua Library inline imports
local ____exports = {}
local ____dota = require(GetScriptDirectory().."/ts_libs/dota/index")
local BotMode = ____dota.BotMode
local Lane = ____dota.Lane
local jmz = require(GetScriptDirectory().."/FunLib/jmz_func")
local Utils = require(GetScriptDirectory().."/FunLib/utils")
local LastHit = require(GetScriptDirectory().."/FunLib/behavior/lasthit")
local Rules = require(GetScriptDirectory().."/FunLib/behavior/harass_rules")
local ACTIVE_UNTIL = 10 * 60
local HARASS_DESIRE = 0.6
local HIT_GAP = 2.5
local ABORT_GAP = 1
local STEP_TIME = 0.5
local STEP_DIST = 250
local CREEP_NEAR = 500
local HERO_NEAR = 1200
local TOWER_RANGE = 850
local TOWER_TARGET = 800
local LANE_NEAR = 1300
local READY_MAX = 0.3
local HOLD_EXTRA = 0.5
local LOG_GAP = 60
local states = {}
local plans = {}
local function StateOf(bot)
    local id = bot:GetPlayerID()
    if states[id] == nil then
        states[id] = {
            t0 = 0,
            atk0 = 0,
            limit = 0,
            nextAt = -90,
            stepUntil = -90,
            acts = 0,
            aborted = 0,
            skips = {},
            logAt = DotaTime(),
            done = false
        }
    end
    return states[id]
end
local function Log(bot, s, final)
    if not Utils.DebugMode or s.done then
        return
    end
    if not final and DotaTime() - s.logAt < LOG_GAP then
        return
    end
    s.logAt = DotaTime()
    if final then
        s.done = true
    end
    local keys = {}
    for k in pairs(s.skips) do
        keys[#keys + 1] = k
    end
    __TS__ArraySort(keys)
    local text = ""
    for ____, k in ipairs(keys) do
        text = text .. ((" " .. k) .. "=") .. tostring(s.skips[k])
    end
    print(((((((((("HARASSSKIP team=" .. tostring(GetTeam())) .. " hero=") .. bot:GetUnitName()) .. " t=") .. tostring(math.floor(DotaTime()))) .. " acts=") .. tostring(s.acts)) .. " aborted=") .. tostring(s.aborted)) .. text)
end
local function Skip(s, reason)
    s.skips[reason] = (s.skips[reason] or 0) + 1
    return 0
end
local function Rate(u)
    local a = u:GetAttackSpeed()
    if a > 10 then
        a = a / 100
    end
    return math.max(0.2, a)
end
--- Seconds until our attack may start, and the wind-up (s).
local function AttackTiming(bot)
    local ap = bot:GetAttackPoint() / Rate(bot)
    local ready = math.max(
        0,
        bot:GetLastAttackTime() - ap + bot:GetSecondsPerAttack() - GameTime()
    )
    return {ready, ap}
end
local function Dist(a, b)
    local dx = a.x - b.x
    local dy = a.y - b.y
    return math.sqrt(dx * dx + dy * dy)
end
--- STEP_DIST away from the enemy creeps near us.
local function StepBack(bot, creeps)
    local x = 0
    local y = 0
    local n = 0
    for ____, c in ipairs(creeps) do
        do
            local __continue18
            repeat
                if not jmz.IsValid(c) then
                    __continue18 = true
                    break
                end
                local l = c:GetLocation()
                x = x + l.x
                y = y + l.y
                n = n + 1
                __continue18 = true
            until true
            if not __continue18 then
                break
            end
        end
    end
    if n == 0 then
        return nil
    end
    local me = bot:GetLocation()
    local dx = me.x - x / n
    local dy = me.y - y / n
    local len = math.sqrt(dx * dx + dy * dy)
    if len < 1 then
        return nil
    end
    return Vector(me.x + dx / len * STEP_DIST, me.y + dy / len * STEP_DIST, me.z)
end
--- Drops a harass hit still in its wind-up: team roam calls it when a last-hit bid wins.
function ____exports.Yield(bot)
    local s = StateOf(bot)
    if s.target ~= nil then
        s.target = nil
        s.aborted = s.aborted + 1
        s.nextAt = GameTime() + ABORT_GAP
    end
    s.stepUntil = -90
end
--- The bid for team roam (0 when there is nothing to do).
function ____exports.Desire(bot)
    local id = bot:GetPlayerID()
    plans[id] = nil
    local s = StateOf(bot)
    local t = DotaTime()
    if t >= ACTIVE_UNTIL then
        Log(bot, s, true)
        return 0
    end
    Log(bot, s, false)
    if t < 0 or not bot:IsAlive() then
        s.target = nil
        return 0
    end
    local now = GameTime()
    if s.target ~= nil then
        local tgt = s.target
        if bot:GetLastAttackTime() > s.atk0 + 0.001 then
            s.target = nil
            s.nextAt = now + HIT_GAP
            if not Rules.IsMelee(bot:GetAttackRange()) and now <= s.t0 + s.limit + STEP_TIME then
                local to = StepBack(
                    bot,
                    bot:GetNearbyLaneCreeps(CREEP_NEAR, true)
                )
                if to ~= nil then
                    s.stepUntil = now + STEP_TIME
                    s.stepTo = to
                end
            end
        elseif not jmz.IsValidHero(tgt) or not tgt:CanBeSeen() or now > s.t0 + s.limit or jmz.IsRetreating(bot) or bot:IsUsingAbility() or bot:IsChanneling() then
            s.target = nil
            s.aborted = s.aborted + 1
            s.nextAt = now + ABORT_GAP
        else
            plans[id] = {act = "keep", target = tgt}
            return HARASS_DESIRE
        end
    end
    if now < s.stepUntil and s.stepTo ~= nil then
        plans[id] = {act = "step", to = s.stepTo}
        return HARASS_DESIRE
    end
    local mode = bot:GetActiveMode()
    if mode ~= BotMode.Laning and mode ~= BotMode.TeamRoam then
        return Skip(s, "mode")
    end
    if bot:IsUsingAbility() or bot:IsChanneling() or bot:IsDisarmed() then
        return Skip(s, "busy")
    end
    if jmz.IsRetreating(bot) then
        return Skip(s, "retreat")
    end
    local lane = bot:GetAssignedLane()
    if lane ~= Lane.Top and lane ~= Lane.Mid and lane ~= Lane.Bot then
        return Skip(s, "lane")
    end
    if GetUnitToLocationDistance(
        bot,
        GetLaneFrontLocation(
            GetTeam(),
            lane,
            0
        )
    ) > LANE_NEAR then
        return Skip(s, "lane")
    end
    if jmz.IsInTeamFight(bot, 1200) then
        return Skip(s, "fight")
    end
    if now < s.nextAt then
        return Skip(s, "cooldown")
    end
    local range = bot:GetAttackRange()
    local melee = Rules.IsMelee(range)
    local enemies = bot:GetNearbyHeroes(HERO_NEAR, true, BotMode.None)
    local towers = bot:GetNearbyTowers(1600, true)
    local units = {}
    local cands = {}
    local enemiesNear = 0
    for ____, e in ipairs(enemies) do
        do
            local __continue42
            repeat
                if not jmz.IsValidHero(e) then
                    __continue42 = true
                    break
                end
                enemiesNear = enemiesNear + 1
                if not e:CanBeSeen() or not jmz.CanBeAttacked(e) or jmz.IsSuspiciousIllusion(e) then
                    __continue42 = true
                    break
                end
                local underTower = false
                for ____, tw in ipairs(towers) do
                    if tw:IsAlive() and Dist(
                        tw:GetLocation(),
                        e:GetLocation()
                    ) <= TOWER_TARGET then
                        underTower = true
                    end
                end
                units[#units + 1] = e
                cands[#cands + 1] = {
                    dist = GetUnitToUnitDistance(bot, e),
                    hp = jmz.GetHP(e),
                    underTower = underTower
                }
                __continue42 = true
            until true
            if not __continue42 then
                break
            end
        end
    end
    local pick, none = unpack(Rules.PickTarget(
        cands,
        Rules.Reach(range)
    ))
    if pick < 0 then
        return Skip(s, none)
    end
    local target = units[pick + 1]
    local atTower = bot:WasRecentlyDamagedByTower(1)
    for ____, tw in ipairs(towers) do
        if tw:IsAlive() and GetUnitToUnitDistance(bot, tw) <= TOWER_RANGE then
            atTower = true
        end
    end
    local alliesNear = 1
    for ____, a in ipairs(bot:GetNearbyHeroes(HERO_NEAR, false, BotMode.None)) do
        if a ~= bot and jmz.IsValidHero(a) then
            alliesNear = alliesNear + 1
        end
    end
    local creepsNear = #bot:GetNearbyLaneCreeps(CREEP_NEAR, true)
    local unsafe = Rules.SafetySkip({
        hp = jmz.GetHP(bot),
        melee = melee,
        creepsNear = creepsNear,
        enemiesNear = enemiesNear,
        alliesNear = alliesNear,
        atTower = atTower
    })
    if unsafe ~= "" then
        return Skip(s, unsafe)
    end
    local ready = unpack(AttackTiming(bot))
    if ready > READY_MAX then
        return Skip(s, "atk_cd")
    end
    if LastHit.CreepSoon(
        bot,
        Rules.LhAhead(bot:GetSecondsPerAttack())
    ) then
        return Skip(s, "lh_soon")
    end
    plans[id] = {
        act = "hit",
        target = target,
        why = "creeps" .. tostring(creepsNear)
    }
    return HARASS_DESIRE
end
--- Acts on the plan Desire made.
function ____exports.Think(bot)
    local id = bot:GetPlayerID()
    local plan = plans[id]
    if plan == nil then
        return
    end
    local s = StateOf(bot)
    if plan.act == "step" then
        if plan.to ~= nil then
            bot:Action_MoveToLocation(plan.to)
        end
        return
    end
    local tgt = plan.target
    if tgt == nil or not jmz.IsValidHero(tgt) then
        return
    end
    if plan.act == "keep" or s.target == tgt then
        if s.target == tgt and bot:GetLastAttackTime() <= s.atk0 + 0.001 and bot:GetAttackTarget() ~= tgt then
            bot:Action_AttackUnit(tgt, true)
        end
        return
    end
    local ready, ap = unpack(AttackTiming(bot))
    local d = GetUnitToUnitDistance(bot, tgt)
    local walk = math.max(
        0,
        d - bot:GetAttackRange() - 40
    ) / math.max(
        200,
        bot:GetCurrentMovementSpeed()
    )
    bot:Action_AttackUnit(tgt, true)
    s.target = tgt
    s.t0 = GameTime()
    s.atk0 = bot:GetLastAttackTime()
    s.limit = math.max(ready, walk) + ap + HOLD_EXTRA
    s.acts = s.acts + 1
    if Utils.DebugMode then
        print(((((((((("HARASS team=" .. tostring(GetTeam())) .. " hero=") .. bot:GetUnitName()) .. " t=") .. tostring(math.floor(DotaTime()))) .. " target=") .. tgt:GetUnitName()) .. " kind=hit why=") .. tostring(plan.why)) .. ((((" hp=" .. string.format(
            "%.2f",
            jmz.GetHP(bot)
        )) .. " thp=") .. string.format(
            "%.2f",
            jmz.GetHP(tgt)
        )) .. " d=") .. tostring(math.floor(d)))
    end
end
return ____exports
