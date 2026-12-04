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
local UnitType = ____dota.UnitType
local Utils = require(GetScriptDirectory().."/FunLib/utils")
local OBS = "npc_dota_observer_wards"
local SEN = "npc_dota_sentry_wards"
local SCAN = 0.5
local SEE_PERIOD = 30
local HERO_NEAR = 800
local TRUE_SIGHT = 1000
local PICK_KEEP = 90
local scanAt = -999
local seeSlot = -999
local known = {}
local picks = {}
local function Kind(u)
    local n = u:GetUnitName()
    if n == OBS then
        return "obs"
    end
    if n == SEN then
        return "sen"
    end
    return ""
end
local function Short(u)
    return __TS__StringReplace(
        u:GetUnitName(),
        "npc_dota_hero_",
        ""
    )
end
--- Flag `wards`: the bot chose its observer spot as rank `rank` of `n` weighted candidates.
function ____exports.NotePick(id, rank, n)
    picks[id] = {
        text = (tostring(rank) .. "/") .. tostring(n),
        at = DotaTime()
    }
end
local function Nearest(w)
    local best = nil
    local bestD = HERO_NEAR
    for ____, h in ipairs(GetUnitList(UnitType.AlliedHeroes)) do
        do
            local __continue8
            repeat
                if h == nil or h == nil or not h:IsAlive() or h:IsIllusion() then
                    __continue8 = true
                    break
                end
                local d = GetUnitToUnitDistance(h, w)
                if d <= bestD then
                    bestD = d
                    best = h
                end
                __continue8 = true
            until true
            if not __continue8 then
                break
            end
        end
    end
    return best
end
local function Scan(now)
    local seen = {}
    for ____, w in ipairs(GetUnitList(UnitType.AlliedWards)) do
        do
            local __continue13
            repeat
                if w == nil or w == nil or w:IsNull() then
                    __continue13 = true
                    break
                end
                local kind = Kind(w)
                if kind == "" then
                    __continue13 = true
                    break
                end
                local l = w:GetLocation()
                local key = (((kind .. ":") .. tostring(math.floor(l.x / 16))) .. ":") .. tostring(math.floor(l.y / 16))
                seen[key] = true
                if known[key] == true then
                    __continue13 = true
                    break
                end
                local h = Nearest(w)
                local pick = "-"
                if h ~= nil and kind == "obs" then
                    local p = picks[h:GetPlayerID()]
                    if p ~= nil and now - p.at <= PICK_KEEP then
                        pick = p.text
                        __TS__Delete(
                            picks,
                            h:GetPlayerID()
                        )
                    end
                end
                print((((((((((((("WARD team=" .. tostring(GetTeam())) .. " hero=") .. (h ~= nil and Short(h) or "unknown")) .. " t=") .. tostring(math.floor(now))) .. " type=") .. kind) .. " x=") .. tostring(math.floor(l.x))) .. " y=") .. tostring(math.floor(l.y))) .. " pick=") .. pick)
                __continue13 = true
            until true
            if not __continue13 then
                break
            end
        end
    end
    known = seen
end
local function SafeBool(f)
    local ok, v = pcall(f)
    return ok and v == true
end
local function See(now)
    local enemy = GetUnitList(UnitType.EnemyWards)
    local own = GetUnitList(UnitType.AlliedWards)
    local ourSentries = {}
    local ownObs = 0
    local ownSen = 0
    for ____, w in ipairs(own) do
        do
            local __continue22
            repeat
                if w == nil or w == nil then
                    __continue22 = true
                    break
                end
                local k = Kind(w)
                if k == "obs" then
                    ownObs = ownObs + 1
                elseif k == "sen" then
                    ownSen = ownSen + 1
                    ourSentries[#ourSentries + 1] = w
                end
                __continue22 = true
            until true
            if not __continue22 then
                break
            end
        end
    end
    local lObs = 0
    local lSen = 0
    local vObs = 0
    local vSen = 0
    local iObs = 0
    local iSen = 0
    local locOk = 0
    local nearSentry = 0
    local sample = "-"
    for ____, w in ipairs(enemy) do
        do
            local __continue27
            repeat
                if w == nil or w == nil then
                    __continue27 = true
                    break
                end
                local k = Kind(w)
                if k == "" then
                    __continue27 = true
                    break
                end
                local obs = k == "obs"
                if obs then
                    lObs = lObs + 1
                else
                    lSen = lSen + 1
                end
                if SafeBool(function() return w:CanBeSeen() end) then
                    if obs then
                        vObs = vObs + 1
                    else
                        vSen = vSen + 1
                    end
                end
                if SafeBool(function() return w:IsInvisible() end) then
                    if obs then
                        iObs = iObs + 1
                    else
                        iSen = iSen + 1
                    end
                end
                local ok, l = pcall(function() return w:GetLocation() end)
                if ok and l ~= nil and l ~= nil and (l.x ~= 0 or l.y ~= 0) then
                    locOk = locOk + 1
                    if sample == "-" then
                        sample = (tostring(math.floor(l.x)) .. ",") .. tostring(math.floor(l.y))
                    end
                    for ____, s in ipairs(ourSentries) do
                        if GetUnitToLocationDistance(s, l) <= TRUE_SIGHT then
                            nearSentry = nearSentry + 1
                            break
                        end
                    end
                end
                __continue27 = true
            until true
            if not __continue27 then
                break
            end
        end
    end
    local inUnits = 0
    for ____, u in ipairs(GetUnitList(UnitType.Enemies)) do
        if u ~= nil and u ~= nil and Kind(u) ~= "" then
            inUnits = inUnits + 1
        end
    end
    print((((((((((((((((((((((((((("WARDSEE team=" .. tostring(GetTeam())) .. " t=") .. tostring(math.floor(now))) .. " enemyListed=") .. tostring(lObs)) .. "/") .. tostring(lSen)) .. " enemyListedVisible=") .. tostring(vObs)) .. "/") .. tostring(vSen)) .. " enemyInvis=") .. tostring(iObs)) .. "/") .. tostring(iSen)) .. " enemyLocOk=") .. tostring(locOk)) .. " enemyNearOurSentry=") .. tostring(nearSentry)) .. " ownAllied=") .. tostring(ownObs)) .. "/") .. tostring(ownSen)) .. " enemyInUnitsList=") .. tostring(inUnits)) .. " sample=") .. sample)
end
--- Returns true. Every bot of the team calls it; the team prints once per period.
function ____exports.Tick()
    if not Utils.DebugMode then
        return true
    end
    local now = DotaTime()
    if now - scanAt >= SCAN then
        scanAt = now
        Scan(now)
    end
    local slot = math.floor(now / SEE_PERIOD)
    if slot ~= seeSlot then
        local first = seeSlot == -999
        seeSlot = slot
        if not first then
            See(slot * SEE_PERIOD)
        end
    end
    return true
end
return ____exports
