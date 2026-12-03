--[[ Generated with https://github.com/TypeScriptToLua/TypeScriptToLua ]]
-- Lua Library inline imports
local function __TS__StringIncludes(self, searchString, position)
    if not position then
        position = 1
    else
        position = position + 1
    end
    local index = string.find(self, searchString, position, true)
    return index ~= nil
end

local function __TS__New(target, ...)
    local instance = setmetatable({}, target.prototype)
    instance:____constructor(...)
    return instance
end

local function __TS__Class(self)
    local c = {prototype = {}}
    c.prototype.__index = c.prototype
    c.prototype.constructor = c
    return c
end

local function __TS__ClassExtends(target, base)
    target.____super = base
    local staticMetatable = setmetatable({__index = base}, base)
    setmetatable(target, staticMetatable)
    local baseMetatable = getmetatable(base)
    if baseMetatable then
        if type(baseMetatable.__index) == "function" then
            staticMetatable.__index = baseMetatable.__index
        end
        if type(baseMetatable.__newindex) == "function" then
            staticMetatable.__newindex = baseMetatable.__newindex
        end
    end
    setmetatable(target.prototype, base.prototype)
    if type(base.prototype.__index) == "function" then
        target.prototype.__index = base.prototype.__index
    end
    if type(base.prototype.__newindex) == "function" then
        target.prototype.__newindex = base.prototype.__newindex
    end
    if type(base.prototype.__tostring) == "function" then
        target.prototype.__tostring = base.prototype.__tostring
    end
end

local Error, RangeError, ReferenceError, SyntaxError, TypeError, URIError
do
    local function getErrorStack(self, constructor)
        if debug == nil then
            return nil
        end
        local level = 1
        while true do
            local info = debug.getinfo(level, "f")
            level = level + 1
            if not info then
                level = 1
                break
            elseif info.func == constructor then
                break
            end
        end
        if __TS__StringIncludes(_VERSION, "Lua 5.0") then
            return debug.traceback(("[Level " .. tostring(level)) .. "]")
        else
            return debug.traceback(nil, level)
        end
    end
    local function wrapErrorToString(self, getDescription)
        return function(self)
            local description = getDescription(self)
            local caller = debug.getinfo(3, "f")
            local isClassicLua = __TS__StringIncludes(_VERSION, "Lua 5.0") or _VERSION == "Lua 5.1"
            if isClassicLua or caller and caller.func ~= error then
                return description
            else
                return (description .. "\n") .. tostring(self.stack)
            end
        end
    end
    local function initErrorClass(self, Type, name)
        Type.name = name
        return setmetatable(
            Type,
            {__call = function(____, _self, message) return __TS__New(Type, message) end}
        )
    end
    local ____initErrorClass_1 = initErrorClass
    local ____class_0 = __TS__Class()
    ____class_0.name = ""
    function ____class_0.prototype.____constructor(self, message)
        if message == nil then
            message = ""
        end
        self.message = message
        self.name = "Error"
        self.stack = getErrorStack(nil, self.constructor.new)
        local metatable = getmetatable(self)
        if metatable and not metatable.__errorToStringPatched then
            metatable.__errorToStringPatched = true
            metatable.__tostring = wrapErrorToString(nil, metatable.__tostring)
        end
    end
    function ____class_0.prototype.__tostring(self)
        return self.message ~= "" and (self.name .. ": ") .. self.message or self.name
    end
    Error = ____initErrorClass_1(nil, ____class_0, "Error")
    local function createErrorClass(self, name)
        local ____initErrorClass_3 = initErrorClass
        local ____class_2 = __TS__Class()
        ____class_2.name = ____class_2.name
        __TS__ClassExtends(____class_2, Error)
        function ____class_2.prototype.____constructor(self, ...)
            ____class_2.____super.prototype.____constructor(self, ...)
            self.name = name
        end
        return ____initErrorClass_3(nil, ____class_2, name)
    end
    RangeError = createErrorClass(nil, "RangeError")
    ReferenceError = createErrorClass(nil, "ReferenceError")
    SyntaxError = createErrorClass(nil, "SyntaxError")
    TypeError = createErrorClass(nil, "TypeError")
    URIError = createErrorClass(nil, "URIError")
end

local function __TS__ObjectGetOwnPropertyDescriptors(object)
    local metatable = getmetatable(object)
    if not metatable then
        return {}
    end
    return rawget(metatable, "_descriptors") or ({})
end

local function __TS__Delete(target, key)
    local descriptors = __TS__ObjectGetOwnPropertyDescriptors(target)
    local descriptor = descriptors[key]
    if descriptor then
        if not descriptor.configurable then
            error(
                __TS__New(
                    TypeError,
                    ((("Cannot delete property " .. tostring(key)) .. " of ") .. tostring(target)) .. "."
                ),
                0
            )
        end
        descriptors[key] = nil
        return true
    end
    target[key] = nil
    return true
end
-- End of Lua Library inline imports
local ____exports = {}
local ____dota = require(GetScriptDirectory().."/ts_libs/dota/index")
local Tower = ____dota.Tower
local Barracks = ____dota.Barracks
local UnitType = ____dota.UnitType
local Utils = require(GetScriptDirectory().."/FunLib/utils")
local BASE_FROM = 20 * 60
local FIGHT_FROM = 30 * 60
local RESERVE_FROM = 30 * 60
local RESERVE_LEVEL = 20
local MIN_LEFT = 20
local MIN_LEFT_ANCIENT = 10
local MIN_LEFT_FIGHT = 30
local ANCIENT_RADIUS = 1400
local BASE_STRUCT_RADIUS = 1600
local DEFENDER_RADIUS = 5500
local FIGHT_RADIUS = 1200
local FIGHT_WALK = 6500
local FIGHT_WINDOW = 20
local FIGHT_MAX = 2
local LOG_GAP = 10
local deathAt = {}
local firstLeft = {}
local fightBuys = {}
local logAt = {}
local function Dist(a, b)
    if a == nil or b == nil then
        return math.huge
    end
    local dx = a.x - b.x
    local dy = a.y - b.y
    return math.sqrt(dx * dx + dy * dy)
end
local function Valid(u)
    return u ~= nil and u ~= nil and not u:IsNull() and u:IsAlive()
end
--- Seconds until the dead bot respawns.
function ____exports.TimeLeft(bot, now)
    local id = bot:GetPlayerID()
    local r = bot:GetRespawnTime()
    if deathAt[id] == nil then
        deathAt[id] = now
        firstLeft[id] = r
        return r
    end
    if r < firstLeft[id] - 0.5 then
        return r
    end
    return firstLeft[id] - (now - deathAt[id])
end
--- Forget the death record once the bot is alive again.
function ____exports.OnAlive(bot)
    local id = bot:GetPlayerID()
    __TS__Delete(deathAt, id)
    __TS__Delete(firstLeft, id)
end
local function BaseStructures()
    local team = GetTeam()
    local list = {}
    for ____, t in ipairs({
        Tower.Top3,
        Tower.Mid3,
        Tower.Bot3,
        Tower.Base1,
        Tower.Base2
    }) do
        local u = GetTower(team, t)
        if Valid(u) then
            list[#list + 1] = u
        end
    end
    for ____, b in ipairs({
        Barracks.TopMelee,
        Barracks.TopRanged,
        Barracks.MidMelee,
        Barracks.MidRanged,
        Barracks.BotMelee,
        Barracks.BotRanged
    }) do
        local u = GetBarracks(team, b)
        if Valid(u) then
            list[#list + 1] = u
        end
    end
    local ancient = GetAncient(team)
    if Valid(ancient) then
        list[#list + 1] = ancient
    end
    return list
end
local function VisibleEnemies()
    local out = {}
    for ____, e in ipairs(GetUnitList(UnitType.EnemyHeroes)) do
        if Valid(e) and not e:IsIllusion() then
            out[#out + 1] = e
        end
    end
    return out
end
local function AliveAllies(bot)
    local out = {}
    for ____, a in ipairs(GetUnitList(UnitType.AlliedHeroes)) do
        if Valid(a) and not a:IsIllusion() and a ~= bot then
            out[#out + 1] = a
        end
    end
    return out
end
local function HasReadyTeleport(bot)
    for ____, name in ipairs({"item_travel_boots", "item_travel_boots_2", "item_tpscroll"}) do
        do
            local __continue26
            repeat
                local slot = bot:FindItemSlot(name)
                if slot < 0 then
                    __continue26 = true
                    break
                end
                local item = bot:GetItemInSlot(slot)
                if item ~= nil and item:GetCooldownTimeRemaining() <= 0 then
                    return true
                end
                __continue26 = true
            until true
            if not __continue26 then
                break
            end
        end
    end
    return false
end
local function Log(bot, line, now, always)
    if not Utils.DebugMode then
        return
    end
    local id = bot:GetPlayerID()
    if not always then
        if logAt[id] ~= nil and now - logAt[id] < LOG_GAP then
            return
        end
        logAt[id] = now
    end
    print(line)
end
--- Called for a dead bot that may buy back now (cooldown ready, gold enough checked here too).
-- Returns the reason to buy back, or undefined.
function ____exports.Consider(bot)
    local now = DotaTime()
    local name = bot:GetUnitName()
    local team = GetTeam()
    local left = ____exports.TimeLeft(bot, now)
    if not bot:HasBuyback() then
        return nil
    end
    local cost = bot:GetBuybackCost()
    local gold = bot:GetGold()
    if cost < 0 or gold < cost or bot:GetBuybackCooldown() > 0 then
        return nil
    end
    local head = (((("team=" .. tostring(team)) .. " hero=") .. name) .. " t=") .. tostring(math.floor(now))
    local tail = (((("left=" .. tostring(math.floor(left))) .. " cost=") .. tostring(cost)) .. " gold=") .. tostring(gold)
    if left < MIN_LEFT_ANCIENT then
        return nil
    end
    local enemies = VisibleEnemies()
    local allies = AliveAllies(bot)
    local ancient = GetAncient(team)
    if Valid(ancient) then
        local atAncient = 0
        for ____, e in ipairs(enemies) do
            if GetUnitToUnitDistance(e, ancient) <= ANCIENT_RADIUS then
                atAncient = atAncient + 1
            end
        end
        if atAncient >= 1 then
            Log(
                bot,
                (((("BUYBACK " .. head) .. " why=ancient ") .. tail) .. " enemies=") .. tostring(atAncient),
                now,
                true
            )
            return "ancient"
        end
    end
    if left < MIN_LEFT then
        return nil
    end
    if now >= BASE_FROM and Valid(ancient) then
        local structs = BaseStructures()
        local inBase = 0
        for ____, e in ipairs(enemies) do
            for ____, s in ipairs(structs) do
                if GetUnitToUnitDistance(e, s) <= BASE_STRUCT_RADIUS then
                    inBase = inBase + 1
                    break
                end
            end
        end
        local defenders = 0
        for ____, a in ipairs(allies) do
            if GetUnitToUnitDistance(a, ancient) <= DEFENDER_RADIUS then
                defenders = defenders + 1
            end
        end
        if inBase >= 2 and defenders < inBase then
            Log(
                bot,
                (((((("BUYBACK " .. head) .. " why=base ") .. tail) .. " enemies=") .. tostring(inBase)) .. " allies=") .. tostring(defenders),
                now,
                true
            )
            return "base"
        end
    end
    if now >= FIGHT_FROM and left >= MIN_LEFT_FIGHT and Valid(ancient) then
        while #fightBuys > 0 and now - fightBuys[1] > FIGHT_WINDOW do
            table.remove(fightBuys, 1)
        end
        if #fightBuys < FIGHT_MAX then
            local best
            for ____, a in ipairs(allies) do
                do
                    local __continue57
                    repeat
                        local loc = a:GetLocation()
                        local ne = 0
                        for ____, e in ipairs(enemies) do
                            if Dist(
                                e:GetLocation(),
                                loc
                            ) <= FIGHT_RADIUS then
                                ne = ne + 1
                            end
                        end
                        if ne < 2 then
                            __continue57 = true
                            break
                        end
                        local na = 0
                        for ____, b in ipairs(allies) do
                            if Dist(
                                b:GetLocation(),
                                loc
                            ) <= FIGHT_RADIUS then
                                na = na + 1
                            end
                        end
                        if na < 2 then
                            __continue57 = true
                            break
                        end
                        if best == nil or na + ne > best.allies + best.enemies then
                            best = {allies = na, enemies = ne, loc = loc}
                        end
                        __continue57 = true
                    until true
                    if not __continue57 then
                        break
                    end
                end
            end
            if best ~= nil and best.allies + 1 >= best.enemies then
                local near = Dist(
                    best.loc,
                    ancient:GetLocation()
                ) <= FIGHT_WALK
                if near or HasReadyTeleport(bot) then
                    fightBuys[#fightBuys + 1] = now
                    Log(
                        bot,
                        (((((((("BUYBACK " .. head) .. " why=fight ") .. tail) .. " enemies=") .. tostring(best.enemies)) .. " allies=") .. tostring(best.allies)) .. " near=") .. tostring(near),
                        now,
                        true
                    )
                    return "fight"
                end
                Log(bot, (("BUYBACKNO " .. head) .. " why=fight_far ") .. tail, now, false)
                return nil
            end
        end
    end
    Log(bot, (("BUYBACKNO " .. head) .. " why=no_threat ") .. tail, now, false)
    return nil
end
--- Gold a purchase must leave in hand: the buyback cost late in the game, when buyback is ready soon.
function ____exports.ReserveCost(bot, cost, itemCost)
    if DotaTime() < RESERVE_FROM and bot:GetLevel() < RESERVE_LEVEL then
        return cost
    end
    if bot:GetBuybackCooldown() > 10 then
        return cost
    end
    local bb = bot:GetBuybackCost()
    if bb <= 0 then
        return cost
    end
    return math.max(cost, itemCost + bb)
end
return ____exports
