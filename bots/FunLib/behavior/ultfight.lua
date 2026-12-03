--[[ Generated with https://github.com/TypeScriptToLua/TypeScriptToLua ]]
-- Lua Library inline imports
local function __TS__StringStartsWith(self, searchString, position)
    if position == nil or position < 0 then
        position = 0
    end
    return string.sub(self, position + 1, #searchString + position) == searchString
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
local jmz = require(GetScriptDirectory().."/FunLib/jmz_func")
local Utils = require(GetScriptDirectory().."/FunLib/utils")
local ____dota = require(GetScriptDirectory().."/ts_libs/dota/index")
local BotMode = ____dota.BotMode
local GASP_HP = 0.3
local GASP_HIT = 2
local GASP_RANGE = 700
local MARK_WINDOW = 2
local LOG_GAP = 2
local ULT_REFRESH = 10
local GASP_RETRY = 1.5
local B_NO_TARGET = 4
local B_UNIT_TARGET = 8
local B_POINT = 16
local B_VECTOR = 1073741824
local T_FRIENDLY = 1
local T_ENEMY = 2
--- Ults the generic cast gets wrong: self-movement escapes or initiations, ally or both-team targets with a choice, combo spells.
local SKIP = {
    storm_spirit_ball_lightning = true,
    wisp_relocate = true,
    void_spirit_astral_step = true,
    rattletrap_hookshot = true,
    ember_spirit_fire_remnant = true,
    ember_spirit_activate_fire_remnant = true,
    morphling_replicate = true,
    morphling_morph_replicate = true,
    tinker_rearm = true,
    invoker_invoke = true,
    rubick_spell_steal = true,
    terrorblade_sunder = true,
    legion_commander_duel = true,
    huskar_life_break = true,
    axe_culling_blade = true,
    templar_assassin_psionic_trap = true,
    abyssal_underlord_dark_portal = true,
    dawnbreaker_solar_guardian = true
}
--- Friendly unit-target ults that are right on oneself when about to die.
local SELF_CAST = {oracle_false_promise = true}
local ultOf = {}
local readyBefore = {}
local gaspAt = {}
local logAt = {}
local function Has(field, bit)
    return math.floor(field / bit) % 2 == 1
end
local function Usable(a)
    return a ~= nil and a ~= nil and not a:IsNull() and not a:IsHidden() and a:GetLevel() > 0
end
--- The bot's trained, visible ultimate (scanned every ULT_REFRESH s, or when the cached one is gone).
function ____exports.Ult(bot)
    local id = bot:GetPlayerID()
    local now = DotaTime()
    local c = ultOf[id]
    if c ~= nil and now - c.at < ULT_REFRESH and (c.ability == nil or Usable(c.ability)) then
        return c.ability
    end
    local found
    do
        local i = 0
        while i < 16 do
            local a = bot:GetAbilityInSlot(i)
            if Usable(a) and a:IsUltimate() and not __TS__StringStartsWith(
                a:GetName(),
                "special_bonus"
            ) then
                found = a
                break
            end
            i = i + 1
        end
    end
    ultOf[id] = {ability = found, at = now}
    return found
end
local function RealEnemies(bot, radius)
    local out = {}
    for ____, e in ipairs(bot:GetNearbyHeroes(radius, true, BotMode.None)) do
        if jmz.IsValidHero(e) and not jmz.IsSuspiciousIllusion(e) then
            out[#out + 1] = e
        end
    end
    return out
end
local function Log(bot, ult, why, now)
    local id = bot:GetPlayerID()
    if logAt[id] ~= nil and now - logAt[id] < LOG_GAP then
        return
    end
    logAt[id] = now
    local allies = 0
    for ____, a in ipairs(bot:GetNearbyHeroes(1200, false, BotMode.None)) do
        if a ~= bot and jmz.IsValidHero(a) then
            allies = allies + 1
        end
    end
    local hero = __TS__StringReplace(
        bot:GetUnitName(),
        "npc_dota_hero_",
        ""
    )
    print((((((((((((((("ULTFIGHT team=" .. tostring(GetTeam())) .. " t=") .. tostring(math.floor(now))) .. " hero=") .. hero) .. " ability=") .. ult:GetName()) .. " why=") .. why) .. " enemies=") .. tostring(#RealEnemies(bot, 1200))) .. " allies=") .. tostring(allies)) .. " hp=") .. __TS__NumberToFixed(
        jmz.GetHP(bot),
        2
    ))
end
--- Trace only: once per think, before the bot's ability script. A ult that was ready at the last think and
-- is now in its cast phase, channelling or on cooldown was cast; print it when a mark explains it.
function ____exports.Observe(bot)
    if not Utils.DebugMode then
        return
    end
    local ult = ____exports.Ult(bot)
    if ult == nil then
        return
    end
    local id = bot:GetPlayerID()
    local now = DotaTime()
    local busy = ult:IsInAbilityPhase() or ult:IsChanneling() or ult:GetCooldownTimeRemaining() > 0
    local was = readyBefore[id] == true
    readyBefore[id] = not busy
    if not was or not busy then
        return
    end
    local why
    local gasp = gaspAt[id]
    local rule = bot.ultfightRuleAt
    local wide = bot.ultfightWideAt
    if gasp ~= nil and now - gasp <= MARK_WINDOW then
        why = "lastgasp"
    elseif rule ~= nil and now - rule <= MARK_WINDOW then
        why = "herorule"
    elseif wide ~= nil and now - wide <= MARK_WINDOW then
        why = "teamfight"
    end
    if why ~= nil then
        Log(bot, ult, why, now)
    end
end
local function Lowest(units)
    local best
    local hp = 2
    for ____, u in ipairs(units) do
        local h = jmz.GetHP(u)
        if h < hp then
            hp = h
            best = u
        end
    end
    return best
end
local function Nearest(bot, units)
    local best
    local d = 1000000000
    for ____, u in ipairs(units) do
        local x = GetUnitToUnitDistance(bot, u)
        if x < d then
            d = x
            best = u
        end
    end
    return best
end
--- Before the hero's ability script: a bot about to die casts its ult. Returns true when it ordered a cast
-- (the hero script is then skipped for this think).
function ____exports.LastGasp(bot)
    if bot:GetLevel() < 6 or bot:IsInvisible() or jmz.CanNotUseAbility(bot) then
        return false
    end
    local last = gaspAt[bot:GetPlayerID()]
    if last ~= nil and DotaTime() - last < GASP_RETRY then
        return false
    end
    if jmz.GetHP(bot) >= GASP_HP or not bot:WasRecentlyDamagedByAnyHero(GASP_HIT) then
        return false
    end
    if bot:DistanceFromFountain() < 600 then
        return false
    end
    local close = RealEnemies(bot, GASP_RANGE)
    if #close == 0 then
        return false
    end
    local ult = ____exports.Ult(bot)
    if ult == nil or not ult:IsFullyCastable() or ult:IsPassive() or ult:IsToggle() then
        return false
    end
    local name = ult:GetName()
    if SKIP[name] == true or __TS__StringStartsWith(name, "techies_") then
        return false
    end
    local behavior = ult:GetBehavior()
    if Has(behavior, B_VECTOR) then
        return false
    end
    local team = ult:GetTargetTeam()
    local range = ult:GetCastRange()
    if range <= 0 then
        range = GASP_RANGE
    end
    local now = DotaTime()
    local id = bot:GetPlayerID()
    if Has(behavior, B_UNIT_TARGET) then
        if SELF_CAST[name] == true then
            bot:Action_UseAbilityOnEntity(ult, bot)
        else
            if not Has(team, T_ENEMY) then
                return false
            end
            local inRange = {}
            for ____, e in ipairs(RealEnemies(bot, range + 150)) do
                if jmz.CanCastOnNonMagicImmune(e) then
                    inRange[#inRange + 1] = e
                end
            end
            local target = Lowest(inRange)
            if target == nil then
                return false
            end
            bot:Action_UseAbilityOnEntity(ult, target)
        end
    elseif Has(behavior, B_POINT) then
        if team ~= 0 and Has(team, T_FRIENDLY) and not Has(team, T_ENEMY) then
            return false
        end
        local radius = ult:GetAOERadius()
        if radius <= 0 then
            radius = 200
        end
        local loc
        local aoe = bot:FindAoELocation(
            true,
            true,
            bot:GetLocation(),
            range,
            radius,
            0,
            0
        )
        if aoe ~= nil and aoe.count >= 1 and GetUnitToLocationDistance(bot, aoe.targetloc) <= range + 100 then
            loc = aoe.targetloc
        else
            local e = Nearest(
                bot,
                RealEnemies(bot, range + 100)
            )
            if e ~= nil then
                loc = e:GetLocation()
            end
        end
        if loc == nil then
            return false
        end
        bot:Action_UseAbilityOnLocation(ult, loc)
    elseif Has(behavior, B_NO_TARGET) then
        local radius = ult:GetAOERadius()
        if radius > 0 then
            local e = Nearest(bot, close)
            if e == nil or GetUnitToUnitDistance(bot, e) > radius then
                return false
            end
        end
        bot:Action_UseAbility(ult)
    else
        return false
    end
    gaspAt[id] = now
    return true
end
return ____exports
