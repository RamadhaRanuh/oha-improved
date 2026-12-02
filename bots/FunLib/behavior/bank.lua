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
-- End of Lua Library inline imports
local ____exports = {}
local Resolve, PoolOf, InPool, PHYSICAL, CORE_1, CORE_2, CORE_3, SUPPORT
local ____dota = require(GetScriptDirectory().."/ts_libs/dota/index")
local BotMode = ____dota.BotMode
local BotScriptEnums = ____dota.BotScriptEnums
local Utils = require(GetScriptDirectory().."/FunLib/utils")
local jmz = require(GetScriptDirectory().."/FunLib/jmz_func")
local TeamItems = require(GetScriptDirectory().."/FunLib/behavior/teamitems")
function Resolve(bot, item)
    if item ~= PHYSICAL then
        return item
    end
    return bot:GetAttackRange() <= 250 and "item_abyssal_blade" or "item_bloodthorn"
end
function PoolOf(bot)
    local pos = jmz.GetPosition(bot)
    if pos == 1 then
        return CORE_1
    end
    if pos == 2 then
        return CORE_2
    end
    if pos == 3 then
        return CORE_3
    end
    return SUPPORT
end
function InPool(bot, name)
    for ____, raw in ipairs(PoolOf(bot)) do
        if Resolve(bot, raw) == name then
            return true
        end
    end
    return false
end
local SHARD = "item_aghanims_shard"
local MOON = "item_moon_shard"
local BLESSING = "item_ultimate_scepter_2"
local SCEPTER = "item_ultimate_scepter"
local BOOTS1 = "item_travel_boots"
local BOOTS2 = "item_travel_boots_2"
PHYSICAL = "physical"
CORE_1 = {
    SHARD,
    "item_black_king_bar",
    BLESSING,
    "item_satanic",
    "item_butterfly",
    PHYSICAL,
    "item_skadi",
    "item_heart",
    MOON,
    BOOTS2
}
CORE_2 = {
    SHARD,
    "item_black_king_bar",
    BLESSING,
    "item_refresher",
    "item_sheepstick",
    "item_bloodthorn",
    "item_octarine_core",
    "item_heart",
    MOON,
    BOOTS2
}
CORE_3 = {
    SHARD,
    "item_black_king_bar",
    BLESSING,
    "item_assault",
    "item_heart",
    "item_shivas_guard",
    "item_lotus_orb",
    "item_pipe",
    "item_refresher",
    MOON,
    BOOTS2
}
SUPPORT = {
    SHARD,
    "item_black_king_bar",
    "item_glimmer_cape",
    "item_force_staff",
    "item_lotus_orb",
    "item_pipe",
    BLESSING,
    "item_aeon_disk",
    "item_sheepstick",
    "item_octarine_core",
    BOOTS2,
    MOON
}
local NEVER_SELL = {
    item_tpscroll = true,
    item_ward_observer = true,
    item_ward_sentry = true,
    item_ward_dispenser = true,
    item_gem = true,
    item_black_king_bar = true,
    item_ultimate_scepter = true,
    item_ultimate_scepter_2 = true,
    item_ultimate_scepter_roshan = true,
    item_aghanims_shard = true,
    item_aghanims_shard_roshan = true,
    item_moon_shard = true,
    item_aegis = true,
    item_rapier = true,
    item_cheese = true,
    item_refresher_shard = true,
    item_bloodstone = true,
    item_smoke_of_deceit = true,
    item_dust = true,
    item_famango = true,
    item_great_famango = true,
    item_greater_famango = true,
    item_boots = true,
    item_phase_boots = true,
    item_power_treads = true,
    item_arcane_boots = true,
    item_tranquil_boots = true,
    item_travel_boots = true,
    item_travel_boots_2 = true,
    item_guardian_greaves = true,
    item_boots_of_bearing = true,
    item_blink = true,
    item_overwhelming_blink = true,
    item_swift_blink = true,
    item_arcane_blink = true
}
local SELL_RATIO = 0.7
local SELL_GAP = 60
local SHOP_RANGE = 300
local THINK_GAP = 2
local CONSUME_GAP = 3
local SWAP_GAP = 12
local ENEMY_RADIUS = 1200
local SHARD_RETRY = 60
local states = {}
local function StateOf(bot)
    local id = bot:GetPlayerID()
    local st = states[id]
    if st == nil then
        st = {
            started = {},
            sold = {},
            nextThink = -999,
            lastSell = -999,
            lastConsume = -999,
            lastSwap = -999,
            displaced = nil,
            shardWait = -999
        }
        states[id] = st
    end
    return st
end
local function Log(bot, action, item, why)
    if not Utils.DebugMode then
        return
    end
    print((((((((((((("BANK team=" .. tostring(GetTeam())) .. " t=") .. tostring(math.floor(DotaTime()))) .. " hero=") .. bot:GetUnitName()) .. " gold=") .. tostring(bot:GetGold())) .. " action=") .. action) .. " item=") .. item) .. " why=") .. why)
end
--- Gold kept in hand: the buyback plus OHA's late-game margin.
local function Reserve(bot)
    return math.max(
        0,
        bot:GetBuybackCost()
    ) + math.floor(bot:GetNetWorth() / 40)
end
local function Owned(bot, item)
    if item == SHARD then
        return bot:HasModifier("modifier_item_aghanims_shard")
    end
    if item == MOON and bot:HasModifier("modifier_item_moon_shard_consumed") then
        return true
    end
    if item == BLESSING then
        if bot:HasModifier("modifier_item_ultimate_scepter_consumed") then
            return true
        end
        if bot:HasScepter() and bot:FindItemSlot(SCEPTER) < 0 then
            return true
        end
    end
    return bot:FindItemSlot(item) >= 0
end
--- Where the new item has to fit: nowhere (consumed, or an upgrade in place), any of slots 0-8, or a main slot.
local function SlotNeed(bot, item)
    if item == SHARD then
        return "none"
    end
    if item == BOOTS2 then
        return "none"
    end
    if item == BLESSING then
        return bot:FindItemSlot(SCEPTER) >= 0 and "none" or "any"
    end
    if item == MOON then
        return "any"
    end
    return "main"
end
local function FreeSlots(bot, from, to)
    local n = 0
    do
        local i = from
        while i <= to do
            if bot:GetItemInSlot(i) == nil then
                n = n + 1
            end
            i = i + 1
        end
    end
    return n
end
local function Eligible(bot, st, item, now)
    if st.started[item] == true or st.sold[item] == true then
        return false
    end
    if item == SHARD and now < st.shardWait then
        return false
    end
    if Owned(bot, item) then
        return false
    end
    if item == BOOTS2 and bot:FindItemSlot(BOOTS1) < 0 then
        return false
    end
    if item == SHARD and GetItemStockCount(SHARD) <= 0 then
        return false
    end
    if TeamItems.TeammateHolds(bot, item) then
        return false
    end
    return true
end
--- True when `part` goes into `item`, at any depth of its recipe.
local function IsComponent(part, item, depth)
    if depth > 3 then
        return false
    end
    local ways = GetItemComponents(item)
    if ways == nil then
        return false
    end
    for ____, way in ipairs(ways) do
        for ____, c in ipairs(way) do
            if c == part then
                return true
            end
            if IsComponent(part, c, depth + 1) then
                return true
            end
        end
    end
    return false
end
--- The cheapest main-inventory item that may be sold to make room for `item`, if one is cheap enough.
local function SellCandidate(bot, st, item, cost)
    local best
    local bestCost = cost * SELL_RATIO
    do
        local i = 0
        while i <= 5 do
            do
                local __continue38
                repeat
                    local it = bot:GetItemInSlot(i)
                    if it == nil then
                        __continue38 = true
                        break
                    end
                    local name = it:GetName()
                    if NEVER_SELL[name] == true or st.started[name] == true or InPool(bot, name) then
                        __continue38 = true
                        break
                    end
                    if __TS__StringIncludes(name, "token") then
                        __continue38 = true
                        break
                    end
                    local c = GetItemCost(name)
                    if c >= bestCost then
                        __continue38 = true
                        break
                    end
                    if IsComponent(name, item, 0) then
                        __continue38 = true
                        break
                    end
                    best = it
                    bestCost = c
                    __continue38 = true
                until true
                if not __continue38 then
                    break
                end
            end
            i = i + 1
        end
    end
    return best
end
local function EnemyNear(bot)
    local enemies = bot:GetNearbyHeroes(ENEMY_RADIUS, true, BotMode.None)
    return enemies ~= nil and #enemies > 0
end
--- Eat a held moon shard: swap it into the main inventory first, and put the displaced item back afterwards.
local function Moon(bot, st, now)
    if bot:HasModifier("modifier_item_moon_shard_consumed") then
        if st.displaced == nil then
            return
        end
        local back = bot:FindItemSlot(st.displaced)
        if back < 6 or back > 8 then
            st.displaced = nil
            return
        end
        if now < st.lastSwap + SWAP_GAP then
            return
        end
        do
            local i = 0
            while i <= 5 do
                if bot:GetItemInSlot(i) == nil then
                    st.lastSwap = now
                    bot:ActionImmediate_SwapItems(back, i)
                    return
                end
                i = i + 1
            end
        end
        return
    end
    local slot = bot:FindItemSlot(MOON)
    if slot < 0 or slot > 8 or not bot:IsAlive() or EnemyNear(bot) then
        return
    end
    if slot <= 5 then
        if now < st.lastConsume + CONSUME_GAP then
            return
        end
        local it = bot:GetItemInSlot(slot)
        if it == nil then
            return
        end
        st.lastConsume = now
        Log(bot, "consume", MOON, "self")
        bot:Action_UseAbilityOnEntity(it, bot)
        return
    end
    if now < st.lastSwap + SWAP_GAP then
        return
    end
    local to = -1
    local toCost = 1000000000
    do
        local i = 0
        while i <= 5 do
            do
                local __continue67
                repeat
                    local it = bot:GetItemInSlot(i)
                    if it == nil then
                        to = i
                        break
                    end
                    local name = it:GetName()
                    if NEVER_SELL[name] == true and name ~= "item_tpscroll" then
                        __continue67 = true
                        break
                    end
                    local c = GetItemCost(name)
                    if c < toCost then
                        to = i
                        toCost = c
                    end
                    __continue67 = true
                until true
                if not __continue67 then
                    break
                end
            end
            i = i + 1
        end
    end
    if to < 0 then
        return
    end
    local out = bot:GetItemInSlot(to)
    local ____st_1 = st
    local ____temp_0
    if out == nil then
        ____temp_0 = nil
    else
        ____temp_0 = out:GetName()
    end
    ____st_1.displaced = ____temp_0
    st.lastSwap = now
    bot:ActionImmediate_SwapItems(slot, to)
end
--- Called when the bot's purchase list is empty. Returns the item to put on the list (OHA's purchase code
-- buys its components), or undefined. May sell one main item or buy Aghanim's Shard itself.
function ____exports.Think(bot)
    if not bot:IsHero() or bot:IsIllusion() then
        return nil
    end
    local now = DotaTime()
    local st = StateOf(bot)
    Moon(bot, st, now)
    if now < st.nextThink then
        return nil
    end
    st.nextThink = now + THINK_GAP
    local gold = bot:GetGold()
    local reserve = Reserve(bot)
    for ____, raw in ipairs(PoolOf(bot)) do
        do
            local __continue75
            repeat
                local item = Resolve(bot, raw)
                if not Eligible(bot, st, item, now) then
                    __continue75 = true
                    break
                end
                local cost = GetItemCost(item)
                local need = SlotNeed(bot, item)
                if need == "any" and FreeSlots(bot, 0, 8) == 0 then
                    __continue75 = true
                    break
                end
                local sell
                if need == "main" and FreeSlots(bot, 0, 5) == 0 then
                    sell = SellCandidate(bot, st, item, cost)
                    if sell == nil then
                        __continue75 = true
                        break
                    end
                end
                if gold < cost + reserve then
                    return nil
                end
                if item == SHARD then
                    if bot:ActionImmediate_PurchaseItem(SHARD) == PURCHASE_ITEM_SUCCESS then
                        st.started[SHARD] = true
                        Log(bot, "buy", SHARD, "consumable")
                        return nil
                    end
                    st.shardWait = now + SHARD_RETRY
                    __continue75 = true
                    break
                end
                local why = need == "none" and "upgrade" or (need == "any" and "consumable" or "free_slot")
                if sell ~= nil then
                    if now < st.lastSell + SELL_GAP or not bot:IsAlive() or bot:DistanceFromFountain() > SHOP_RANGE then
                        return nil
                    end
                    local name = sell:GetName()
                    Log(bot, "sell", name, "for_" .. item)
                    bot:ActionImmediate_SellItem(sell)
                    st.sold[name] = true
                    st.lastSell = now
                    why = "sold"
                end
                st.started[item] = true
                Log(bot, "buy", item, why)
                return item
            until true
            if not __continue75 then
                break
            end
        end
    end
    return nil
end
return ____exports
