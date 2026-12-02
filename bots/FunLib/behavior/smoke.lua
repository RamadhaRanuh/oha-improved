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

local function __TS__ObjectKeys(obj)
    local result = {}
    local len = 0
    for key in pairs(obj) do
        len = len + 1
        result[len] = key
    end
    return result
end

local function __TS__ObjectEntries(obj)
    local result = {}
    local len = 0
    for key in pairs(obj) do
        len = len + 1
        result[len] = {key, obj[key]}
    end
    return result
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
local Short, Bots, ById, Members, InvLog, INV_LOGS, swap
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
function InvLog(bot, from, to)
    if not Utils.DebugMode or swap.invLogs >= INV_LOGS then
        return
    end
    swap.invLogs = swap.invLogs + 1
    local item = bot:GetItemInSlot(to)
    local cd = (item == nil or item == nil) and -1 or item:GetCooldownTimeRemaining()
    local inv = {}
    do
        local i = 0
        while i <= 8 do
            local it = bot:GetItemInSlot(i)
            inv[#inv + 1] = (tostring(i) .. ":") .. ((it == nil or it == nil) and "-" or __TS__StringReplace(
                it:GetName(),
                "item_",
                ""
            ))
            i = i + 1
        end
    end
    print((((((((((((("SMOKEINV team=" .. tostring(GetTeam())) .. " t=") .. tostring(math.floor(DotaTime()))) .. " hero=") .. Short(bot)) .. " from=") .. tostring(from)) .. " to=") .. tostring(to)) .. " cd=") .. tostring(math.floor(cd * 10) / 10)) .. " inv=") .. table.concat(inv, ","))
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
        inMain = false,
        logged = false,
        failLogged = false,
        backLogged = false,
        gateLogged = false,
        lastSlot = -2,
        invLogs = 0
    }
end
INV_LOGS = 6
swap = NewSwap()
local SWAP_CHECK = 0.6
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
            local __continue26
            repeat
                if tier < minTier then
                    __continue26 = true
                    break
                end
                local t = GetTower(enemy, id)
                if t ~= nil and t ~= nil and not t:IsNull() and t:IsAlive() and Dist(
                    t:GetLocation(),
                    loc
                ) <= radius then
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
--- The smoke is in slots 0-8 with a charge and off cooldown. The cast no longer needs it in slots 0-5 first:
-- smoke game d688b6b (2026-12-02) showed the engine undoing a backpack-to-inventory swap within a frame,
-- every second (smoke 7->2, magic wand 2->7 and straight back, no Lua swap call), so the holder swaps and
-- casts in the same think (CastNow).
local function SmokeReady(bot)
    local slot = SmokeSlot(bot)
    if slot < 0 then
        return false
    end
    if slot <= 5 then
        local it = bot:GetItemInSlot(slot)
        return it ~= nil and it ~= nil and jmz.CanCastAbility(it)
    end
    local it = bot:GetItemInSlot(slot)
    return it ~= nil and it ~= nil and it:GetCooldownTimeRemaining() <= 0
end
local SWAP_NEVER = {
    item_aegis = true,
    item_rapier = true,
    item_gem = true,
    item_cheese = true,
    item_refresher_shard = true,
    item_smoke_of_deceit = true
}
local SWAP_LAST = {
    item_ward_observer = true,
    item_ward_sentry = true,
    item_ward_dispenser = true,
    item_dust = true,
    item_magic_wand = true,
    item_magic_stick = true,
    item_faerie_fire = true,
    item_flask = true,
    item_clarity = true,
    item_tango = true,
    item_tango_single = true,
    item_enchanted_mango = true,
    item_blood_grenade = true,
    item_bottle = true
}
--- The main slot the smoke swaps into: empty, else the cheapest item not in SWAP_LAST, else the cheapest one in it.
local function SwapOutSlot(bot)
    local best = -1
    local bestCost = 1000000000
    local last = -1
    local lastCost = 1000000000
    do
        local i = 0
        while i <= 5 do
            do
                local __continue39
                repeat
                    local it = bot:GetItemInSlot(i)
                    if it == nil or it == nil then
                        return i
                    end
                    local name = it:GetName()
                    if SWAP_NEVER[name] == true then
                        __continue39 = true
                        break
                    end
                    local cost = GetItemCost(name)
                    if SWAP_LAST[name] == true then
                        if cost < lastCost then
                            last = i
                            lastCost = cost
                        end
                    elseif cost < bestCost then
                        best = i
                        bestCost = cost
                    end
                    __continue39 = true
                until true
                if not __continue39 then
                    break
                end
            end
            i = i + 1
        end
    end
    return best >= 0 and best or last
end
local castTryLogged = false
--- The holder's cast order: swaps a backpack smoke into SwapOutSlot (aba_global_overrides' gate clock cleared)
-- and orders the cast on the item in the same think, before the engine can move it back. Logs the first try
-- of each plan:
--   SMOKECASTTRY team=2 t=1442 hero=crystal_maiden slot=7 to=0 after=0 out=item_null_talisman
local function CastNow(bot)
    local slot = SmokeSlot(bot)
    if slot < 0 then
        return
    end
    local to = -1
    local out = "none"
    if slot >= 6 then
        to = SwapOutSlot(bot)
        if to >= 0 then
            local it = bot:GetItemInSlot(to)
            out = (it == nil or it == nil) and "empty" or it:GetName()
            bot.itemSwapTime = nil
            bot:ActionImmediate_SwapItems(slot, to)
        end
    end
    local after = bot:FindItemSlot(SMOKE)
    local ____temp_0
    if after >= 0 then
        ____temp_0 = bot:GetItemInSlot(after)
    else
        ____temp_0 = nil
    end
    local item = ____temp_0
    if not castTryLogged and Utils.DebugMode and plan ~= nil then
        castTryLogged = true
        print((((((((((((("SMOKECASTTRY team=" .. tostring(GetTeam())) .. " t=") .. tostring(math.floor(DotaTime()))) .. " hero=") .. Short(bot)) .. " slot=") .. tostring(slot)) .. " to=") .. tostring(to)) .. " after=") .. tostring(after)) .. " out=") .. out)
    end
    if item ~= nil and item ~= nil then
        bot:Action_UseAbility(item)
    end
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
            local __continue60
            repeat
                if tier < 2 then
                    __continue60 = true
                    break
                end
                local t = GetTower(team, id)
                if t ~= nil and t ~= nil and not t:IsNull() and t:IsAlive() and t:WasRecentlyDamagedByAnyHero(BASE_HIT_WINDOW) then
                    return "defend"
                end
                __continue60 = true
            until true
            if not __continue60 then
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
--- The holder: a support whose smoke is in the main inventory (slots 0-5), pos 5 first. In every smoke game of
-- 2026-12-02 a backpack smoke failed to swap into an occupied main slot (SMOKESWAPGATE: gate passed, engine
-- call made, nothing moved), while plans with the smoke already in the inventory cast within seconds. A
-- backpack smoke gets there when the engine fills a slot freed by a used or combined item, and team roam no
-- longer swaps it out (LessValSlot in mode_team_roam_generic).
local function Holder()
    local best = nil
    local bestKey = -1
    for ____, b in ipairs(Bots()) do
        do
            local __continue72
            repeat
                local pos = jmz.GetPosition(b)
                local slot = SmokeSlot(b)
                if pos < 4 or slot < 0 or not Free(b, SQUAD_HP) then
                    __continue72 = true
                    break
                end
                local key = pos + (slot <= 5 and 10 or 0)
                if key > bestKey then
                    best = b
                    bestKey = key
                end
                __continue72 = true
            until true
            if not __continue72 then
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
            local __continue77
            repeat
                local p = Toward(target, home, back)
                if EnemyTowerNear(p, GATHER_CLEAR, 1) then
                    __continue77 = true
                    break
                end
                if EnemiesNear(p, GATHER_CLEAR) > 0 then
                    __continue77 = true
                    break
                end
                if not IsLocationPassable(p) then
                    __continue77 = true
                    break
                end
                return p
            until true
            if not __continue77 then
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
local rejects = {}
local function Reject(why)
    rejects[why] = (rejects[why] or 0) + 1
end
local function Candidates(holder)
    for ____, k in ipairs(__TS__ObjectKeys(rejects)) do
        __TS__Delete(rejects, k)
    end
    local enemies = Brain.Get().enemies
    local theirAncient = GetAncient(GetOpposingTeam()):GetLocation()
    local out = {}
    for ____, e in ipairs(enemies) do
        do
            local __continue102
            repeat
                if not e.alive or e.lastSeenLoc == nil or e.lastSeenAge > TARGET_SEEN then
                    Reject("unseen")
                    __continue102 = true
                    break
                end
                local loc = e.lastSeenLoc
                local others = {}
                local alone = true
                for ____, o in ipairs(enemies) do
                    do
                        local __continue104
                        repeat
                            if o.id == e.id or not o.alive or o.lastSeenLoc == nil or o.lastSeenAge > TARGET_SEEN then
                                __continue104 = true
                                break
                            end
                            others[#others + 1] = o.lastSeenLoc
                            if Dist(o.lastSeenLoc, loc) <= TARGET_ALONE then
                                alone = false
                            end
                            __continue104 = true
                        until true
                        if not __continue104 then
                            break
                        end
                    end
                end
                if not alone then
                    Reject("notalone")
                    __continue102 = true
                    break
                end
                if EnemyTowerNear(loc, TOWER_GAP_T1, 1) or EnemyTowerNear(loc, TOWER_GAP_T2, 2) then
                    Reject("tower")
                    __continue102 = true
                    break
                end
                if Dist(loc, theirAncient) <= ENEMY_BASE_GAP then
                    Reject("base")
                    __continue102 = true
                    break
                end
                local gather = GatherPoint(loc)
                if gather == nil then
                    Reject("nogather")
                    __continue102 = true
                    break
                end
                local squad = PickSquad(holder, gather)
                if squad == nil then
                    Reject("nosquad")
                    __continue102 = true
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
                __continue102 = true
            until true
            if not __continue102 then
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
local lastWhyLog = -999
local WHY_GAP = 60
--- Every 60 s with no plan running, why none started at the last check:
--   SMOKEWHY team=2 t=1392 why=no_holder supports=crystal_maiden:p5:slot7:free1,lion:p4:slot-1:free1
local function WhyLog(now, why)
    if not Utils.DebugMode or now - lastWhyLog < WHY_GAP then
        return
    end
    lastWhyLog = now
    print((((("SMOKEWHY team=" .. tostring(GetTeam())) .. " t=") .. tostring(math.floor(now))) .. " why=") .. why)
end
local function SupportsWhy()
    local out = {}
    for ____, b in ipairs(Bots()) do
        do
            local __continue132
            repeat
                local pos = jmz.GetPosition(b)
                if pos < 4 then
                    __continue132 = true
                    break
                end
                out[#out + 1] = (((((Short(b) .. ":p") .. tostring(pos)) .. ":slot") .. tostring(b:FindItemSlot(SMOKE))) .. ":free") .. tostring(Free(b, SQUAD_HP) and 1 or 0)
                __continue132 = true
            until true
            if not __continue132 then
                break
            end
        end
    end
    return table.concat(out, ",")
end
local function TryStart(now)
    if now < WINDOW_START or now > WINDOW_END then
        return WhyLog(now, "window")
    end
    if now - endedAt < cooldown then
        return WhyLog(
            now,
            "cooldown" .. tostring(math.floor(cooldown - (now - endedAt)))
        )
    end
    if now < nextScan then
        return
    end
    nextScan = now + SCAN_GAP
    if now < nextRoll then
        return WhyLog(
            now,
            "roll_wait" .. tostring(math.floor(nextRoll - now))
        )
    end
    local blocked = BlockedWhy()
    if blocked ~= nil then
        return WhyLog(now, blocked)
    end
    local holder = Holder()
    if holder == nil then
        return WhyLog(
            now,
            "no_holder supports=" .. SupportsWhy()
        )
    end
    local list = Candidates(holder)
    if #list == 0 then
        local r = {}
        for ____, ____value in ipairs(__TS__ObjectEntries(rejects)) do
            local k = ____value[1]
            local v = ____value[2]
            r[#r + 1] = k .. tostring(v)
        end
        return WhyLog(
            now,
            (("no_target holder=" .. Short(holder)) .. " rejects=") .. table.concat(r, ",")
        )
    end
    nextRoll = now + ROLL_GAP * Rng.Float(0.7, 1.3)
    local p = RollChance()
    if Rng.Float(0, 1) >= p then
        return WhyLog(
            now,
            (("roll_failed p" .. __TS__NumberToFixed(p, 2)) .. " n") .. tostring(#list)
        )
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
    castTryLogged = false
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
        local castable = SmokeReady(h)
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
local function SwapLog(bot, result, detail)
    if not Utils.DebugMode or plan == nil then
        return
    end
    print((((((((((("SMOKESWAP team=" .. tostring(GetTeam())) .. " t=") .. tostring(math.floor(DotaTime()))) .. " hero=") .. Short(bot)) .. " target=") .. plan.targetName) .. " result=") .. result) .. " ") .. detail)
end
--- Watches the holder's smoke swap, which team roam issues with OHA's own call (TrySwapInvItemForSmokePlan in
-- mode_team_roam_generic: GetMainInvLessValItemSlot target, once per second while the plan gathers or casts,
-- reported here by NoteSwap). Logs the first result once per plan, and once if the smoke later goes back to
-- the backpack before the cast.
local function SwapWatch(bot)
    local now = DotaTime()
    local slot = SmokeSlot(bot)
    if slot < 0 then
        return
    end
    if swap.lastSlot ~= -2 and slot ~= swap.lastSlot then
        InvLog(bot, swap.lastSlot, slot)
    end
    swap.lastSlot = slot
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
    if swap.pending ~= nil and now - swap.pending.at >= SWAP_CHECK then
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
        swap.pending = nil
    end
end
--- Team roam, right before its smoke swap call for the plan's holder: records the try and, once per plan,
-- the inputs of aba_global_overrides' swap gate as they were before team roam cleared the gap clock:
--   SMOKESWAPGATE team=2 t=801 hero=crystal_maiden from=8 to=4 out=item_headdress gap=37 enemies=0 slottype=1
function ____exports.NoteSwap(bot, from, to, gap, enemies)
    if plan == nil then
        return
    end
    local it = bot:GetItemInSlot(to)
    local out = (it == nil or it == nil) and "empty" or it:GetName()
    swap.tries = swap.tries + 1
    swap.pending = {
        from = from,
        to = to,
        out = out,
        at = DotaTime()
    }
    if not swap.gateLogged and Utils.DebugMode then
        swap.gateLogged = true
        print((((((((((((((((("SMOKESWAPGATE team=" .. tostring(GetTeam())) .. " t=") .. tostring(math.floor(DotaTime()))) .. " hero=") .. Short(bot)) .. " from=") .. tostring(from)) .. " to=") .. tostring(to)) .. " out=") .. out) .. " gap=") .. tostring(math.floor(gap))) .. " enemies=") .. tostring(enemies)) .. " slottype=") .. tostring(bot:GetItemSlotType(from)))
    end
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
        SwapWatch(bot)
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
            if SmokeReady(bot) and not bot:HasModifier(SMOKE_MODIFIER) and now - lastCast >= CAST_GAP then
                lastCast = now
                CastNow(bot)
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
return ____exports
