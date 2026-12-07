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
local ____dota = require(GetScriptDirectory().."/ts_libs/dota/index")
local BotMode = ____dota.BotMode
local Utils = require(GetScriptDirectory().."/FunLib/utils")
local Spells = require(GetScriptDirectory().."/FunLib/behavior/spells")
local HIST = 2
local SAMPLE = 0.1
local BURST = 0.3
local LOW = 0.45
local ENEMY_NEAR = 900
local ROOT_HP = 0.6
local FACE_DEG = 30
local FORCE_MIN = 350
local ROOTS = {
    modifier_abyssal_underlord_pit_of_malice_ensare = true,
    modifier_invoker_cold_snap_freeze = true,
    modifier_crystal_maiden_frostbite = true,
    modifier_treant_overgrowth = true,
    modifier_ember_spirit_searing_chains = true,
    modifier_naga_siren_ensnare = true,
    modifier_meepo_earthbind = true
}
local hist = {}
local function Hp(u)
    return u:GetHealth() / math.max(
        1,
        u:GetMaxHealth()
    )
end
local function Short(u)
    return __TS__StringReplace(
        u:GetUnitName(),
        "npc_dota_hero_",
        ""
    )
end
local function EnemyNear(bot)
    for ____, e in ipairs(bot:GetNearbyHeroes(ENEMY_NEAR, true, BotMode.None)) do
        if e ~= nil and e ~= nil and e:CanBeSeen() and not e:IsIllusion() then
            return true
        end
    end
    return false
end
--- Highest health fraction in the last HIST s minus now (sampled every SAMPLE s, kept per bot).
local function Lost(bot)
    local id = bot:GetPlayerID()
    local now = DotaTime()
    local h = hist[id]
    if h == nil then
        h = {}
        hist[id] = h
    end
    local hp = Hp(bot)
    if #h == 0 or now - h[#h].t >= SAMPLE then
        h[#h + 1] = {t = now, hp = hp}
    end
    while #h > 0 and now - h[1].t > HIST do
        table.remove(h, 1)
    end
    local top = hp
    for ____, s in ipairs(h) do
        if s.hp > top then
            top = s.hp
        end
    end
    return top - hp
end
local function Trace(bot, text)
    if Utils.DebugMode then
        print((((((("SAVEITEM team=" .. tostring(GetTeam())) .. " hero=") .. Short(bot)) .. " t=") .. __TS__NumberToFixed(
            DotaTime(),
            1
        )) .. " ") .. text)
    end
end
--- Eul's / Wind Waker on self now? Called every item think while the item is castable.
function ____exports.SelfEul(bot)
    if not bot:IsAlive() or bot:IsMagicImmune() then
        return false
    end
    local lost = Lost(bot)
    local hp = Hp(bot)
    if not EnemyNear(bot) then
        return false
    end
    if lost >= BURST and hp < LOW then
        Trace(
            bot,
            (("item=eul why=burst lost=" .. __TS__NumberToFixed(lost, 2)) .. " hp=") .. __TS__NumberToFixed(hp, 2)
        )
        return true
    end
    if hp < ROOT_HP then
        local n = bot:NumModifiers()
        do
            local i = 0
            while i < n do
                local name = bot:GetModifierName(i)
                if name ~= nil and name ~= nil and ROOTS[name] == true then
                    Trace(
                        bot,
                        (("item=eul why=root mod=" .. name) .. " hp=") .. __TS__NumberToFixed(hp, 2)
                    )
                    return true
                end
                i = i + 1
            end
        end
    end
    return false
end
--- Force Staff / Hurricane Pike on self now (flag `spells` hard dodge towards its exit)?
function ____exports.SelfForce(bot)
    if not bot:IsAlive() or bot:IsRooted() then
        return false
    end
    local exit = Spells.HardExit(bot)
    if exit == nil then
        return false
    end
    local l = bot:GetLocation()
    local dx = exit.x - l.x
    local dy = exit.y - l.y
    local dist = math.sqrt(dx * dx + dy * dy)
    if dist <= FORCE_MIN then
        return false
    end
    local want = math.atan2(dy, dx) * 180 / math.pi
    local diff = math.abs((want - bot:GetFacing()) % 360 + 360) % 360
    if diff > 180 then
        diff = 360 - diff
    end
    if diff > FACE_DEG then
        return false
    end
    Trace(
        bot,
        (("item=force why=spells rule=" .. exit.rule) .. " dist=") .. tostring(math.floor(dist))
    )
    return true
end
return ____exports
