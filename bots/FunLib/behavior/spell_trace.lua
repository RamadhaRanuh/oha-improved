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

local function __TS__ObjectKeys(obj)
    local result = {}
    local len = 0
    for key in pairs(obj) do
        len = len + 1
        result[len] = key
    end
    return result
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
local UnitType = ____dota.UnitType
local MOD_SCAN = 0.25
local MAX_EPISODE = 60
local PROJ_SCAN = 0.1
local PROJ_GAP = 2
local TEAM_SCAN = 0.1
local LINE_GAP = 1.5
local UNIT_SCAN = 0.5
local states = {}
local teamAt = -999
local zones = {}
local lineSeen = {}
local unitAt = -999
local unitSeen = {}
local function ScanUnits(now)
    for ____, ____value in ipairs({{UnitType.Enemies, "enemies"}, {UnitType.All, "all"}}) do
        local list = ____value[1]
        local kind = ____value[2]
        for ____, u in ipairs(GetUnitList(list)) do
            do
                local __continue4
                repeat
                    if u == nil or u == nil or u:IsHero() or u:IsCreep() or u:IsBuilding() then
                        __continue4 = true
                        break
                    end
                    if kind == "all" and (u:GetTeam() == GetTeam() or u:GetTeam() == GetOpposingTeam()) then
                        __continue4 = true
                        break
                    end
                    local name = u:GetUnitName()
                    if __TS__StringIncludes(name, "ward") or __TS__StringIncludes(name, "courier") then
                        __continue4 = true
                        break
                    end
                    local l = u:GetLocation()
                    local key = (((name .. "@") .. tostring(math.floor(l.x / 100))) .. ",") .. tostring(math.floor(l.y / 100))
                    if unitSeen[key] ~= nil and now - unitSeen[key] < 10 then
                        __continue4 = true
                        break
                    end
                    unitSeen[key] = now
                    print((((((((((("SPELLUNIT team=" .. tostring(GetTeam())) .. " t=") .. __TS__NumberToFixed(now, 1)) .. " name=") .. name) .. " x=") .. tostring(math.floor(l.x))) .. " y=") .. tostring(math.floor(l.y))) .. " list=") .. kind)
                    __continue4 = true
                until true
                if not __continue4 then
                    break
                end
            end
        end
    end
end
local function Short(name)
    return __TS__StringReplace(name, "npc_dota_hero_", "")
end
local function Hp(u)
    return u:GetHealth() / math.max(
        1,
        u:GetMaxHealth()
    )
end
local function Mods(bot)
    local out = {}
    local n = bot:NumModifiers()
    do
        local i = 0
        while i < n do
            local name = bot:GetModifierName(i)
            if name ~= nil and name ~= nil and not __TS__StringStartsWith(name, "modifier_item_") then
                out[#out + 1] = name
            end
            i = i + 1
        end
    end
    return out
end
local function EndEpisode(bot, name, e, now, died)
    local dur = now - e.t
    if dur > MAX_EPISODE then
        return
    end
    local l = bot:GetLocation()
    local mv = math.floor(math.sqrt((l.x - e.x) ^ 2 + (l.y - e.y) ^ 2))
    print(((((((((((((((("SPELLMOD team=" .. tostring(GetTeam())) .. " hero=") .. Short(bot:GetUnitName())) .. " t=") .. __TS__NumberToFixed(e.t, 1)) .. " mod=") .. name) .. " dur=") .. __TS__NumberToFixed(dur, 1)) .. " mv=") .. tostring(mv)) .. " hp=") .. __TS__NumberToFixed(e.hp, 2)) .. ">") .. __TS__NumberToFixed(
        died and 0 or Hp(bot),
        2
    )) .. (died and " died=1" or ""))
end
local function ScanMods(bot, s, now)
    local cur = Mods(bot)
    local first = #__TS__ObjectKeys(s.base) == 0 and #__TS__ObjectKeys(s.mods) == 0
    local here = {}
    local l = bot:GetLocation()
    for ____, name in ipairs(cur) do
        do
            local __continue19
            repeat
                here[name] = true
                if first then
                    s.base[name] = true
                    __continue19 = true
                    break
                end
                if s.base[name] == true or s.mods[name] ~= nil then
                    __continue19 = true
                    break
                end
                s.mods[name] = {
                    t = now,
                    x = l.x,
                    y = l.y,
                    hp = Hp(bot)
                }
                __continue19 = true
            until true
            if not __continue19 then
                break
            end
        end
    end
    if first and #cur == 0 then
        s.base["(none)"] = true
    end
    for ____, name in ipairs(__TS__ObjectKeys(s.mods)) do
        do
            local __continue24
            repeat
                if here[name] then
                    __continue24 = true
                    break
                end
                EndEpisode(
                    bot,
                    name,
                    s.mods[name],
                    now,
                    false
                )
                __TS__Delete(s.mods, name)
                __continue24 = true
            until true
            if not __continue24 then
                break
            end
        end
    end
end
local function ScanProjectiles(bot, s, now)
    local l = bot:GetLocation()
    for ____, p in ipairs(bot:GetIncomingTrackingProjectiles()) do
        do
            local __continue28
            repeat
                if p.is_attack or p.ability == nil or p.ability == nil then
                    __continue28 = true
                    break
                end
                local name = p.ability:GetName()
                if s.projSeen[name] ~= nil and now - s.projSeen[name] < PROJ_GAP then
                    __continue28 = true
                    break
                end
                s.projSeen[name] = now
                local caster = p.caster ~= nil and p.caster ~= nil and Short(p.caster:GetUnitName()) or "unknown"
                local dist = math.floor(math.sqrt((p.location.x - l.x) ^ 2 + (p.location.y - l.y) ^ 2))
                print((((((((((("SPELLPROJ team=" .. tostring(GetTeam())) .. " hero=") .. Short(bot:GetUnitName())) .. " t=") .. __TS__NumberToFixed(now, 1)) .. " ability=") .. name) .. " caster=") .. caster) .. " dist=") .. tostring(dist))
                __continue28 = true
            until true
            if not __continue28 then
                break
            end
        end
    end
end
local function OurHeroesIn(x, y, r)
    local n = 0
    do
        local i = 1
        while i <= 5 do
            do
                local __continue33
                repeat
                    local h = GetTeamMember(i)
                    if h == nil or h == nil or not h:IsAlive() then
                        __continue33 = true
                        break
                    end
                    local l = h:GetLocation()
                    if (l.x - x) ^ 2 + (l.y - y) ^ 2 <= r * r then
                        n = n + 1
                    end
                    __continue33 = true
                until true
                if not __continue33 then
                    break
                end
            end
            i = i + 1
        end
    end
    return n
end
local function ScanTeam(now)
    local next = {}
    for ____, z in ipairs(GetAvoidanceZones()) do
        do
            local __continue37
            repeat
                local name = z.ability ~= nil and z.ability ~= nil and z.ability:GetName() or "unknown"
                local key = (((name .. "@") .. tostring(math.floor(z.location.x / 50))) .. ",") .. tostring(math.floor(z.location.y / 50))
                local old = zones[key]
                if old ~= nil then
                    old.seen = now
                    next[key] = old
                    __continue37 = true
                    break
                end
                local caster = z.caster ~= nil and z.caster ~= nil and Short(z.caster:GetUnitName()) or "unknown"
                next[key] = {
                    t = now,
                    seen = now,
                    inside = OurHeroesIn(z.location.x, z.location.y, z.radius),
                    text = (((((((("ability=" .. name) .. " caster=") .. caster) .. " x=") .. tostring(math.floor(z.location.x))) .. " y=") .. tostring(math.floor(z.location.y))) .. " r=") .. tostring(math.floor(z.radius))
                }
                __continue37 = true
            until true
            if not __continue37 then
                break
            end
        end
    end
    for ____, key in ipairs(__TS__ObjectKeys(zones)) do
        do
            local __continue40
            repeat
                if next[key] ~= nil then
                    __continue40 = true
                    break
                end
                local z = zones[key]
                print((((((((("SPELLZONE team=" .. tostring(GetTeam())) .. " t=") .. __TS__NumberToFixed(z.t, 1)) .. " ") .. z.text) .. " dur=") .. __TS__NumberToFixed(z.seen - z.t, 1)) .. " in=") .. tostring(z.inside))
                __continue40 = true
            until true
            if not __continue40 then
                break
            end
        end
    end
    zones = next
    for ____, p in ipairs(GetLinearProjectiles()) do
        do
            local __continue43
            repeat
                local name = p.ability ~= nil and p.ability ~= nil and p.ability:GetName() or "unknown"
                local caster = p.caster ~= nil and p.caster ~= nil and Short(p.caster:GetUnitName()) or "unknown"
                local key = (name .. "@") .. caster
                if lineSeen[key] ~= nil and now - lineSeen[key] < LINE_GAP then
                    __continue43 = true
                    break
                end
                lineSeen[key] = now
                local speed = math.floor(math.sqrt(p.velocity.x ^ 2 + p.velocity.y ^ 2))
                print((((((((((((((("SPELLLINE team=" .. tostring(GetTeam())) .. " t=") .. __TS__NumberToFixed(now, 1)) .. " ability=") .. name) .. " caster=") .. caster) .. " x=") .. tostring(math.floor(p.location.x))) .. " y=") .. tostring(math.floor(p.location.y))) .. " speed=") .. tostring(speed)) .. " r=") .. tostring(math.floor(p.radius)))
                __continue43 = true
            until true
            if not __continue43 then
                break
            end
        end
    end
end
--- Every frame, from behavior/trace Tick (bot is a real hero of this team).
function ____exports.Tick(bot)
    local now = DotaTime()
    if now - teamAt >= TEAM_SCAN then
        teamAt = now
        ScanTeam(now)
    end
    if now - unitAt >= UNIT_SCAN then
        unitAt = now
        ScanUnits(now)
    end
    local id = bot:GetPlayerID()
    local s = states[id]
    if s == nil then
        s = {
            alive = false,
            modAt = -999,
            projAt = -999,
            base = {},
            mods = {},
            projSeen = {}
        }
        states[id] = s
    end
    if not bot:IsAlive() then
        if s.alive then
            for ____, name in ipairs(__TS__ObjectKeys(s.mods)) do
                EndEpisode(
                    bot,
                    name,
                    s.mods[name],
                    now,
                    true
                )
            end
            s.mods = {}
            s.base = {}
        end
        s.alive = false
        return
    end
    s.alive = true
    if now - s.modAt >= MOD_SCAN then
        s.modAt = now
        ScanMods(bot, s, now)
    end
    if now - s.projAt >= PROJ_SCAN then
        s.projAt = now
        ScanProjectiles(bot, s, now)
    end
end
return ____exports
