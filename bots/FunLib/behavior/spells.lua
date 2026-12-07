--[[ Generated with https://github.com/TypeScriptToLua/TypeScriptToLua ]]
-- Lua Library inline imports
local function __TS__ArrayIndexOf(self, searchElement, fromIndex)
    if fromIndex == nil then
        fromIndex = 0
    end
    local len = #self
    if len == 0 then
        return -1
    end
    if fromIndex >= len then
        return -1
    end
    if fromIndex < 0 then
        fromIndex = len + fromIndex
        if fromIndex < 0 then
            fromIndex = 0
        end
    end
    for i = fromIndex + 1, len do
        if self[i] == searchElement then
            return i - 1
        end
    end
    return -1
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

local function __TS__CountVarargs(...)
    return select("#", ...)
end

local function __TS__ArraySplice(self, ...)
    local args = {...}
    local len = #self
    local actualArgumentCount = __TS__CountVarargs(...)
    local start = args[1]
    local deleteCount = args[2]
    if start < 0 then
        start = len + start
        if start < 0 then
            start = 0
        end
    elseif start > len then
        start = len
    end
    local itemCount = actualArgumentCount - 2
    if itemCount < 0 then
        itemCount = 0
    end
    local actualDeleteCount
    if actualArgumentCount == 0 then
        actualDeleteCount = 0
    elseif actualArgumentCount == 1 then
        actualDeleteCount = len - start
    else
        actualDeleteCount = deleteCount or 0
        if actualDeleteCount < 0 then
            actualDeleteCount = 0
        end
        if actualDeleteCount > len - start then
            actualDeleteCount = len - start
        end
    end
    local out = {}
    for k = 1, actualDeleteCount do
        local from = start + k
        if self[from] ~= nil then
            out[k] = self[from]
        end
    end
    if itemCount < actualDeleteCount then
        for k = start + 1, len - actualDeleteCount do
            local from = k + actualDeleteCount
            local to = k + itemCount
            if self[from] then
                self[to] = self[from]
            else
                self[to] = nil
            end
        end
        for k = len - actualDeleteCount + itemCount + 1, len do
            self[k] = nil
        end
    elseif itemCount > actualDeleteCount then
        for k = len - actualDeleteCount, start + 1, -1 do
            local from = k + actualDeleteCount
            local to = k + itemCount
            if self[from] then
                self[to] = self[from]
            else
                self[to] = nil
            end
        end
    end
    local j = start + 1
    for i = 3, actualArgumentCount do
        self[j] = args[i]
        j = j + 1
    end
    for k = #self, len - actualDeleteCount + itemCount + 1, -1 do
        self[k] = nil
    end
    return out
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
-- End of Lua Library inline imports
local ____exports = {}
local Trace
local ____dota = require(GetScriptDirectory().."/ts_libs/dota/index")
local BotMode = ____dota.BotMode
local Utils = require(GetScriptDirectory().."/FunLib/utils")
function Trace(bot, text)
    if Utils.DebugMode then
        print((((((("SPELLDODGE team=" .. tostring(GetTeam())) .. " hero=") .. __TS__StringReplace(
            bot:GetUnitName(),
            "npc_dota_hero_",
            ""
        )) .. " t=") .. __TS__NumberToFixed(
            DotaTime(),
            1
        )) .. " ") .. text)
    end
end
local BID = 0.95
local HARD_BID = 0.99
local SCAN = 0.1
local MAX_BID = 4
local COOLDOWN = 1.5
local KILL_HP = 0.25
local KILL_RANGE = 700
local SAFE_HP = 0.35
local EXIT_MARGIN = 150
local BLIND_STEP = 500
local CHAIN_NEAR = 1200
local CHAIN_GAP = 650
local CHAIN_STEP = 450
local WALL_NEAR = 450
local WALL_BACK = 650
--- Area debuffs carried only while inside the area. caster: the hero at the area's centre, if any.
-- hard: always leave (a root that repeats, a silence, heavy damage). Soft areas (a slow or a burn the bot can
-- push through) are left only in a fight or when hurt, and accepted after SOFT_TRIES dodges (see SoftOk), so a
-- bot that wants to push through a Sand Storm does not walk in and out of it.
-- keep: s each place an ally carried the debuff stays a keep-out spot (stationary areas only: a bot that walked
-- out of a Pit of Malice walked straight back in and was rooted again, smoke-spells33 t=797-803).
local LEAVE_MODS = {
    modifier_abyssal_underlord_pit_of_malice_slow = {r = 400, hard = true, keep = 6},
    modifier_abyssal_underlord_pit_of_malice_ensare = {r = 400, hard = true, keep = 6},
    modifier_disruptor_static_storm = {r = 650, hard = true, keep = 3},
    modifier_skywrath_mystic_flare_aura_effect = {r = 200, hard = true, keep = 2},
    modifier_crystal_maiden_freezing_field_slow = {r = 835, hard = true, keep = 0, caster = "npc_dota_hero_crystal_maiden"},
    modifier_sand_king_epicenter_slow = {r = 750, hard = true, keep = 0, caster = "npc_dota_hero_sand_king"},
    modifier_abyssal_underlord_firestorm_burn = {r = 450, hard = false, keep = 0},
    modifier_jakiro_macropyre_burn = {r = 300, hard = false, keep = 0},
    modifier_sandking_sand_storm_slow = {r = 550, hard = false, keep = 0},
    modifier_sniper_shrapnel_slow = {r = 450, hard = false, keep = 0},
    modifier_warlock_upheaval = {r = 650, hard = false, keep = 0},
    modifier_invoker_chaos_meteor_burn = {r = 300, hard = false, keep = 0},
    modifier_snapfire_magma_burn_slow = {r = 400, hard = false, keep = 0}
}
--- Enemy ground zones (GetAvoidanceZones) to walk out of; true = hard, false = soft.
local LEAVE_ZONES = {
    invoker_emp = true,
    invoker_sun_strike = true,
    disruptor_static_storm = true,
    lina_light_strike_array = true,
    leshrac_split_earth = true,
    kunkka_torrent = true,
    jakiro_macropyre = false
}
local KEEP_OUT = 300
local KEEP_GROUP = 700
local SAMPLE_GAP = 0.25
local FIGHT_RANGE = 1200
local FIGHT_ENEMIES = 2
local FIGHT_ENEMIES_LANE = 3
local LANING_END = 600
local REACHED = 120
local CAST_RAY = 900
local CENTRE_MAX = 420
local CENTRE_KEEP = 12
local SOFT_HURT = 0.5
local SOFT_TRIES = 2
local SOFT_WINDOW = 20
local SOFT_MUST = 0.3
local WALL = "dark_seer_wall_of_replica"
local CHAIN = "lich_chain_frost"
local CHAIN_MOD = "modifier_lich_chainfrost_slow"
local states = {}
local function Dist(ax, ay, bx, by)
    return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
end
local function Fountain()
    return Utils.GetTeamFountainTpPoint()
end
local function EnemyTeam(z)
    if z.caster ~= nil and z.caster ~= nil then
        return z.caster:GetTeam() ~= GetTeam()
    end
    return __TS__ArrayIndexOf(
        GetTeamPlayers(GetTeam()),
        z.playerid
    ) < 0
end
local function EnemyHeroes(bot, r)
    return __TS__ArrayFilter(
        bot:GetNearbyHeroes(
            math.min(r, 1599),
            true,
            BotMode.None
        ),
        function(____, h) return h ~= nil and h ~= nil and h:CanBeSeen() and not h:IsIllusion() end
    )
end
--- Unit direction (x, y) away from the enemy heroes within 1600, mixed with the way to our fountain.
local function SafeDir(bot)
    local l = bot:GetLocation()
    local ex = 0
    local ey = 0
    for ____, e in ipairs(EnemyHeroes(bot, 1600)) do
        local el = e:GetLocation()
        local d = math.max(
            1,
            Dist(l.x, l.y, el.x, el.y)
        )
        ex = ex + (l.x - el.x) / d
        ey = ey + (l.y - el.y) / d
    end
    local f = Fountain()
    local fd = math.max(
        1,
        Dist(l.x, l.y, f.x, f.y)
    )
    local en = math.sqrt(ex * ex + ey * ey)
    local dx = (f.x - l.x) / fd
    local dy = (f.y - l.y) / fd
    if en > 0.01 then
        dx = 0.6 * ex / en + 0.4 * dx
        dy = 0.6 * ey / en + 0.4 * dy
    end
    local n = math.max(
        0.001,
        math.sqrt(dx * dx + dy * dy)
    )
    return {dx / n, dy / n}
end
--- The point `dist` from (x, y) along (dx, dy), turned up to 90 degrees either way until it is walkable.
local function Walkable(x, y, dx, dy, dist)
    for ____, a in ipairs({
        0,
        0.5,
        -0.5,
        1,
        -1,
        1.57,
        -1.57
    }) do
        local c = math.cos(a)
        local s = math.sin(a)
        local tx = x + (dx * c - dy * s) * dist
        local ty = y + (dx * s + dy * c) * dist
        if IsLocationPassable(Vector(tx, ty, 0)) then
            return {tx, ty}
        end
    end
    return {x + dx * dist, y + dy * dist}
end
--- Walk out of a circle (cx, cy, r); centre unknown (cx undefined): BLIND_STEP along SafeDir.
local function ExitPoint(bot, cx, cy, r)
    local l = bot:GetLocation()
    if cx == nil or cy == nil then
        local dx, dy = unpack(SafeDir(bot))
        return Walkable(
            l.x,
            l.y,
            dx,
            dy,
            BLIND_STEP
        )
    end
    local d = Dist(l.x, l.y, cx, cy)
    local dx
    local dy
    if d < 50 then
        dx, dy = unpack(SafeDir(bot))
    else
        dx = (l.x - cx) / d
        dy = (l.y - cy) / d
    end
    return Walkable(
        l.x,
        l.y,
        dx,
        dy,
        math.max(150, r + EXIT_MARGIN - d)
    )
end
local function Disabled(bot)
    return bot:IsMagicImmune() or bot:IsStunned() or bot:IsRooted() or bot:IsHexed() or bot:IsNightmared() or bot:IsChanneling()
end
local function KillInReach(bot)
    if bot:GetHealth() / math.max(
        1,
        bot:GetMaxHealth()
    ) <= SAFE_HP then
        return false
    end
    for ____, e in ipairs(EnemyHeroes(bot, KILL_RANGE)) do
        if e:GetHealth() / math.max(
            1,
            e:GetMaxHealth()
        ) < KILL_HP then
            return true
        end
    end
    return false
end
local function Mods(bot)
    local out = {}
    local n = bot:NumModifiers()
    do
        local i = 0
        while i < n do
            local name = bot:GetModifierName(i)
            if name ~= nil and name ~= nil then
                out[#out + 1] = name
            end
            i = i + 1
        end
    end
    return out
end
local function Hp(u)
    return u:GetHealth() / math.max(
        1,
        u:GetMaxHealth()
    )
end
--- Team-wide keep-out spots: where a bot carried a stationary hard debuff (one Lua VM per team).
local spots = {}
local function NoteSpots(bot, s, mods, now)
    do
        local i = #spots - 1
        while i >= 0 do
            if spots[i + 1]["until"] <= now then
                __TS__ArraySplice(spots, i, 1)
            end
            i = i - 1
        end
    end
    if now - s.sampleAt < SAMPLE_GAP then
        return
    end
    s.sampleAt = now
    local l = bot:GetLocation()
    for ____, name in ipairs(mods) do
        local m = LEAVE_MODS[name]
        if m ~= nil and m.hard and m.keep > 0 then
            spots[#spots + 1] = {x = l.x, y = l.y, ["until"] = now + m.keep, mod = name}
        end
    end
end
--- Centre of the live spots of `mod` within KEEP_GROUP of (x, y); undefined when they are all at one place.
local function SpotCentre(x, y, mod)
    local sx = 0
    local sy = 0
    local n = 0
    for ____, p in ipairs(spots) do
        do
            local __continue38
            repeat
                if p.mod ~= mod or Dist(x, y, p.x, p.y) > KEEP_GROUP then
                    __continue38 = true
                    break
                end
                sx = sx + p.x
                sy = sy + p.y
                n = n + 1
                __continue38 = true
            until true
            if not __continue38 then
                break
            end
        end
    end
    if n < 2 then
        return nil
    end
    local cx = sx / n
    local cy = sy / n
    local ____temp_0
    if Dist(x, y, cx, cy) < 80 then
        ____temp_0 = nil
    else
        ____temp_0 = {cx, cy}
    end
    return ____temp_0
end
--- A soft area is left only in a fight (an enemy hero within FIGHT_RANGE) or below SOFT_HURT hp; after
-- SOFT_TRIES dodges of the same debuff within SOFT_WINDOW s the bot accepts it (it keeps walking back in, so
-- what it wants is in there: a push, a farm) until SOFT_WINDOW s pass or its hp falls below SOFT_MUST.
local function SoftOk(bot, s, name, now)
    local hp = Hp(bot)
    if hp < SOFT_MUST then
        return true
    end
    if s.plan ~= nil and s.plan.spell == name then
        return true
    end
    if (s.acceptUntil[name] or -999) > now then
        return false
    end
    local need = DotaTime() < LANING_END and FIGHT_ENEMIES_LANE or FIGHT_ENEMIES
    if hp >= SOFT_HURT and #EnemyHeroes(bot, FIGHT_RANGE) < need then
        return false
    end
    local tries = __TS__ArrayFilter(
        s.softStarts[name] or ({}),
        function(____, t) return now - t < SOFT_WINDOW end
    )
    s.softStarts[name] = tries
    if #tries >= SOFT_TRIES then
        s.acceptUntil[name] = now + SOFT_WINDOW
        Trace(
            bot,
            (("accept spell=" .. name) .. " tries=") .. tostring(#tries)
        )
        return false
    end
    return true
end
--- A cast-at-a-point area (Pit of Malice, Mystic Flare...) has its centre on the caster's facing ray at cast time.
-- At the first scan with the debuff, the visible enemy hero whose facing ray passes closest to the bot gives the
-- estimate: the point of that ray nearest the bot, if it is within CENTRE_MAX of the bot. Kept CENTRE_KEEP s.
-- Why: 50 of 64 Pit re-roots in smoke-spellsv2-33/34 came before the bot got out (blind exit direction).
local function NoteCentres(bot, s, mods, now)
    local carried = {}
    for ____, name in ipairs(mods) do
        carried[name] = true
    end
    for ____, name in ipairs(__TS__ObjectKeys(s.done)) do
        if not carried[name] then
            __TS__Delete(s.done, name)
        end
    end
    for ____, name in ipairs(__TS__ObjectKeys(s.centre)) do
        if not carried[name] and s.centre[name]["until"] <= now then
            __TS__Delete(s.centre, name)
        end
    end
    local l = bot:GetLocation()
    for ____, name in ipairs(mods) do
        do
            local __continue58
            repeat
                local m = LEAVE_MODS[name]
                if m == nil or m.keep <= 0 or s.centre[name] ~= nil then
                    __continue58 = true
                    break
                end
                local best
                local bestD = CENTRE_MAX
                for ____, e in ipairs(EnemyHeroes(bot, CAST_RAY + 300)) do
                    do
                        local __continue60
                        repeat
                            local el = e:GetLocation()
                            local a = e:GetFacing() * math.pi / 180
                            local ux = math.cos(a)
                            local uy = math.sin(a)
                            local along = (l.x - el.x) * ux + (l.y - el.y) * uy
                            if along <= 0 or along > CAST_RAY then
                                __continue60 = true
                                break
                            end
                            local px = el.x + ux * along
                            local py = el.y + uy * along
                            local d = Dist(l.x, l.y, px, py)
                            if d < bestD then
                                bestD = d
                                best = {px, py}
                            end
                            __continue60 = true
                        until true
                        if not __continue60 then
                            break
                        end
                    end
                end
                if best ~= nil and bestD >= 60 then
                    s.centre[name] = {x = best[1], y = best[2], ["until"] = now + CENTRE_KEEP}
                end
                __continue58 = true
            until true
            if not __continue58 then
                break
            end
        end
    end
end
local function LeavePlan(bot, s, mods, now)
    local l = bot:GetLocation()
    local carried = {}
    for ____, name in ipairs(mods) do
        do
            local __continue67
            repeat
                carried[name] = true
                local m = LEAVE_MODS[name]
                if m == nil or s.done[name] then
                    __continue67 = true
                    break
                end
                if not m.hard and not SoftOk(bot, s, name, now) then
                    __continue67 = true
                    break
                end
                local cx
                local cy
                for ____, e in ipairs(EnemyHeroes(bot, m.r + 300)) do
                    if m.caster ~= nil and (e:GetUnitName() == m.caster or e:IsChanneling()) then
                        cx = e:GetLocation().x
                        cy = e:GetLocation().y
                        break
                    end
                end
                local est = s.centre[name]
                if cx == nil and est ~= nil and est["until"] > now then
                    cx = est.x
                    cy = est.y
                end
                if cx == nil and m.keep > 0 then
                    local c = SpotCentre(l.x, l.y, name)
                    if c ~= nil then
                        cx, cy = unpack(c)
                    end
                end
                local x, y = unpack(ExitPoint(bot, cx, cy, m.r))
                return {
                    rule = "leave",
                    spell = name,
                    hard = m.hard,
                    fixed = cx == nil,
                    x = x,
                    y = y,
                    start = 0,
                    hp = 0
                }
            until true
            if not __continue67 then
                break
            end
        end
    end
    for ____, p in ipairs(spots) do
        do
            local __continue77
            repeat
                if carried[p.mod] or Dist(l.x, l.y, p.x, p.y) > KEEP_OUT then
                    __continue77 = true
                    break
                end
                local c = SpotCentre(l.x, l.y, p.mod)
                local cx, cy = unpack(c ~= nil and c or ({p.x, p.y}))
                local d = math.max(
                    1,
                    Dist(l.x, l.y, cx, cy)
                )
                local x, y = unpack(Walkable(
                    l.x,
                    l.y,
                    (l.x - cx) / d,
                    (l.y - cy) / d,
                    KEEP_OUT + EXIT_MARGIN - math.min(d, KEEP_OUT)
                ))
                return {
                    rule = "keepout",
                    spell = p.mod,
                    hard = true,
                    fixed = false,
                    x = x,
                    y = y,
                    start = 0,
                    hp = 0
                }
            until true
            if not __continue77 then
                break
            end
        end
    end
    for ____, z in ipairs(GetAvoidanceZones()) do
        do
            local __continue80
            repeat
                local name = z.ability ~= nil and z.ability ~= nil and z.ability:GetName() or ""
                local hard = LEAVE_ZONES[name]
                if hard == nil or not EnemyTeam(z) then
                    __continue80 = true
                    break
                end
                if Dist(l.x, l.y, z.location.x, z.location.y) > z.radius + 50 then
                    __continue80 = true
                    break
                end
                if not hard and not SoftOk(bot, s, name, now) then
                    __continue80 = true
                    break
                end
                local x, y = unpack(ExitPoint(bot, z.location.x, z.location.y, z.radius))
                return {
                    rule = "leave",
                    spell = name,
                    hard = hard,
                    fixed = false,
                    x = x,
                    y = y,
                    start = 0,
                    hp = 0
                }
            until true
            if not __continue80 then
                break
            end
        end
    end
    return nil
end
local function ChainNear(bot)
    local allies = bot:GetNearbyHeroes(CHAIN_NEAR, false, BotMode.None)
    for ____, a in ipairs(allies) do
        do
            local __continue86
            repeat
                if a == nil or a == nil then
                    __continue86 = true
                    break
                end
                if a:HasModifier(CHAIN_MOD) then
                    return true
                end
                for ____, p in ipairs(a:GetIncomingTrackingProjectiles()) do
                    if not p.is_attack and p.ability ~= nil and p.ability ~= nil and p.ability:GetName() == CHAIN then
                        return true
                    end
                end
                __continue86 = true
            until true
            if not __continue86 then
                break
            end
        end
    end
    return false
end
local function SpreadPlan(bot)
    if not ChainNear(bot) then
        return nil
    end
    local l = bot:GetLocation()
    local near = {}
    for ____, a in ipairs(bot:GetNearbyHeroes(CHAIN_GAP, false, BotMode.None)) do
        if a ~= nil and a ~= nil and a ~= bot then
            near[#near + 1] = a
        end
    end
    for ____, c in ipairs(bot:GetNearbyCreeps(CHAIN_GAP, false)) do
        if c ~= nil and c ~= nil then
            near[#near + 1] = c
        end
    end
    if #near == 0 then
        return nil
    end
    local dx = 0
    local dy = 0
    for ____, u in ipairs(near) do
        local ul = u:GetLocation()
        local d = math.max(
            50,
            Dist(l.x, l.y, ul.x, ul.y)
        )
        dx = dx + (l.x - ul.x) / (d * d)
        dy = dy + (l.y - ul.y) / (d * d)
    end
    local sx, sy = unpack(SafeDir(bot))
    local n = math.sqrt(dx * dx + dy * dy)
    if n < 1e-9 then
        dx = sx
        dy = sy
    else
        dx = 0.7 * dx / n + 0.3 * sx
        dy = 0.7 * dy / n + 0.3 * sy
    end
    local m = math.max(
        0.001,
        math.sqrt(dx * dx + dy * dy)
    )
    local x, y = unpack(Walkable(
        l.x,
        l.y,
        dx / m,
        dy / m,
        CHAIN_STEP
    ))
    return {
        rule = "spread",
        spell = CHAIN,
        hard = true,
        fixed = false,
        x = x,
        y = y,
        start = 0,
        hp = 0
    }
end
local function WallPlan(bot)
    local l = bot:GetLocation()
    local pts = {}
    for ____, z in ipairs(GetAvoidanceZones()) do
        do
            local __continue107
            repeat
                if z.ability == nil or z.ability == nil or z.ability:GetName() ~= WALL or not EnemyTeam(z) then
                    __continue107 = true
                    break
                end
                pts[#pts + 1] = z.location
                __continue107 = true
            until true
            if not __continue107 then
                break
            end
        end
    end
    if #pts == 0 then
        return nil
    end
    local near = pts[1]
    local nd = 1000000000
    for ____, p in ipairs(pts) do
        local d = Dist(l.x, l.y, p.x, p.y)
        if d < nd then
            nd = d
            near = p
        end
    end
    if nd > WALL_NEAR + 200 then
        return nil
    end
    local far = near
    local fd = 0
    for ____, p in ipairs(pts) do
        local d = Dist(near.x, near.y, p.x, p.y)
        if d < 1500 and d > fd then
            fd = d
            far = p
        end
    end
    local nx
    local ny
    local line
    if fd < 50 then
        local d = math.max(1, nd)
        nx = (l.x - near.x) / d
        ny = (l.y - near.y) / d
        line = nd
    else
        local ux = (far.x - near.x) / fd
        local uy = (far.y - near.y) / fd
        nx = -uy
        ny = ux
        line = (l.x - near.x) * nx + (l.y - near.y) * ny
        if line < 0 then
            nx = -nx
            ny = -ny
            line = -line
        end
    end
    if line > WALL_NEAR then
        return nil
    end
    local x, y = unpack(Walkable(
        l.x,
        l.y,
        nx,
        ny,
        WALL_BACK - line
    ))
    return {
        rule = "wall",
        spell = WALL,
        hard = true,
        fixed = false,
        x = x,
        y = y,
        start = 0,
        hp = 0
    }
end
local DIAG_GAP = 3
local function Diag(bot, s, now, text, key)
    if not Utils.DebugMode or now - (s.diagAt[key] or -999) < DIAG_GAP then
        return
    end
    s.diagAt[key] = now
    Trace(bot, text)
end
local function EndPlan(bot, s, now)
    local p = s.plan
    if p == nil then
        return
    end
    Trace(
        bot,
        (((("end rule=" .. p.rule) .. " dur=") .. __TS__NumberToFixed(now - p.start, 1)) .. " hp=") .. __TS__NumberToFixed(
            bot:GetHealth() / math.max(
                1,
                bot:GetMaxHealth()
            ),
            2
        )
    )
    s.plan = nil
end
--- Team-roam bid: BID while the bot should get out of a spell, else 0.
function ____exports.Desire(bot)
    local now = DotaTime()
    local id = bot:GetPlayerID()
    local s = states[id]
    if s == nil then
        s = {
            at = -999,
            desire = 0,
            plan = nil,
            coolUntil = -999,
            sampleAt = -999,
            softStarts = {},
            acceptUntil = {},
            done = {},
            centre = {},
            diagAt = {}
        }
        states[id] = s
    end
    if now - s.at < SCAN then
        return s.desire
    end
    s.at = now
    local next = nil
    local mods = bot:IsAlive() and Mods(bot) or ({})
    NoteSpots(bot, s, mods, now)
    NoteCentres(bot, s, mods, now)
    if bot:IsAlive() then
        next = LeavePlan(bot, s, mods, now)
        if next == nil then
            next = SpreadPlan(bot)
        end
        if next == nil then
            next = WallPlan(bot)
        end
        if next ~= nil then
            local kill = next.rule ~= "wall" and KillInReach(bot)
            local why = now < s.coolUntil and "cooldown" or (Disabled(bot) and "disabled" or (kill and "kill" or ""))
            if why ~= "" then
                Diag(
                    bot,
                    s,
                    now,
                    (((("skip rule=" .. next.rule) .. " spell=") .. next.spell) .. " why=") .. why,
                    why
                )
                next = nil
            end
        end
    end
    if next == nil then
        EndPlan(bot, s, now)
        s.desire = 0
        return 0
    end
    local cur = s.plan
    if cur ~= nil and now - cur.start >= MAX_BID then
        EndPlan(bot, s, now)
        s.coolUntil = now + COOLDOWN
        s.desire = 0
        return 0
    end
    if cur == nil or cur.rule ~= next.rule or cur.spell ~= next.spell then
        if cur ~= nil then
            EndPlan(bot, s, now)
        end
        if not next.hard then
            local ____temp_1 = s.softStarts[next.spell] or ({})
            s.softStarts[next.spell] = ____temp_1
            ____temp_1[#____temp_1 + 1] = now
        end
        next.start = now
        next.hp = bot:GetHealth() / math.max(
            1,
            bot:GetMaxHealth()
        )
        local l = bot:GetLocation()
        Trace(
            bot,
            (((("rule=" .. next.rule) .. " spell=") .. next.spell) .. " move=") .. tostring(math.floor(Dist(l.x, l.y, next.x, next.y)))
        )
        s.plan = next
    elseif cur.fixed then
        local l = bot:GetLocation()
        if Dist(l.x, l.y, cur.x, cur.y) <= REACHED then
            s.done[cur.spell] = true
            EndPlan(bot, s, now)
            s.desire = 0
            return 0
        end
    else
        cur.spell = next.spell
        cur.fixed = next.fixed
        cur.x = next.x
        cur.y = next.y
    end
    if s.plan ~= nil and now - s.plan.start > 0.5 and bot:GetActiveMode() ~= BotMode.TeamRoam then
        Diag(
            bot,
            s,
            now,
            (((("lost rule=" .. s.plan.rule) .. " mode=") .. tostring(bot:GetActiveMode())) .. " hp=") .. __TS__NumberToFixed(
                Hp(bot),
                2
            ),
            "lost"
        )
    end
    s.desire = s.plan ~= nil and s.plan.hard and HARD_BID or BID
    return s.desire
end
--- Flag `saveitems`: the exit point of this bot's hard dodge under way, or undefined.
function ____exports.HardExit(bot)
    local s = states[bot:GetPlayerID()]
    if s == nil or s.plan == nil or not s.plan.hard or s.desire <= 0 then
        return nil
    end
    return {x = s.plan.x, y = s.plan.y, rule = s.plan.rule}
end
--- Team-roam Think while the bid won: walk to the exit point.
function ____exports.Think(bot)
    local s = states[bot:GetPlayerID()]
    if s == nil or s.plan == nil then
        return
    end
    bot:Action_MoveToLocation(Vector(s.plan.x, s.plan.y, 0))
end
return ____exports
