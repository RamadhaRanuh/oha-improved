--[[ Generated with https://github.com/TypeScriptToLua/TypeScriptToLua ]]
-- Lua Library inline imports
local __TS__StringSplit
do
    local sub = string.sub
    local find = string.find
    function __TS__StringSplit(source, separator, limit)
        if limit == nil then
            limit = 4294967295
        end
        if limit == 0 then
            return {}
        end
        local result = {}
        local resultIndex = 1
        if separator == nil or separator == "" then
            for i = 1, #source do
                result[resultIndex] = sub(source, i, i)
                resultIndex = resultIndex + 1
            end
        else
            local currentPos = 1
            while resultIndex <= limit do
                local startPos, endPos = find(source, separator, currentPos, true)
                if not startPos then
                    break
                end
                result[resultIndex] = sub(source, currentPos, startPos - 1)
                resultIndex = resultIndex + 1
                currentPos = endPos + 1
            end
            if resultIndex <= limit then
                result[resultIndex] = sub(source, currentPos)
            end
        end
        return result
    end
end

local function __TS__StringTrim(self)
    local result = string.gsub(self, "^[%s ﻿]*(.-)[%s ﻿]*$", "%1")
    return result
end

local function __TS__StringStartsWith(self, searchString, position)
    if position == nil or position < 0 then
        position = 0
    end
    return string.sub(self, position + 1, #searchString + position) == searchString
end

local function __TS__StringIncludes(self, searchString, position)
    if not position then
        position = 1
    else
        position = position + 1
    end
    local index = string.find(self, searchString, position, true)
    return index ~= nil
end

local function __TS__StringSubstring(self, start, ____end)
    if ____end ~= ____end then
        ____end = 0
    end
    if ____end ~= nil and start > ____end then
        start, ____end = ____end, start
    end
    if start >= 0 then
        start = start + 1
    else
        start = 1
    end
    if ____end ~= nil and ____end < 0 then
        ____end = 0
    end
    return string.sub(self, start, ____end)
end

local __TS__StringReplace
do
    local sub = string.sub
    function __TS__StringReplace(source, searchValue, replaceValue)
        local startPos, endPos = string.find(source, searchValue, nil, true)
        if not startPos then
            return source
        end
        local before = sub(source, 1, startPos - 1)
        local replacement = type(replaceValue) == "string" and replaceValue or replaceValue(nil, searchValue, startPos - 1, source)
        local after = sub(source, endPos + 1)
        return (before .. replacement) .. after
    end
end

local function __TS__ArrayFilter(self, callbackfn, thisArg)
    local result = {}
    local len = 0
    for i = 1, #self do
        if callbackfn(thisArg, self[i], i - 1, self) then
            len = len + 1
            result[len] = self[i]
        end
    end
    return result
end

local function __TS__ArrayMap(self, callbackfn, thisArg)
    local result = {}
    for i = 1, #self do
        result[i] = callbackfn(thisArg, self[i], i - 1, self)
    end
    return result
end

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

local function __TS__NumberToFixed(self, fractionDigits)
    if math.abs(self) >= 1e+21 or self ~= self then
        return tostring(self)
    end
    local f = math.floor(fractionDigits or 0)
    if f < 0 or f > 99 then
        error("toFixed() digits argument must be between 0 and 99", 0)
    end
    return string.format(
        ("%." .. tostring(f)) .. "f",
        self
    )
end

local function __TS__ArrayIncludes(self, searchElement, fromIndex)
    if fromIndex == nil then
        fromIndex = 0
    end
    local len = #self
    local k = fromIndex
    if fromIndex < 0 then
        k = len + fromIndex
    end
    if k < 0 then
        k = 0
    end
    for i = k + 1, len do
        if self[i] == searchElement then
            return true
        end
    end
    return false
end
-- End of Lua Library inline imports
local ____exports = {}
local Short, Bots, ById, Members
local ____dota = require(GetScriptDirectory().."/ts_libs/dota/index")
local BotMode = ____dota.BotMode
local Lane = ____dota.Lane
local Tower = ____dota.Tower
local UnitType = ____dota.UnitType
local jmz = require(GetScriptDirectory().."/FunLib/jmz_func")
local Utils = require(GetScriptDirectory().."/FunLib/utils")
local Brain = require(GetScriptDirectory().."/FunLib/behavior/team_brain")
local Group = require(GetScriptDirectory().."/FunLib/behavior/group")
local Persona = require(GetScriptDirectory().."/FunLib/behavior/persona")
local Rng = require(GetScriptDirectory().."/FunLib/behavior/rng")
local ____desire_tiers = require(GetScriptDirectory().."/FunLib/behavior/desire_tiers")
local DesireTier = ____desire_tiers.DesireTier
local ____flags = require(GetScriptDirectory().."/FunLib/behavior/flags")
local IsOn = ____flags.IsOn
function Short(u)
    return __TS__StringReplace(
        u:GetUnitName(),
        "npc_dota_hero_",
        ""
    )
end
function Bots()
    return __TS__ArrayFilter(
        GetUnitList(UnitType.AlliedHeroes),
        function(____, h) return h ~= nil and not h:IsNull() and h:IsAlive() and h:IsBot() and not h:IsIllusion() and not jmz.IsMeepoClone(h) end
    )
end
function ById(id)
    for ____, a in ipairs(Bots()) do
        if a:GetPlayerID() == id then
            return a
        end
    end
    return nil
end
function Members(p)
    local out = {}
    for ____, id in ipairs(p.squad) do
        local u = ById(id)
        if u ~= nil then
            out[#out + 1] = u
        end
    end
    return out
end
local WINDOW_START = 10 * 60
local WINDOW_END = 35 * 60
local COOLDOWN_MIN = 90
local COOLDOWN_MAX = 150
local ROLL_GAP = 30
local ROLL_P = 0.45
local ROLL_P_AGGRESSIVE = 0.65
local SCAN_GAP = 2
local DEFEND_DESIRE = 0.85
local BASE_HIT_WINDOW = 3
local TARGET_SEEN = 10
local TARGET_ALONE = 1500
local TOWER_GAP_T1 = 1100
local TOWER_GAP_T2 = 1700
local ENEMY_BASE_GAP = 5000
local SQUAD_MIN = 3
local SQUAD_HP = 0.6
local SQUAD_REACH = 6000
local FOURTH_NEAR = 2000
local FIGHT_HIT = 4
local FIGHT_NEAR = 1500
local GATHER_BACKS = {2200, 2800, 3400, 4000}
local GATHER_CLEAR = 1600
local GATHER_ARRIVE = 600
local GATHER_WAIT = 20
local GATHER_MAX = 60
local GATHER_LOST = 30
local CAST_GROUP = 1200
local CAST_CLEAR = 1300
local CAST_CONFIRM = 6
local SMOKE_TIME = 35
local LOST_TIME = 12
local ENGAGE_RANGE = 900
local ENGAGE_TIME = 15
local ABORT_HP = 0.4
local OUTNUMBER = 2
local OUTNUMBER_RADIUS = 1600
local MAX_LIFE = 110
local UPDATE = 0.25
local MOVE_GAP = 0.3
local CAST_GAP = 0.5
--- Below FORCED (0.9): forced defence and survive retreats still win.
local PLAN_DESIRE = 0.82
local ENGAGE_DESIRE = DesireTier.HIGH
local SMOKE = "item_smoke_of_deceit"
local SMOKE_MODIFIER = "modifier_smoke_of_deceit"
local swapCallLogAt = {}
local function SwapCaller()
    local lines = __TS__StringSplit(
        debug.traceback(),
        "\n"
    )
    for ____, raw in ipairs(lines) do
        do
            local __continue3
            repeat
                local line = __TS__StringTrim(raw)
                if line == "" or __TS__StringStartsWith(line, "stack traceback") or __TS__StringIncludes(line, "[C]") then
                    __continue3 = true
                    break
                end
                if __TS__StringIncludes(line, "aba_global_overrides") or __TS__StringIncludes(line, "TraceSwap") or __TS__StringIncludes(line, "SwapCaller") then
                    __continue3 = true
                    break
                end
                local file, ln = string.match(line, "([%w_]+)%.lua:(%d+)")
                if file ~= nil then
                    return (file .. ":") .. ln
                end
                return __TS__StringSubstring(line, 0, 60)
            until true
            if not __continue3 then
                break
            end
        end
    end
    return "?"
end
local function InstallSwapTrace()
    if not Utils.DebugMode or CDOTA_Bot_Script == nil or CDOTA_Bot_Script.__smokeSwapTrace == true then
        return
    end
    CDOTA_Bot_Script.__smokeSwapTrace = true
    local inner = CDOTA_Bot_Script.ActionImmediate_SwapItems
    CDOTA_Bot_Script.ActionImmediate_SwapItems = function(self, a, b)
        local smoke = self:FindItemSlot(SMOKE)
        local touches = smoke >= 0 and (a == smoke or b == smoke)
        local before = ""
        if touches then
            local last = self.itemSwapTime
            local near = self:GetNearbyHeroes(1000, true, BotMode.None)
            before = (("gap=" .. tostring(last == nil and "nil" or math.floor(DotaTime() - last))) .. " enemies=") .. tostring((near == nil or near == nil) and "nil" or #near)
        end
        inner(self, a, b)
        if not touches then
            return
        end
        local src = SwapCaller()
        local key = (((((tostring(self:GetPlayerID()) .. ":") .. src) .. ":") .. tostring(a)) .. ":") .. tostring(b)
        local now = DotaTime()
        if swapCallLogAt[key] ~= nil and now - swapCallLogAt[key] < 3 then
            return
        end
        swapCallLogAt[key] = now
        print((((((((((((((((("SMOKESWAPCALL team=" .. tostring(GetTeam())) .. " t=") .. tostring(math.floor(now))) .. " hero=") .. Short(self)) .. " a=") .. tostring(a)) .. " b=") .. tostring(b)) .. " smoke=") .. tostring(smoke)) .. " after=") .. tostring(self:FindItemSlot(SMOKE))) .. " ") .. before) .. " src=") .. src)
    end
end
local TOWER_TIERS = {
    {Tower.Top1, 1},
    {Tower.Mid1, 1},
    {Tower.Bot1, 1},
    {Tower.Top2, 2},
    {Tower.Mid2, 2},
    {Tower.Bot2, 2},
    {Tower.Top3, 3},
    {Tower.Mid3, 3},
    {Tower.Bot3, 3},
    {Tower.Base1, 4},
    {Tower.Base2, 4}
}
local LANES = {Lane.Top, Lane.Mid, Lane.Bot}
local plan = nil
local updatedAt = -999
local endedAt = -999
local cooldown = 0
local nextRoll = -999
local nextScan = -999
local lastMove = {}
local function NewSwap()
    return {
        pending = nil,
        tries = 0,
        skip = {},
        inMain = false,
        logged = false,
        failLogged = false,
        backLogged = false
    }
end
local swap = NewSwap()
local SWAP_CHECK = 0.6
--- Items that cannot go to the backpack (or should not).
local NO_BACKPACK = {item_aegis = true, item_rapier = true, item_gem = true}
--- Items another module pulls back from the backpack into the main inventory.
local PULLED_BACK = {
    item_clarity = true,
    item_flask = true,
    item_cheese = true,
    item_moon_shard = true,
    item_refresher_shard = true,
    item_ward_observer = true,
    item_ward_sentry = true,
    item_ward_dispenser = true,
    item_infused_raindrop = true
}
local lastGatherLog = -999
local GATHER_LOG_GAP = 5
local lastCast = -999
local function Dist(a, b)
    local dx = a.x - b.x
    local dy = a.y - b.y
    return math.sqrt(dx * dx + dy * dy)
end
local function Toward(from, to, distance)
    local d = Dist(from, to)
    if d < 1 then
        return from
    end
    return Vector(from.x + (to.x - from.x) / d * distance, from.y + (to.y - from.y) / d * distance, from.z)
end
local function Names(ids)
    return table.concat(
        __TS__ArrayMap(
            ids,
            function(____, id)
                local u = ById(id)
                return u ~= nil and Short(u) or "#" .. tostring(id)
            end
        ),
        ","
    )
end
local function Log(event, p, why)
    if not Utils.DebugMode then
        return
    end
    print((((((((((("SMOKE team=" .. tostring(GetTeam())) .. " t=") .. tostring(math.floor(DotaTime()))) .. " event=") .. event) .. " target=") .. p.targetName) .. " squad=") .. Names(p.squad)) .. " why=") .. why)
end
local function EnemyInfoOf(id)
    for ____, e in ipairs(Brain.Get().enemies) do
        if e.id == id then
            return e
        end
    end
    return nil
end
--- Visible enemy heroes (no illusions) within radius of loc.
local function EnemiesNear(loc, radius)
    local n = 0
    for ____, e in ipairs(Brain.Get().enemies) do
        if e.visible and e.alive and e.lastSeenLoc ~= nil and Dist(e.lastSeenLoc, loc) <= radius then
            n = n + 1
        end
    end
    return n
end
--- A live enemy tower of at least minTier within radius of loc.
local function EnemyTowerNear(loc, radius, minTier)
    local enemy = GetOpposingTeam()
    for ____, ____value in ipairs(TOWER_TIERS) do
        local id = ____value[1]
        local tier = ____value[2]
        do
            local __continue38
            repeat
                if tier < minTier then
                    __continue38 = true
                    break
                end
                local t = GetTower(enemy, id)
                if t ~= nil and t ~= nil and not t:IsNull() and t:IsAlive() and Dist(
                    t:GetLocation(),
                    loc
                ) <= radius then
                    return true
                end
                __continue38 = true
            until true
            if not __continue38 then
                break
            end
        end
    end
    return false
end
--- Slot (0-8) of a smoke with charges in inventory or backpack, else -1.
local function SmokeSlot(bot)
    local slot = bot:FindItemSlot(SMOKE)
    if slot < 0 or slot > 8 then
        return -1
    end
    local item = bot:GetItemInSlot(slot)
    if item == nil or item == nil or item:GetCurrentCharges() <= 0 then
        return -1
    end
    return slot
end
--- Smoke charges the bot carries in slots 0-8 (0 when none).
local function SmokeCharges(bot)
    local slot = SmokeSlot(bot)
    if slot < 0 then
        return 0
    end
    local item = bot:GetItemInSlot(slot)
    return (item == nil or item == nil) and 0 or item:GetCurrentCharges()
end
local function SmokeItem(bot)
    local slot = SmokeSlot(bot)
    if slot < 0 or slot > 5 then
        return nil
    end
    return bot:GetItemInSlot(slot)
end
local function Free(h, minHp)
    local mode = h:GetActiveMode()
    return jmz.GetHP(h) >= minHp and mode ~= BotMode.Retreat and mode ~= BotMode.EvasiveManeuvers and mode ~= BotMode.Roshan and not h:IsChanneling() and not jmz.CanNotUseAction(h)
end
--- Flag `group`: the bot is assigned to a team defence (gathering or defending). With forcedOnly, only a
-- tier-3 / every-bot defence counts: a running plan outbids a tier-1/2 defence (smoke game 12021154: a mid
-- tier-1 defence for 2 enemies started 3 s after a plan and aborted it).
local function InGroupDefence(bot, forcedOnly)
    if not IsOn("group") then
        return false
    end
    for ____, lane in ipairs(LANES) do
        local role = Group.DefendRoleOf(bot, lane)
        if role == "defend_forced" then
            return true
        end
        if not forcedOnly and (role == "gather" or role == "defend") then
            return true
        end
    end
    return false
end
--- In a fight now: hit by a hero in the last few seconds or a visible enemy hero close.
local function Fighting(b)
    return b:WasRecentlyDamagedByAnyHero(FIGHT_HIT) or EnemiesNear(
        b:GetLocation(),
        FIGHT_NEAR
    ) > 0
end
--- Our base or a lane is under a real threat, or someone is at Roshan: no smoke now.
local function BlockedWhy()
    local team = GetTeam()
    for ____, ____value in ipairs(TOWER_TIERS) do
        local id = ____value[1]
        local tier = ____value[2]
        do
            local __continue58
            repeat
                if tier < 2 then
                    __continue58 = true
                    break
                end
                local t = GetTower(team, id)
                if t ~= nil and t ~= nil and not t:IsNull() and t:IsAlive() and t:WasRecentlyDamagedByAnyHero(BASE_HIT_WINDOW) then
                    return "defend"
                end
                __continue58 = true
            until true
            if not __continue58 then
                break
            end
        end
    end
    local ancient = GetAncient(team)
    if ancient ~= nil and ancient ~= nil and ancient:WasRecentlyDamagedByAnyHero(BASE_HIT_WINDOW) then
        return "defend"
    end
    for ____, lane in ipairs(LANES) do
        if GetDefendLaneDesire(lane) >= DEFEND_DESIRE then
            return "defend"
        end
    end
    for ____, b in ipairs(Bots()) do
        if b:GetActiveMode() == BotMode.Roshan then
            return "roshan"
        end
    end
    return nil
end
--- The holder: a support with a smoke, one whose smoke is already in the main inventory first, then pos 5.
local function Holder()
    local best = nil
    local bestKey = -1
    for ____, b in ipairs(Bots()) do
        do
            local __continue70
            repeat
                local pos = jmz.GetPosition(b)
                local slot = SmokeSlot(b)
                if pos < 4 or slot < 0 or not Free(b, SQUAD_HP) then
                    __continue70 = true
                    break
                end
                local key = (slot <= 5 and 10 or 0) + pos
                if key > bestKey then
                    best = b
                    bestKey = key
                end
                __continue70 = true
            until true
            if not __continue70 then
                break
            end
        end
    end
    return best
end
local function GatherPoint(target)
    local home = GetAncient(GetTeam()):GetLocation()
    for ____, back in ipairs(GATHER_BACKS) do
        do
            local __continue75
            repeat
                local p = Toward(target, home, back)
                if EnemyTowerNear(p, GATHER_CLEAR, 1) then
                    __continue75 = true
                    break
                end
                if EnemiesNear(p, GATHER_CLEAR) > 0 then
                    __continue75 = true
                    break
                end
                if not IsLocationPassable(p) then
                    __continue75 = true
                    break
                end
                return p
            until true
            if not __continue75 then
                break
            end
        end
    end
    return nil
end
local function PickSquad(holder, gather)
    local function ok(b)
        return Free(b, SQUAD_HP) and not Fighting(b) and not InGroupDefence(b, false) and Dist(
            b:GetLocation(),
            gather
        ) <= SQUAD_REACH
    end
    if not ok(holder) then
        return nil
    end
    local squad = {holder:GetPlayerID()}
    local bots = Bots()
    for ____, b in ipairs(bots) do
        local pos = jmz.GetPosition(b)
        if b:GetPlayerID() ~= holder:GetPlayerID() and pos >= 4 and ok(b) then
            squad[#squad + 1] = b:GetPlayerID()
        end
    end
    local cores = __TS__ArrayFilter(
        bots,
        function(____, b)
            local pos = jmz.GetPosition(b)
            return (pos == 2 or pos == 3) and ok(b)
        end
    )
    __TS__ArraySort(
        cores,
        function(____, a, b) return Dist(
            a:GetLocation(),
            gather
        ) - Dist(
            b:GetLocation(),
            gather
        ) end
    )
    do
        local i = 0
        while i < #cores do
            if #squad >= 4 then
                break
            end
            if i == 0 or #squad < SQUAD_MIN or Dist(
                cores[i + 1]:GetLocation(),
                gather
            ) <= FOURTH_NEAR then
                squad[#squad + 1] = cores[i + 1]:GetPlayerID()
            end
            i = i + 1
        end
    end
    return #squad >= SQUAD_MIN and squad or nil
end
local function Score(info, loc, others, squadLevel)
    local nearest = 99999
    for ____, o in ipairs(others) do
        nearest = math.min(
            nearest,
            Dist(o, loc)
        )
    end
    local score = 1
    score = score + math.min(
        math.max((nearest - TARGET_ALONE) / 1500, 0),
        2
    )
    local dOurs = Dist(
        loc,
        GetAncient(GetTeam()):GetLocation()
    )
    local dTheirs = Dist(
        loc,
        GetAncient(GetOpposingTeam()):GetLocation()
    )
    if dOurs < dTheirs then
        score = score + 1
    elseif dOurs < dTheirs * 1.3 then
        score = score + 0.5
    end
    score = score + (1 - math.min(
        math.max(info.hpFrac, 0),
        1
    ))
    score = score + math.min(
        math.max(
            (squadLevel - GetHeroLevel(info.id)) / 4,
            0
        ),
        1
    )
    return score * (1 - math.min(info.lastSeenAge, TARGET_SEEN) / (TARGET_SEEN * 2))
end
local function Candidates(holder)
    local enemies = Brain.Get().enemies
    local theirAncient = GetAncient(GetOpposingTeam()):GetLocation()
    local out = {}
    for ____, e in ipairs(enemies) do
        do
            local __continue97
            repeat
                if not e.alive or e.lastSeenLoc == nil or e.lastSeenAge > TARGET_SEEN then
                    __continue97 = true
                    break
                end
                local loc = e.lastSeenLoc
                local others = {}
                local alone = true
                for ____, o in ipairs(enemies) do
                    do
                        local __continue99
                        repeat
                            if o.id == e.id or not o.alive or o.lastSeenLoc == nil or o.lastSeenAge > TARGET_SEEN then
                                __continue99 = true
                                break
                            end
                            others[#others + 1] = o.lastSeenLoc
                            if Dist(o.lastSeenLoc, loc) <= TARGET_ALONE then
                                alone = false
                            end
                            __continue99 = true
                        until true
                        if not __continue99 then
                            break
                        end
                    end
                end
                if not alone then
                    __continue97 = true
                    break
                end
                if EnemyTowerNear(loc, TOWER_GAP_T1, 1) or EnemyTowerNear(loc, TOWER_GAP_T2, 2) then
                    __continue97 = true
                    break
                end
                if Dist(loc, theirAncient) <= ENEMY_BASE_GAP then
                    __continue97 = true
                    break
                end
                local gather = GatherPoint(loc)
                if gather == nil then
                    __continue97 = true
                    break
                end
                local squad = PickSquad(holder, gather)
                if squad == nil then
                    __continue97 = true
                    break
                end
                local level = 0
                for ____, id in ipairs(squad) do
                    local u = ById(id)
                    if u ~= nil then
                        level = level + u:GetLevel()
                    end
                end
                local score = Score(e, loc, others, level / #squad)
                out[#out + 1] = {
                    info = e,
                    loc = loc,
                    gather = gather,
                    squad = squad,
                    holderId = holder:GetPlayerID(),
                    score = score
                }
                __continue97 = true
            until true
            if not __continue97 then
                break
            end
        end
    end
    return out
end
local function WeightedPick(list)
    local total = 0
    for ____, c in ipairs(list) do
        total = total + math.max(c.score, 0.01)
    end
    if total <= 0 then
        return nil
    end
    local roll = Rng.Float(0, total)
    for ____, c in ipairs(list) do
        local w = math.max(c.score, 0.01)
        if roll < w then
            return c
        end
        roll = roll - w
    end
    return list[#list]
end
--- Flag `persona`: a playmaker or hothead on the team makes smoke plans likelier.
local function RollChance()
    if not IsOn("persona") then
        return ROLL_P
    end
    for ____, b in ipairs(Bots()) do
        local p = Persona.Get(b)
        if p == "playmaker" or p == "hothead" then
            return ROLL_P_AGGRESSIVE
        end
    end
    return ROLL_P
end
local function TryStart(now)
    if now < WINDOW_START or now > WINDOW_END or now - endedAt < cooldown then
        return
    end
    if now < nextScan then
        return
    end
    nextScan = now + SCAN_GAP
    if now < nextRoll then
        return
    end
    if BlockedWhy() ~= nil then
        return
    end
    local holder = Holder()
    if holder == nil then
        return
    end
    local list = Candidates(holder)
    if #list == 0 then
        return
    end
    nextRoll = now + ROLL_GAP * Rng.Float(0.7, 1.3)
    local p = RollChance()
    if Rng.Float(0, 1) >= p then
        return
    end
    local c = WeightedPick(list)
    if c == nil then
        return
    end
    local targetName = __TS__StringReplace(
        GetSelectedHeroName(c.info.id),
        "npc_dota_hero_",
        ""
    )
    plan = {
        targetId = c.info.id,
        targetName = targetName,
        squad = c.squad,
        holderId = c.holderId,
        gather = c.gather,
        targetLoc = c.loc,
        phase = "gather",
        since = now,
        waitFrom = -1,
        castOrderAt = -1,
        chargesAtOrder = 0,
        castAt = -1,
        engageAt = -1
    }
    swap = NewSwap()
    Log(
        "plan",
        plan,
        (((("score" .. __TS__NumberToFixed(c.score, 1)) .. ",p") .. __TS__NumberToFixed(p, 2)) .. ",n") .. tostring(#list)
    )
end
local function Finish(event, why)
    if plan == nil then
        return
    end
    local p = plan
    plan = nil
    endedAt = DotaTime()
    cooldown = Rng.Float(COOLDOWN_MIN, COOLDOWN_MAX)
    Log(event, p, why)
end
local function Centroid(units)
    if #units == 0 then
        return nil
    end
    local x = 0
    local y = 0
    for ____, u in ipairs(units) do
        x = x + u:GetLocation().x
        y = y + u:GetLocation().y
    end
    return Vector(x / #units, y / #units, 0)
end
--- Gather status, every GATHER_LOG_GAP s while gathering (diagnosis of plans that never cast):
--   SMOKEGATHER team=2 t=1440 target=centaur holder=crystal_maiden slot=7 castable=0 here=2/3 clear=1
--     members=crystal_maiden:m16:smoke:d850,earthshaker:m10:other:d2400,...    (mode, roamSub, distance to the gather point)
local function GatherLog(p, h, here, present, clear, castable)
    if not Utils.DebugMode then
        return
    end
    local parts = __TS__ArrayMap(
        Members(p),
        function(____, m)
            local sub = m.roamSub or "-"
            return (((((Short(m) .. ":m") .. tostring(m:GetActiveMode())) .. ":") .. sub) .. ":d") .. tostring(math.floor(Dist(
                m:GetLocation(),
                p.gather
            )))
        end
    )
    print((((((((((((((((((((("SMOKEGATHER team=" .. tostring(GetTeam())) .. " t=") .. tostring(math.floor(DotaTime()))) .. " target=") .. p.targetName) .. " holder=") .. Short(h)) .. " slot=") .. tostring(SmokeSlot(h))) .. " castable=") .. tostring(castable and 1 or 0)) .. " here=") .. tostring(here)) .. "/") .. tostring(present)) .. "/") .. tostring(#p.squad)) .. " clear=") .. tostring(clear and 1 or 0)) .. " members=") .. table.concat(parts, ","))
end
local function Step(now)
    local p = plan
    if now - p.since > MAX_LIFE then
        return Finish("abort", "max_life")
    end
    local info = EnemyInfoOf(p.targetId)
    if not IsHeroAlive(p.targetId) then
        if p.phase == "move" or p.phase == "engage" then
            Log(
                "kill",
                p,
                p.engageAt >= 0 and "engage" .. tostring(math.floor(now - p.engageAt)) or "nocontact"
            )
            return Finish("end", "kill")
        end
        return Finish("abort", "target_dead")
    end
    if info ~= nil and info.visible and info.lastSeenLoc ~= nil then
        p.targetLoc = info.lastSeenLoc
    end
    local seenAge = info ~= nil and info.lastSeenAge or 9999
    p.squad = __TS__ArrayFilter(
        p.squad,
        function(____, id) return IsHeroAlive(id) end
    )
    local members = Members(p)
    local cast = p.castAt >= 0
    if #p.squad < (cast and 2 or SQUAD_MIN) or #members == 0 then
        return Finish("abort", "squad")
    end
    for ____, m in ipairs(members) do
        if jmz.GetHP(m) < ABORT_HP then
            return Finish("abort", "low_hp")
        end
        if m:GetActiveMode() == BotMode.Roshan then
            return Finish("abort", "roshan")
        end
        if InGroupDefence(m, true) then
            return Finish("abort", "defend")
        end
    end
    local blocked = BlockedWhy()
    if blocked ~= nil then
        return Finish("abort", blocked)
    end
    local centre = Centroid(members)
    local near = 0
    for ____, m in ipairs(members) do
        if Dist(
            m:GetLocation(),
            centre
        ) <= OUTNUMBER_RADIUS then
            near = near + 1
        end
    end
    if EnemiesNear(centre, OUTNUMBER_RADIUS) - near >= OUTNUMBER then
        return Finish("abort", "outnumbered")
    end
    local holder = ById(p.holderId)
    if p.phase == "cast" then
        if holder == nil then
            return Finish("abort", "holder")
        end
        local h = holder
        local charges = SmokeCharges(h)
        if h:HasModifier(SMOKE_MODIFIER) or charges < p.chargesAtOrder then
            p.castAt = now
            p.phase = "move"
            Log(
                "cast",
                p,
                (("by" .. Short(h)) .. ",") .. (h:HasModifier(SMOKE_MODIFIER) and "modifier" or "charge")
            )
            Log(
                "move",
                p,
                "dist" .. tostring(math.floor(Dist(centre, p.targetLoc)))
            )
            return
        end
        if now - p.castOrderAt > CAST_CONFIRM then
            return Finish("abort", "cast_failed")
        end
        return
    end
    if p.phase == "gather" then
        if holder == nil then
            return Finish("abort", "holder")
        end
        if SmokeSlot(holder) < 0 then
            return Finish(
                "abort",
                "no_smoke,slot" .. tostring(holder:FindItemSlot(SMOKE))
            )
        end
        if seenAge > GATHER_LOST then
            return Finish("abort", "lost")
        end
    end
    if p.phase == "gather" then
        local h = holder
        if p.waitFrom < 0 and Dist(
            h:GetLocation(),
            p.gather
        ) <= GATHER_ARRIVE then
            p.waitFrom = now
        end
        if p.waitFrom >= 0 and now - p.waitFrom > GATHER_WAIT then
            return Finish("abort", "no_gather")
        end
        if now - p.since > GATHER_MAX then
            return Finish("abort", "no_gather")
        end
        local here = 0
        for ____, m in ipairs(members) do
            if Dist(
                m:GetLocation(),
                h:GetLocation()
            ) <= CAST_GROUP then
                here = here + 1
            end
        end
        local atPoint = Dist(
            h:GetLocation(),
            p.gather
        ) <= GATHER_ARRIVE * 1.5
        local clear = EnemiesNear(
            h:GetLocation(),
            CAST_CLEAR
        ) == 0 and not EnemyTowerNear(
            h:GetLocation(),
            CAST_CLEAR,
            1
        )
        local item = SmokeItem(h)
        local castable = item ~= nil and jmz.CanCastAbility(item)
        if now - lastGatherLog >= GATHER_LOG_GAP then
            lastGatherLog = now
            GatherLog(
                p,
                h,
                here,
                #members,
                clear,
                castable
            )
        end
        if here >= SQUAD_MIN and (atPoint or here == #p.squad) and clear and castable then
            p.phase = "cast"
            p.castOrderAt = now
            p.chargesAtOrder = SmokeCharges(h)
            Log(
                "gather",
                p,
                (((("here" .. tostring(here)) .. "/") .. tostring(#members)) .. ",wait") .. tostring(math.floor(now - p.since))
            )
        end
        return
    end
    if p.phase == "move" then
        if info ~= nil and info.visible and info.lastSeenLoc ~= nil then
            for ____, m in ipairs(members) do
                if Dist(
                    m:GetLocation(),
                    info.lastSeenLoc
                ) <= ENGAGE_RANGE then
                    p.phase = "engage"
                    p.engageAt = now
                    Log(
                        "engage",
                        p,
                        "after" .. tostring(math.floor(now - p.castAt))
                    )
                    return
                end
            end
        end
        if now - p.castAt > SMOKE_TIME then
            return Finish("abort", "smoke_expired")
        end
        if seenAge > LOST_TIME and now - p.castAt > LOST_TIME then
            return Finish("abort", "lost")
        end
        return
    end
    if now - p.engageAt > ENGAGE_TIME then
        return Finish("end", "engage_done")
    end
end
local function Update()
    local now = DotaTime()
    if now - updatedAt < UPDATE then
        return
    end
    updatedAt = now
    if plan == nil then
        TryStart(now)
    else
        Step(now)
    end
end
local function InPlan(bot)
    return plan ~= nil and __TS__ArrayIncludes(
        plan.squad,
        bot:GetPlayerID()
    )
end
--- The main-inventory slot the smoke goes to: an empty one, else the cheapest item that no other module swaps
-- back in (team roam pulls clarity, flask, cheese, moon shard and refresher shard back from the backpack,
-- item_purchase moves wards and raindrops), else the cheapest movable item. Slots in `skip` (tried and
-- failed this plan) come last.
local function SwapTarget(bot, skip)
    local best = -1
    local bestName = ""
    local bestKey = 1000000000000
    do
        local i = 0
        while i <= 5 do
            do
                local __continue194
                repeat
                    local it = bot:GetItemInSlot(i)
                    if it == nil or it == nil then
                        if not __TS__ArrayIncludes(skip, i) then
                            return {i, "empty"}
                        end
                        __continue194 = true
                        break
                    end
                    local name = it:GetName()
                    if NO_BACKPACK[name] == true or name == SMOKE then
                        __continue194 = true
                        break
                    end
                    local key = GetItemCost(name)
                    if PULLED_BACK[name] == true then
                        key = key + 1000000
                    end
                    if __TS__ArrayIncludes(skip, i) then
                        key = key + 1000000000
                    end
                    if key < bestKey then
                        bestKey = key
                        best = i
                        bestName = name
                    end
                    __continue194 = true
                until true
                if not __continue194 then
                    break
                end
            end
            i = i + 1
        end
    end
    return {best, bestName}
end
local function SwapLog(bot, result, detail)
    if not Utils.DebugMode or plan == nil then
        return
    end
    print((((((((((("SMOKESWAP team=" .. tostring(GetTeam())) .. " t=") .. tostring(math.floor(DotaTime()))) .. " hero=") .. Short(bot)) .. " target=") .. plan.targetName) .. " result=") .. result) .. " ") .. detail)
end
--- The holder moves the smoke from the backpack into the main inventory as soon as the plan starts, retrying
-- (another target slot after a failure) until it is there. Logs the first result once per plan, and once if
-- the smoke later goes back to the backpack before the cast.
local function SwapIn(bot)
    local now = DotaTime()
    local slot = SmokeSlot(bot)
    if slot < 0 then
        return
    end
    if slot <= 5 then
        if swap.pending ~= nil then
            if not swap.logged then
                SwapLog(
                    bot,
                    "ok",
                    (((((("from=" .. tostring(swap.pending.from)) .. " to=") .. tostring(swap.pending.to)) .. " out=") .. swap.pending.out) .. " tries=") .. tostring(swap.tries)
                )
            end
            swap.logged = true
            swap.pending = nil
        end
        swap.inMain = true
        return
    end
    if swap.inMain and not swap.backLogged then
        swap.backLogged = true
        SwapLog(
            bot,
            "moved_back",
            "slot=" .. tostring(slot)
        )
    end
    swap.inMain = false
    if swap.pending ~= nil then
        if now - swap.pending.at < SWAP_CHECK then
            return
        end
        if not swap.failLogged then
            swap.failLogged = true
            SwapLog(
                bot,
                "fail",
                (((((((((("from=" .. tostring(swap.pending.from)) .. " to=") .. tostring(swap.pending.to)) .. " out=") .. swap.pending.out) .. " now=") .. tostring(slot)) .. " enemies1000=") .. tostring(EnemiesNear(
                    bot:GetLocation(),
                    1000
                ))) .. " tries=") .. tostring(swap.tries)
            )
        end
        local ____swap_skip_0 = swap.skip
        ____swap_skip_0[#____swap_skip_0 + 1] = swap.pending.to
        if #swap.skip >= 6 then
            swap.skip = {}
        end
        swap.pending = nil
    end
    local to, out = unpack(SwapTarget(bot, swap.skip))
    if to < 0 then
        return
    end
    bot.itemSwapTime = -999
    swap.tries = swap.tries + 1
    swap.pending = {from = slot, to = to, out = out, at = now}
    bot:ActionImmediate_SwapItems(slot, to)
end
--- Ability item usage (TP scroll): the bot is in a running smoke plan's squad.
function ____exports.InSquad(bot)
    return InPlan(bot)
end
--- Team roam's backpack swaps (clarity, flask, cheese, ...): skip them for the holder while the plan gathers
-- or casts, since they put the cheapest main item, the smoke, back into the backpack.
function ____exports.KeepSmoke(bot)
    return plan ~= nil and (plan.phase == "gather" or plan.phase == "cast") and bot:GetPlayerID() == plan.holderId
end
--- Team roam bid: PLAN_DESIRE while gathering, casting or walking; HIGH while engaging; else 0.
function ____exports.Desire(bot)
    Update()
    if not InPlan(bot) or not bot:IsAlive() then
        return 0
    end
    local p = plan
    return p.phase == "engage" and ENGAGE_DESIRE or PLAN_DESIRE
end
--- Every team roam GetDesire, before any early return (help-core, help-ally): the holder of a gathering or
-- casting plan moves its smoke into the main inventory.
function ____exports.ItemTick(bot)
    Update()
    if plan == nil or not bot:IsAlive() or bot:GetPlayerID() ~= plan.holderId then
        return
    end
    if plan.phase == "gather" or plan.phase == "cast" then
        SwapIn(bot)
    end
end
--- Ability item usage: the holder should use its smoke now.
function ____exports.WantCast(bot)
    return plan ~= nil and plan.phase == "cast" and bot:GetPlayerID() == plan.holderId and not bot:HasModifier(SMOKE_MODIFIER)
end
local function MoveTo(bot, loc)
    local id = bot:GetPlayerID()
    local now = DotaTime()
    if lastMove[id] ~= nil and now - lastMove[id] < MOVE_GAP then
        return
    end
    lastMove[id] = now
    bot:Action_MoveToLocation(loc)
end
function ____exports.Think(bot)
    if plan == nil or not InPlan(bot) or jmz.CanNotUseAction(bot) then
        return
    end
    local p = plan
    local id = bot:GetPlayerID()
    local now = DotaTime()
    if p.phase == "gather" then
        local a = id % 5 * 1.2566
        local spot = Vector(
            p.gather.x + math.cos(a) * 120,
            p.gather.y + math.sin(a) * 120,
            p.gather.z
        )
        if Dist(
            bot:GetLocation(),
            spot
        ) > 150 then
            MoveTo(bot, spot)
        end
        return
    end
    if p.phase == "cast" then
        if id == p.holderId then
            local item = SmokeItem(bot)
            if item ~= nil and jmz.CanCastAbility(item) and not bot:HasModifier(SMOKE_MODIFIER) and now - lastCast >= CAST_GAP then
                lastCast = now
                bot:Action_UseAbility(item)
            end
            return
        end
        local holder = ById(p.holderId)
        if holder ~= nil and Dist(
            bot:GetLocation(),
            holder:GetLocation()
        ) > 400 then
            MoveTo(
                bot,
                holder:GetLocation()
            )
        end
        return
    end
    local info = EnemyInfoOf(p.targetId)
    local ____temp_1
    if info ~= nil and info.visible then
        ____temp_1 = info.unit
    else
        ____temp_1 = nil
    end
    local unit = ____temp_1
    if p.phase == "engage" and unit ~= nil and not unit:IsNull() and unit:IsAlive() then
        bot:SetTarget(unit)
        bot:Action_AttackUnit(unit, false)
        return
    end
    local centre = Centroid(Members(p))
    if centre == nil or Dist(centre, p.targetLoc) < ENGAGE_RANGE then
        MoveTo(bot, p.targetLoc)
        return
    end
    local lead = Toward(centre, p.targetLoc, 600)
    if Dist(
        bot:GetLocation(),
        p.targetLoc
    ) > Dist(lead, p.targetLoc) then
        MoveTo(bot, p.targetLoc)
    else
        MoveTo(bot, lead)
    end
end
InstallSwapTrace()
return ____exports
