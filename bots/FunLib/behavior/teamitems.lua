--[[ Generated with https://github.com/TypeScriptToLua/TypeScriptToLua ]]
local ____exports = {}
local ____dota = require(GetScriptDirectory().."/ts_libs/dota/index")
local UnitType = ____dota.UnitType
local Utils = require(GetScriptDirectory().."/FunLib/utils")
local jmz = require(GetScriptDirectory().."/FunLib/jmz_func")
local FAMILY = {
    item_shivas_guard = "shivas",
    item_pipe = "pipe",
    item_guardian_greaves = "greaves",
    item_mekansm = "greaves",
    item_crimson_guard = "crimson",
    item_vladmir = "vladmir",
    item_assault = "assault",
    item_spirit_vessel = "vessel",
    item_veil_of_discord = "veil",
    item_lotus_orb = "lotus"
}
local SUPPORT_ALT = {
    "item_lotus_orb",
    "item_aeon_disk",
    "item_glimmer_cape",
    "item_force_staff",
    "item_black_king_bar",
    "item_wind_waker"
}
local CORE_ALT = {
    "item_black_king_bar",
    "item_aeon_disk",
    "item_sphere",
    "item_lotus_orb",
    "item_force_staff"
}
local claims = {}
local function Owns(u, item)
    return u:FindItemSlot(item) >= 0
end
--- The ally (not `bot`) that owns an item of the family or claimed it, or undefined.
local function Holder(bot, family)
    local myId = bot:GetPlayerID()
    for ____, a in ipairs(GetUnitList(UnitType.AlliedHeroes)) do
        do
            local __continue4
            repeat
                if a == nil or a:IsNull() or a:IsIllusion() or a:GetPlayerID() == myId then
                    __continue4 = true
                    break
                end
                for item in pairs(FAMILY) do
                    if FAMILY[item] == family and Owns(a, item) then
                        return a
                    end
                end
                __continue4 = true
            until true
            if not __continue4 then
                break
            end
        end
    end
    local claimer = claims[family]
    if claimer ~= nil and claimer ~= myId then
        for ____, a in ipairs(GetUnitList(UnitType.AlliedHeroes)) do
            if a ~= nil and not a:IsNull() and not a:IsIllusion() and a:GetPlayerID() == claimer then
                return a
            end
        end
    end
    return nil
end
--- True when `item` is a team item (aura / debuff that does not stack) a teammate owns or started first (flag `bank`).
function ____exports.TeammateHolds(bot, item)
    local family = FAMILY[item]
    return family ~= nil and Holder(bot, family) ~= nil
end
local function Planned(list, item)
    for ____, v in ipairs(list) do
        if v == item then
            return true
        end
    end
    return false
end
local function Log(bot, item, to, owner)
    if not Utils.DebugMode then
        return
    end
    print((((((((((("TEAMITEMS team=" .. tostring(GetTeam())) .. " hero=") .. bot:GetUnitName()) .. " t=") .. tostring(math.floor(DotaTime()))) .. " item=") .. item) .. " to=") .. to) .. " owner=") .. owner:GetUnitName())
end
--- The item the bot should start instead of `item` (the same item when there is no clash), or
-- undefined to drop it. `rest` is the bot's remaining build list (any order).
function ____exports.Pick(bot, item, rest)
    local family = FAMILY[item]
    if family == nil then
        return item
    end
    local holder = Holder(bot, family)
    if holder == nil then
        claims[family] = bot:GetPlayerID()
        return item
    end
    local pos = jmz.GetPosition(bot)
    local alts = pos >= 4 and SUPPORT_ALT or CORE_ALT
    for ____, alt in ipairs(alts) do
        do
            local __continue24
            repeat
                if Owns(bot, alt) or Planned(rest, alt) then
                    __continue24 = true
                    break
                end
                local altFamily = FAMILY[alt]
                if altFamily ~= nil and Holder(bot, altFamily) ~= nil then
                    __continue24 = true
                    break
                end
                Log(bot, item, alt, holder)
                return alt
            until true
            if not __continue24 then
                break
            end
        end
    end
    Log(bot, item, "none", holder)
    return nil
end
return ____exports
