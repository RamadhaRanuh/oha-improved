--[[ Generated with https://github.com/TypeScriptToLua/TypeScriptToLua ]]
-- Lua Library inline imports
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

local function __TS__StringStartsWith(self, searchString, position)
    if position == nil or position < 0 then
        position = 0
    end
    return string.sub(self, position + 1, #searchString + position) == searchString
end

local function __TS__ArraySlice(self, first, last)
    local len = #self
    first = first or 0
    if first < 0 then
        first = len + first
        if first < 0 then
            first = 0
        end
    else
        if first > len then
            first = len
        end
    end
    last = last or len
    if last < 0 then
        last = len + last
        if last < 0 then
            last = 0
        end
    else
        if last > len then
            last = len
        end
    end
    local out = {}
    first = first + 1
    last = last + 1
    local n = 1
    while first < last do
        out[n] = self[first]
        first = first + 1
        n = n + 1
    end
    return out
end

local function __TS__ArrayMap(self, callbackfn, thisArg)
    local result = {}
    for i = 1, #self do
        result[i] = callbackfn(thisArg, self[i], i - 1, self)
    end
    return result
end
-- End of Lua Library inline imports
local ____exports = {}
local Short, Log, KindOf, Wards, RevealedNear, CheckKill, OBS, SEN, KILL_REVEAL, kills
local ____dota = require(GetScriptDirectory().."/ts_libs/dota/index")
local BotMode = ____dota.BotMode
local Lane = ____dota.Lane
local Team = ____dota.Team
local Tower = ____dota.Tower
local UnitType = ____dota.UnitType
local jmz = require(GetScriptDirectory().."/FunLib/jmz_func")
local Utils = require(GetScriptDirectory().."/FunLib/utils")
local Rng = require(GetScriptDirectory().."/FunLib/behavior/rng")
local Rules = require(GetScriptDirectory().."/FunLib/behavior/wards_rules")
local WardTrace = require(GetScriptDirectory().."/FunLib/behavior/ward_trace")
local Group = require(GetScriptDirectory().."/FunLib/behavior/group")
local ____flags = require(GetScriptDirectory().."/FunLib/behavior/flags")
local IsOn = ____flags.IsOn
function Short(u)
    return __TS__StringReplace(
        u:GetUnitName(),
        "npc_dota_hero_",
        ""
    )
end
function Log(text)
    if Utils.DebugMode then
        print(text)
    end
end
function KindOf(u)
    local n = u:GetUnitName()
    if n == OBS then
        return "obs"
    end
    if n == SEN then
        return "sen"
    end
    return ""
end
function Wards(____type, kind)
    local out = {}
    for ____, w in ipairs(GetUnitList(____type)) do
        local ____temp_2 = w ~= nil and w ~= nil and not w:IsNull()
        if ____temp_2 then
            local ____temp_1
            if kind == "" then
                ____temp_1 = KindOf(w) ~= ""
            else
                ____temp_1 = KindOf(w) == kind
            end
            ____temp_2 = ____temp_1
        end
        if ____temp_2 then
            out[#out + 1] = w
        end
    end
    return out
end
function RevealedNear(loc)
    local best = nil
    local bestD = KILL_REVEAL
    for ____, w in ipairs(Wards(UnitType.EnemyWards, "")) do
        do
            local __continue221
            repeat
                if not jmz.CanBeAttacked(w) then
                    __continue221 = true
                    break
                end
                local d = GetUnitToLocationDistance(w, loc)
                if d <= bestD then
                    bestD = d
                    best = w
                end
                __continue221 = true
            until true
            if not __continue221 then
                break
            end
        end
    end
    return best
end
function CheckKill(bot)
    local id = bot:GetPlayerID()
    local k = kills[id]
    if k == nil then
        return
    end
    local ok, alive = pcall(function() return not k.ward:IsNull() and k.ward:IsAlive() end)
    if ok and alive == true then
        if DotaTime() - k.at > 3 then
            kills[id] = nil
        end
        return
    end
    if DotaTime() - k.at <= 3 then
        Log((((((("WARDKILL team=" .. tostring(GetTeam())) .. " hero=") .. Short(bot)) .. " t=") .. tostring(math.floor(DotaTime()))) .. " target=") .. k.kind)
    end
    kills[id] = nil
end
local Customize = require(GetScriptDirectory().."/Customize/general")
OBS = "npc_dota_observer_wards"
SEN = "npc_dota_sentry_wards"
local PLAN_DESIRE = 0.8
local KILL_DESIRE = 0.65
local PLAN_MAX = 35
local PLAN_REACH = 3000
local PATH_NEAR = 1000
local FIGHT_RADIUS = 2000
local FIGHT_ENEMY = 2500
local FIGHT_SPOT = 1200
local OBS_GAP = 1600
local TOWER_FROM = 8 * 60
local TOWER_GAP_MIN = 120
local TOWER_GAP_MAX = 180
local TOWER_NEAR = 1600
local TOWER_REACH = 6000
local PRESSURE_NEAR = 3000
local PRESSURE_SEEN = 10
local SENTRY_GAP = 900
local CHECK_MEMORY = 180
local DANGER_NEAR = 1200
local DANGER_SEEN = 5
local TOWER_DANGER = 900
local KILL_PHASE = 8
local KILL_RANGE = 800
KILL_REVEAL = 1100
local SAFE_NEAR = 1200
local MIN_HP = 0.5
local KILL_MIN_HP = 0.4
local CAST_NEAR = 450
local SWAP_GAP = 3
local STOW_MIN_COST = 400
local STUCK_SELL = 20
local SELL_RANGE = 200
local REFILL_PAUSE = 60
local OBS_REACH = 3000
local OBS_SPREAD = 3200
local ENEMY_SENTRY_NEAR = 1100
local JITTER = 150
local STICK = 45
local USED_NEAR = 400
local ROSHAN_FROM = 15 * 60
local AHEAD_KILLS = 5
local plans = {}
kills = {}
local swapAt = {}
local refillAt = {}
local refillFails = {}
local slotsAt = {}
local stuckSince = {}
local sticky = {}
local used = {}
local checked = {}
local towerOwner = -1
local towerNextAt = -1
local cheatLogged = false
local pool = nil
local function Dist(a, b)
    return Rules.Dist(a, b)
end
function ____exports.CheatOn()
    local behavior = Customize.Behavior
    local on = true
    if behavior ~= nil then
        local ____temp_0
        if GetTeam() == Team.Radiant then
            ____temp_0 = behavior.Radiant
        else
            ____temp_0 = behavior.Dire
        end
        local teamFlags = ____temp_0
        if teamFlags ~= nil and type(teamFlags.WardCheat) == "boolean" then
            on = teamFlags.WardCheat
        elseif type(behavior.WardCheat) == "boolean" then
            on = behavior.WardCheat
        end
    end
    if not cheatLogged then
        cheatLogged = true
        Log((("WARDCHEAT team=" .. tostring(GetTeam())) .. " ") .. (on and "on" or "off"))
    end
    return on
end
local function NearAny(list, loc, radius)
    for ____, u in ipairs(list) do
        if GetUnitToLocationDistance(u, loc) <= radius then
            return true
        end
    end
    return false
end
--- Enemy heroes seen in the last `seen` s: their last known spots.
local function EnemySpots(seen)
    local out = {}
    for ____, id in ipairs(GetTeamPlayers(GetOpposingTeam())) do
        do
            local __continue23
            repeat
                if not IsHeroAlive(id) then
                    __continue23 = true
                    break
                end
                local info = GetHeroLastSeenInfo(id)
                local i = info ~= nil and info ~= nil and info[1] or nil
                if i ~= nil and i ~= nil and i.time_since_seen <= seen then
                    out[#out + 1] = i.location
                end
                __continue23 = true
            until true
            if not __continue23 then
                break
            end
        end
    end
    return out
end
local function Danger(loc)
    local n = 0
    for ____, e in ipairs(EnemySpots(DANGER_SEEN)) do
        if Dist(e, loc) <= DANGER_NEAR then
            n = n + 1
        end
    end
    if n >= 2 then
        return true
    end
    for ____, b in ipairs(GetUnitList(UnitType.EnemyBuildings)) do
        if b ~= nil and b ~= nil and b:IsTower() and b:IsAlive() and GetUnitToLocationDistance(b, loc) <= TOWER_DANGER then
            return true
        end
    end
    return false
end
local function VisibleEnemyNear(bot, radius)
    for ____, h in ipairs(bot:GetNearbyHeroes(radius, true, BotMode.None)) do
        if jmz.IsValidHero(h) and not jmz.IsSuspiciousIllusion(h) then
            return true
        end
    end
    return false
end
local function Safe(bot, minHp)
    if not bot:IsAlive() then
        return "dead"
    end
    if jmz.GetHP(bot) < minHp then
        return "hp"
    end
    if bot:GetActiveMode() == BotMode.Retreat or jmz.IsRetreating(bot) then
        return "retreat"
    end
    if VisibleEnemyNear(bot, SAFE_NEAR) then
        return "enemy"
    end
    if bot:WasRecentlyDamagedByAnyHero(3) then
        return "hit"
    end
    if jmz.IsInTeamFight(bot, 1500) then
        return "fight"
    end
    if bot:GetActiveMode() == BotMode.Attack then
        return "attack"
    end
    return ""
end
local function Pool()
    return pool ~= nil and pool or ({})
end
--- Every observer spot of aba_ward_utility's lists (both teams), deduplicated; built once from the first call.
local function BuildPool(spots)
    if pool ~= nil or spots == nil then
        return
    end
    local out = {}
    for ____, s in ipairs(spots) do
        do
            local __continue50
            repeat
                local l = s ~= nil and s ~= nil and s.location or nil
                if l == nil or l == nil or l.y == nil or l.y == 0 or l.x == 0 then
                    __continue50 = true
                    break
                end
                local dup = false
                for ____, o in ipairs(out) do
                    if Dist(o, l) < 150 then
                        dup = true
                        break
                    end
                end
                if not dup and IsLocationPassable(l) then
                    out[#out + 1] = l
                end
                __continue50 = true
            until true
            if not __continue50 then
                break
            end
        end
    end
    pool = out
end
local function LastUsed(loc)
    local last = nil
    for ____, u in ipairs(used) do
        if Rules.Dist(u, loc) <= USED_NEAR and (last == nil or u.t > last) then
            last = u.t
        end
    end
    return last
end
local function Checked(loc, now)
    for ____, c in ipairs(checked) do
        if now - c.t < CHECK_MEMORY and Rules.Dist(c, loc) <= 500 then
            return true
        end
    end
    return false
end
local function Ahead()
    return jmz.GetNumOfTeamTotalKills(false) - jmz.GetNumOfTeamTotalKills(true) >= AHEAD_KILLS
end
local function PlanTarget()
    if not IsOn("group") then
        return nil
    end
    return Group.PlanTarget()
end
local function FindWard(bot, kind)
    local name = kind == "obs" and "item_ward_observer" or "item_ward_sentry"
    do
        local i = 0
        while i <= 8 do
            do
                local __continue69
                repeat
                    local it = bot:GetItemInSlot(i)
                    if it == nil or it == nil then
                        __continue69 = true
                        break
                    end
                    local n = it:GetName()
                    if n == name then
                        return {item = it, slot = i, dispenser = false}
                    end
                    if n == "item_ward_dispenser" then
                        local ok, c = pcall(function() return kind == "obs" and it:GetCurrentCharges() or it:GetSecondaryCharges() end)
                        if not ok or c > 0 then
                            return {item = it, slot = i, dispenser = true}
                        end
                    end
                    __continue69 = true
                until true
                if not __continue69 then
                    break
                end
            end
            i = i + 1
        end
    end
    return nil
end
local function SentryCount(bot)
    local n = 0
    do
        local i = 0
        while i <= 16 do
            do
                local __continue76
                repeat
                    local it = bot:GetItemInSlot(i)
                    if it == nil or it == nil then
                        __continue76 = true
                        break
                    end
                    local name = it:GetName()
                    if name == "item_ward_sentry" then
                        n = n + it:GetCurrentCharges()
                    elseif name == "item_ward_dispenser" then
                        local ok, c = pcall(function() return it:GetSecondaryCharges() end)
                        if ok then
                            n = n + c
                        end
                    end
                    __continue76 = true
                until true
                if not __continue76 then
                    break
                end
            end
            i = i + 1
        end
    end
    return n
end
local function WardCharges(h, kind)
    local ok, c = pcall(function() return h.dispenser and kind == "sen" and h.item:GetSecondaryCharges() or h.item:GetCurrentCharges() end)
    return ok and c or 0
end
local NO_SWAP = {
    item_smoke_of_deceit = true,
    item_ward_observer = true,
    item_ward_sentry = true,
    item_ward_dispenser = true,
    item_gem = true,
    item_aegis = true,
    item_cheese = true,
    item_rapier = true,
    item_tpscroll = true
}
--- A ward in the backpack goes to the main inventory (an empty slot, else the cheapest swappable item).
local function SwapIn(bot, h)
    if h.slot <= 5 then
        return
    end
    local id = bot:GetPlayerID()
    local now = DotaTime()
    if swapAt[id] ~= nil and now - swapAt[id] < SWAP_GAP then
        return
    end
    local best = -1
    local bestCost = 1000000000
    do
        local i = 0
        while i <= 5 do
            do
                local __continue87
                repeat
                    local it = bot:GetItemInSlot(i)
                    if it == nil or it == nil then
                        best = i
                        break
                    end
                    local n = it:GetName()
                    if NO_SWAP[n] == true then
                        __continue87 = true
                        break
                    end
                    local c = GetItemCost(n)
                    if c < bestCost then
                        bestCost = c
                        best = i
                    end
                    __continue87 = true
                until true
                if not __continue87 then
                    break
                end
            end
            i = i + 1
        end
    end
    if best < 0 then
        return
    end
    swapAt[id] = now
    bot:ActionImmediate_SwapItems(h.slot, best)
end
local WARD_ITEM = {item_ward_observer = true, item_ward_sentry = true, item_ward_dispenser = true}
--- Items in slots 0-8 that are not wards: what needs a main slot of its own.
local function RealItems(bot)
    local n = 0
    do
        local i = 0
        while i <= 8 do
            local it = bot:GetItemInSlot(i)
            if it ~= nil and it ~= nil and WARD_ITEM[it:GetName()] ~= true then
                n = n + 1
            end
            i = i + 1
        end
    end
    return n
end
--- item_purchase_generic (pos 4/5, OHA's own sentry / observer buys): false while 6 items worth STOW_MIN_COST need a
-- main slot, since a new ward would push one into the backpack (the engine keeps wards in main slots). Without
-- this, OHA bought a sentry a minute after Refill sold one (smoke-wsell1, Earthshaker 26:43 -> 27:43).
function ____exports.RoomForWard(bot)
    local n = 0
    do
        local i = 0
        while i <= 8 do
            do
                local __continue96
                repeat
                    local it = bot:GetItemInSlot(i)
                    if it == nil or it == nil then
                        __continue96 = true
                        break
                    end
                    local name = it:GetName()
                    if WARD_ITEM[name] ~= true and not __TS__StringStartsWith(name, "item_recipe") and GetItemCost(name) >= STOW_MIN_COST then
                        n = n + 1
                    end
                    __continue96 = true
                until true
                if not __continue96 then
                    break
                end
            end
            i = i + 1
        end
    end
    return n < 6
end
--- item_purchase_generic (pos 4/5): an empty main slot takes the most valuable backpack item (not a ward, recipe or
-- smoke). Why: in the 2026-12-06 human lobbies 6 of 6 supports ended with a sentry in a main slot and 5 of 6 with
-- Glimmer Cape (also Force Staff, Urn, Halberd) in the backpack. The engine keeps a bot's wards in the main
-- inventory (a ward swapped to the backpack was back within 15 s, smoke-wardswap), so the sentry stock pushed
-- real items out; nothing brought them back once the stack was used up.
function ____exports.Refill(bot)
    local id = bot:GetPlayerID()
    local now = DotaTime()
    if Utils.DebugMode and (slotsAt[id] == nil or now - slotsAt[id] >= 60) then
        slotsAt[id] = now
        local names = {}
        do
            local i = 0
            while i <= 8 do
                local it = bot:GetItemInSlot(i)
                names[#names + 1] = (it == nil or it == nil) and "-" or __TS__StringReplace(
                    it:GetName(),
                    "item_",
                    ""
                )
                i = i + 1
            end
        end
        Log((((((((("WARDSLOTS team=" .. tostring(GetTeam())) .. " hero=") .. Short(bot)) .. " t=") .. tostring(math.floor(now))) .. " main=") .. table.concat(
            __TS__ArraySlice(names, 0, 6),
            ","
        )) .. " bp=") .. table.concat(
            __TS__ArraySlice(names, 6),
            ","
        ))
    end
    local last = refillAt[id]
    if last ~= nil and last.ok == nil and now - last.at >= 1 then
        last.ok = bot:FindItemSlot(last.item) <= 5
        if not last.ok then
            refillFails[id] = (refillFails[id] or 0) + 1
        else
            refillFails[id] = 0
        end
        Log((((((((((("WARDREFILL team=" .. tostring(GetTeam())) .. " hero=") .. Short(bot)) .. " t=") .. tostring(math.floor(now))) .. " item=") .. last.item) .. " from=") .. last.from) .. " ok=") .. tostring(last.ok))
    end
    if (refillFails[id] or 0) >= 2 then
        if last ~= nil and now - last.at < REFILL_PAUSE then
            return
        end
        refillFails[id] = 0
    end
    if swapAt[id] ~= nil and now - swapAt[id] < SWAP_GAP then
        return
    end
    local empty = -1
    local ward = -1
    do
        local i = 0
        while i <= 5 do
            local it = bot:GetItemInSlot(i)
            if it == nil or it == nil then
                empty = i
                break
            end
            if ward < 0 and WARD_ITEM[it:GetName()] == true then
                ward = i
            end
            i = i + 1
        end
    end
    local best = -1
    local bestValue = 0
    do
        local i = 6
        while i <= 8 do
            do
                local __continue111
                repeat
                    local it = bot:GetItemInSlot(i)
                    if it == nil or it == nil then
                        __continue111 = true
                        break
                    end
                    local n = it:GetName()
                    if NO_SWAP[n] == true or __TS__StringStartsWith(n, "item_recipe") then
                        __continue111 = true
                        break
                    end
                    local v = GetItemCost(n)
                    if v > bestValue then
                        bestValue = v
                        best = i
                    end
                    __continue111 = true
                until true
                if not __continue111 then
                    break
                end
            end
            i = i + 1
        end
    end
    if empty >= 0 then
        stuckSince[id] = nil
        if best < 0 then
            return
        end
        local name = bot:GetItemInSlot(best):GetName()
        swapAt[id] = now
        refillAt[id] = {item = name, at = now, from = "empty", ok = nil}
        bot:ActionImmediate_SwapItems(best, empty)
        return
    end
    if ward < 0 or best < 0 or bestValue < STOW_MIN_COST then
        stuckSince[id] = nil
        return
    end
    if stuckSince[id] == nil then
        stuckSince[id] = now
    end
    if now - stuckSince[id] < STUCK_SELL or bot:DistanceFromFountain() > SELL_RANGE then
        return
    end
    local wardItem = bot:GetItemInSlot(ward)
    local wardName = wardItem:GetName()
    local keep = bot:GetItemInSlot(best):GetName()
    swapAt[id] = now
    stuckSince[id] = nil
    bot:ActionImmediate_SellItem(wardItem)
    Log((((((((("WARDSELL team=" .. tostring(GetTeam())) .. " hero=") .. Short(bot)) .. " t=") .. tostring(math.floor(now))) .. " ward=") .. wardName) .. " for=") .. keep)
end
local function SpotCtx(bot)
    local now = DotaTime()
    local plan = PlanTarget()
    local roshan = {}
    if now >= ROSHAN_FROM and jmz.IsRoshanAlive() then
        roshan[#roshan + 1] = Utils.RadiantRoshanLoc
        roshan[#roshan + 1] = Utils.DireRoshanLoc
    end
    return {
        team = GetTeam(),
        from = bot:GetLocation(),
        ahead = Ahead() or plan ~= nil and plan.kind == "push",
        plan = plan ~= nil and plan.loc or nil,
        roshan = roshan,
        now = now
    }
end
local function ObsOk(loc, allied, enemySentries)
    return not NearAny(allied, loc, OBS_SPREAD) and not NearAny(enemySentries, loc, ENEMY_SENTRY_NEAR)
end
local function Jitter(base)
    local d = Rng.Direction(Rng.Float(0, JITTER))
    local l = Vector(base.x + d.x, base.y + d.y, base.z)
    return IsLocationPassable(l) and l or base
end
--- The observer spot for this bot: a weighted random draw among OHA's available spots and the pooled spots.
-- Returns a spot table for mode_ward_generic (location jittered, `base` the list entry), or null.
function ____exports.ObserverSpot(bot, avail, all)
    BuildPool(all)
    local id = bot:GetPlayerID()
    local now = DotaTime()
    local allied = Wards(UnitType.AlliedWards, "obs")
    local enemySentries = Wards(UnitType.EnemyWards, "sen")
    local pre = now < 0
    local cands = {}
    for ____, s in ipairs(avail) do
        if s ~= nil and s ~= nil and s.location ~= nil and ObsOk(s.location, allied, enemySentries) then
            cands[#cands + 1] = s
        end
    end
    if not pre then
        for ____, l in ipairs(Pool()) do
            local dup = false
            for ____, c in ipairs(cands) do
                if Dist(c.location, l) < 300 then
                    dup = true
                    break
                end
            end
            local last = LastUsed(l)
            if not dup and (last == nil or now - last > 360) and ObsOk(l, allied, enemySentries) then
                cands[#cands + 1] = {location = l}
            end
        end
    end
    local reach = {}
    for ____, c in ipairs(cands) do
        if pre or GetUnitToLocationDistance(bot, c.location) <= OBS_REACH then
            reach[#reach + 1] = c
        end
    end
    local st = sticky[id]
    if st ~= nil and now - st.at <= STICK then
        for ____, c in ipairs(reach) do
            if Dist(c.location, st.spot.base.location) < 1 then
                return st.spot
            end
        end
    end
    sticky[id] = nil
    if #reach == 0 then
        return nil
    end
    local ctx = SpotCtx(bot)
    local weights = __TS__ArrayMap(
        reach,
        function(____, c) return pre and 1 or Rules.SpotWeight(
            c.location,
            LastUsed(c.location),
            ctx
        ) end
    )
    local i, rank = unpack(Rules.PickWeighted(
        weights,
        Rng.Float(0, 1)
    ))
    if i < 0 then
        return nil
    end
    local base = reach[i + 1]
    local n = 0
    for ____, w in ipairs(weights) do
        if w > 0 then
            n = n + 1
        end
    end
    local spot = {
        location = Jitter(base.location),
        base = base,
        plant_time_obs = 0,
        plant_time_sentry = 0
    }
    sticky[id] = {spot = spot, at = now}
    WardTrace.NotePick(id, rank, n)
    return spot
end
--- mode_ward_generic placed an observer on `spot` (a spot from ObserverSpot).
function ____exports.PlantedObserver(_bot, spot)
    local l = spot.base ~= nil and spot.base.location or spot.location
    local now = DotaTime()
    local last = #used > 0 and used[#used] or nil
    if last ~= nil and Rules.Dist(last, l) < 1 and now - last.t < 5 then
        return
    end
    used[#used + 1] = {x = l.x, y = l.y, t = now}
end
--- A sentry target near an area: a listed enemy ward (cheat) first, else the likely spot nearest the centre.
local function SentryTarget(bot, near, centre)
    local now = DotaTime()
    local ourSentries = Wards(UnitType.AlliedWards, "sen")
    if ____exports.CheatOn() then
        local best = nil
        local bestD = 1000000000
        for ____, w in ipairs(Wards(UnitType.EnemyWards, "")) do
            do
                local __continue152
                repeat
                    local l = w:GetLocation()
                    if not near(l) or NearAny(ourSentries, l, SENTRY_GAP) or Checked(l, now) or Danger(l) then
                        __continue152 = true
                        break
                    end
                    if jmz.CanBeAttacked(w) then
                        __continue152 = true
                        break
                    end
                    local d = GetUnitToLocationDistance(bot, l)
                    if d < bestD then
                        bestD = d
                        best = {
                            loc = l,
                            known = "cheat",
                            target = KindOf(w)
                        }
                    end
                    __continue152 = true
                until true
                if not __continue152 then
                    break
                end
            end
        end
        if best ~= nil then
            return best
        end
    end
    local best = nil
    local bestD = 1000000000
    for ____, l in ipairs(Pool()) do
        do
            local __continue158
            repeat
                if not near(l) or NearAny(ourSentries, l, SENTRY_GAP) or Checked(l, now) or Danger(l) then
                    __continue158 = true
                    break
                end
                local d = Dist(l, centre)
                if d < bestD then
                    bestD = d
                    best = {loc = l, known = "guess", target = "spot"}
                end
                __continue158 = true
            until true
            if not __continue158 then
                break
            end
        end
    end
    return best
end
local function OurTowers()
    local out = {}
    local lanes = {{Lane.Top, {Tower.Top1, Tower.Top2, Tower.Top3}}, {Lane.Mid, {Tower.Mid1, Tower.Mid2, Tower.Mid3}}, {Lane.Bot, {Tower.Bot1, Tower.Bot2, Tower.Bot3}}}
    for ____, ____value in ipairs(lanes) do
        local lane = ____value[1]
        local list = ____value[2]
        do
            local i = 0
            while i < #list do
                local t = GetTower(
                    GetTeam(),
                    list[i + 1]
                )
                if t ~= nil and t ~= nil and not t:IsNull() and t:IsAlive() then
                    out[#out + 1] = {unit = t, lane = lane, tier = i + 1}
                    break
                end
                i = i + 1
            end
        end
    end
    return out
end
--- The tower to check: the lane the enemy pressures most, else our nearest standing T1/T2.
local function TowerToCheck(bot)
    local towers = OurTowers()
    local enemies = EnemySpots(PRESSURE_SEEN)
    local best = nil
    local bestN = 0
    for ____, t in ipairs(towers) do
        local n = 0
        for ____, e in ipairs(enemies) do
            if GetUnitToLocationDistance(t.unit, e) <= PRESSURE_NEAR then
                n = n + 1
            end
        end
        if n > bestN then
            bestN = n
            best = t.unit
        end
    end
    if best ~= nil then
        return best
    end
    local bestD = TOWER_REACH
    for ____, t in ipairs(towers) do
        do
            local __continue175
            repeat
                if t.tier > 2 then
                    __continue175 = true
                    break
                end
                local d = GetUnitToUnitDistance(bot, t.unit)
                if d < bestD then
                    bestD = d
                    best = t.unit
                end
                __continue175 = true
            until true
            if not __continue175 then
                break
            end
        end
    end
    return best
end
local function Start(bot, p)
    plans[bot:GetPlayerID()] = p
    checked[#checked + 1] = {
        x = p.loc.x,
        y = p.loc.y,
        t = DotaTime()
    }
    Log((((((((((((("WARDPLAN team=" .. tostring(GetTeam())) .. " hero=") .. Short(bot)) .. " t=") .. tostring(math.floor(DotaTime()))) .. " kind=") .. p.kind) .. " why=") .. p.why) .. " x=") .. tostring(math.floor(p.loc.x))) .. " y=") .. tostring(math.floor(p.loc.y)))
    return PLAN_DESIRE
end
local function End(bot, why)
    local id = bot:GetPlayerID()
    local p = plans[id]
    if p ~= nil then
        if p.tower and towerOwner == id then
            towerOwner = -1
        end
        Log((((((((((("WARDPLAN team=" .. tostring(GetTeam())) .. " hero=") .. Short(bot)) .. " t=") .. tostring(math.floor(DotaTime()))) .. " kind=") .. p.kind) .. " why=") .. p.why) .. " end=") .. why)
    end
    plans[id] = nil
    return 0
end
local function NewPlan(kind, why, c, tower)
    return {
        kind = kind,
        why = why,
        known = c.known,
        target = c.target,
        loc = c.loc,
        since = DotaTime(),
        ordered = false,
        plantedAt = -1,
        charges = -1,
        tower = tower
    }
end
local function ConsiderPlans(bot)
    local now = DotaTime()
    local me = bot:GetLocation()
    local sentry = FindWard(bot, "sen")
    local target = PlanTarget()
    if sentry ~= nil and target ~= nil and Dist(me, target.loc) <= PLAN_REACH then
        local c = SentryTarget(
            bot,
            function(l) return Rules.DistToSegment(l, me, target.loc) <= PATH_NEAR end,
            target.loc
        )
        if c ~= nil then
            return Start(
                bot,
                NewPlan("sen", target.kind, c, false)
            )
        end
    end
    if sentry ~= nil and now >= TOWER_FROM then
        local allies = {}
        for ____, h in ipairs(GetUnitList(UnitType.AlliedHeroes)) do
            if h ~= nil and h ~= nil and h:IsAlive() and not h:IsIllusion() then
                allies[#allies + 1] = h:GetLocation()
            end
        end
        local enemies = EnemySpots(DANGER_SEEN)
        if Rules.FightLikely(
            allies,
            me,
            enemies,
            FIGHT_RADIUS,
            FIGHT_ENEMY
        ) then
            local centre = Rules.Centroid(allies, me, FIGHT_RADIUS)
            local cv = Vector(centre.x, centre.y, me.z)
            local c = SentryTarget(
                bot,
                function(l) return Dist(l, cv) <= FIGHT_SPOT end,
                cv
            )
            if c ~= nil then
                return Start(
                    bot,
                    NewPlan("sen", "fight", c, false)
                )
            end
        end
    end
    local obs = FindWard(bot, "obs")
    if obs ~= nil and target ~= nil and Dist(me, target.loc) <= PLAN_REACH then
        local allied = Wards(UnitType.AlliedWards, "obs")
        if not NearAny(allied, target.loc, OBS_GAP) then
            local enemySentries = Wards(UnitType.EnemyWards, "sen")
            local ctx = SpotCtx(bot)
            local cands = {}
            local weights = {}
            for ____, l in ipairs(Pool()) do
                do
                    local __continue197
                    repeat
                        if Dist(l, target.loc) > Rules.PLAN_NEAR or NearAny(allied, l, OBS_GAP) or NearAny(enemySentries, l, ENEMY_SENTRY_NEAR) or Danger(l) then
                            __continue197 = true
                            break
                        end
                        cands[#cands + 1] = l
                        weights[#weights + 1] = Rules.SpotWeight(
                            l,
                            LastUsed(l),
                            ctx
                        )
                        __continue197 = true
                    until true
                    if not __continue197 then
                        break
                    end
                end
            end
            local i, rank = unpack(Rules.PickWeighted(
                weights,
                Rng.Float(0, 1)
            ))
            if i >= 0 then
                local n = 0
                for ____, w in ipairs(weights) do
                    if w > 0 then
                        n = n + 1
                    end
                end
                WardTrace.NotePick(
                    bot:GetPlayerID(),
                    rank,
                    n
                )
                used[#used + 1] = {x = cands[i + 1].x, y = cands[i + 1].y, t = now}
                return Start(
                    bot,
                    NewPlan(
                        "obs",
                        "approach",
                        {
                            loc = Jitter(cands[i + 1]),
                            known = "-",
                            target = "spot"
                        },
                        false
                    )
                )
            end
        end
    end
    if sentry ~= nil and now >= TOWER_FROM then
        if towerNextAt < 0 then
            towerNextAt = TOWER_FROM + Rng.Float(0, 60)
        end
        if now >= towerNextAt and towerOwner < 0 then
            towerNextAt = now + Rng.Float(TOWER_GAP_MIN, TOWER_GAP_MAX)
            local t = TowerToCheck(bot)
            if t ~= nil then
                local tl = t:GetLocation()
                local c = SentryTarget(
                    bot,
                    function(l) return Dist(l, tl) <= TOWER_NEAR end,
                    tl
                )
                if c ~= nil then
                    towerOwner = bot:GetPlayerID()
                    return Start(
                        bot,
                        NewPlan("sen", "tower", c, true)
                    )
                end
            end
        end
    end
    return 0
end
--- mode_ward_generic (pos 4/5, flag `wards`): PLAN_DESIRE while a plan runs, else 0 (OHA's ward choice runs).
function ____exports.Desire(bot, all)
    BuildPool(all)
    ____exports.CheatOn()
    CheckKill(bot)
    local id = bot:GetPlayerID()
    local p = plans[id]
    local unsafe = Safe(bot, MIN_HP)
    if p ~= nil then
        if unsafe ~= "" then
            return End(bot, unsafe)
        end
        if DotaTime() - p.since > PLAN_MAX then
            return End(bot, "timeout")
        end
        if p.plantedAt < 0 and Danger(p.loc) then
            return End(bot, "danger")
        end
        if p.plantedAt >= 0 then
            if DotaTime() - p.plantedAt > KILL_PHASE or RevealedNear(p.loc) == nil then
                if DotaTime() - p.plantedAt > 1.5 then
                    return End(bot, "done")
                end
            end
            return PLAN_DESIRE
        end
        if FindWard(bot, p.kind) == nil and not p.ordered then
            return End(bot, "noitem")
        end
        return PLAN_DESIRE
    end
    if unsafe ~= "" or jmz.GetPosition(bot) < 4 or DotaTime() < 0 then
        return 0
    end
    return ConsiderPlans(bot)
end
local function Attack(bot, w)
    local id = bot:GetPlayerID()
    local k = kills[id]
    if k == nil or k.ward ~= w then
        kills[id] = {
            ward = w,
            kind = KindOf(w),
            at = DotaTime()
        }
    else
        k.at = DotaTime()
    end
    bot:Action_AttackUnit(w, false)
end
function ____exports.Think(bot)
    local id = bot:GetPlayerID()
    local p = plans[id]
    if p == nil or jmz.CanNotUseAction(bot) then
        return
    end
    if p.plantedAt >= 0 then
        local w = RevealedNear(p.loc)
        if w ~= nil then
            Attack(bot, w)
        end
        return
    end
    local h = FindWard(bot, p.kind)
    if h == nil then
        if p.ordered then
            p.plantedAt = DotaTime()
        end
        return
    end
    local charges = WardCharges(h, p.kind)
    if p.ordered and p.charges >= 0 and charges < p.charges then
        p.plantedAt = DotaTime()
        return
    end
    SwapIn(bot, h)
    if GetUnitToLocationDistance(bot, p.loc) > CAST_NEAR then
        bot:Action_MoveToLocation(p.loc)
        return
    end
    if h.slot > 5 or not jmz.CanCastAbility(h.item) then
        return
    end
    if h.dispenser then
        local obsMode = h.item:GetToggleState()
        if p.kind == "obs" ~= obsMode then
            bot:Action_UseAbilityOnEntity(h.item, bot)
            return
        end
    end
    bot:Action_UseAbilityOnLocation(h.item, p.loc)
    if not p.ordered then
        p.ordered = true
        p.charges = charges
        if p.kind == "sen" then
            Log((((((((((((((("DEWARD team=" .. tostring(GetTeam())) .. " hero=") .. Short(bot)) .. " t=") .. tostring(math.floor(DotaTime()))) .. " target=") .. p.target) .. " x=") .. tostring(math.floor(p.loc.x))) .. " y=") .. tostring(math.floor(p.loc.y))) .. " why=") .. p.why) .. " known=") .. p.known)
        end
    end
end
local killTarget = {}
function ____exports.KillDesire(bot)
    CheckKill(bot)
    local id = bot:GetPlayerID()
    killTarget[id] = nil
    if Safe(bot, KILL_MIN_HP) ~= "" or bot:IsDisarmed() then
        return 0
    end
    local best = nil
    local bestD = KILL_RANGE
    for ____, w in ipairs(Wards(UnitType.EnemyWards, "")) do
        do
            local __continue249
            repeat
                if not jmz.CanBeAttacked(w) then
                    __continue249 = true
                    break
                end
                local d = GetUnitToUnitDistance(bot, w)
                if d > bestD then
                    __continue249 = true
                    break
                end
                local l = w:GetLocation()
                local tower = false
                for ____, b in ipairs(GetUnitList(UnitType.EnemyBuildings)) do
                    if b ~= nil and b ~= nil and b:IsTower() and b:IsAlive() and GetUnitToLocationDistance(b, l) <= TOWER_DANGER then
                        tower = true
                    end
                end
                if tower then
                    __continue249 = true
                    break
                end
                bestD = d
                best = w
                __continue249 = true
            until true
            if not __continue249 then
                break
            end
        end
    end
    if best == nil then
        return 0
    end
    killTarget[id] = best
    return KILL_DESIRE
end
function ____exports.KillThink(bot)
    local w = killTarget[bot:GetPlayerID()]
    if w == nil or jmz.CanNotUseAction(bot) or not jmz.CanBeAttacked(w) then
        return
    end
    Attack(bot, w)
end
--- True when the support should buy a sentry now. `need`: gold to hold for the buy (buyback reserve included).
function ____exports.WantSentry(bot, gold, need, courierBusy)
    local free = RealItems(bot) < 6
    local cost = GetItemCost("item_ward_sentry")
    return Rules.WantSentry({
        now = DotaTime(),
        pos = jmz.GetPosition(bot),
        charges = SentryCount(bot),
        gold = gold,
        cost = cost,
        need = need,
        stock = GetItemStockCount("item_ward_sentry"),
        freeSlot = free,
        courierBusy = courierBusy
    })
end
return ____exports
