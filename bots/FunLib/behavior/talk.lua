--[[ Generated with https://github.com/TypeScriptToLua/TypeScriptToLua ]]
-- Lua Library inline imports
local function __TS__StringSubstring(self, start, ____end)
    if ____end ~= ____end then
        ____end = 0
    end
    if ____end ~= nil and start > ____end then
        start, ____end = ____end, start
    end
    if start >= 0 then
        start = start + 1
    else
        start = 1
    end
    if ____end ~= nil and ____end < 0 then
        ____end = 0
    end
    return string.sub(self, start, ____end)
end

local function __TS__Number(value)
    local valueType = type(value)
    if valueType == "number" then
        return value
    elseif valueType == "string" then
        local numberValue = tonumber(value)
        if numberValue then
            return numberValue
        end
        if value == "Infinity" then
            return math.huge
        end
        if value == "-Infinity" then
            return -math.huge
        end
        local stringWithoutSpaces = string.gsub(value, "%s", "")
        if stringWithoutSpaces == "" then
            return 0
        end
        return 0 / 0
    elseif valueType == "boolean" then
        return value and 1 or 0
    else
        return 0 / 0
    end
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

local function __TS__CountVarargs(...)
    return select("#", ...)
end

local function __TS__SparseArrayNew(...)
    local sparseArray = {...}
    sparseArray.sparseLength = __TS__CountVarargs(...)
    return sparseArray
end

local function __TS__SparseArrayPush(sparseArray, ...)
    local args = {...}
    local argsLen = __TS__CountVarargs(...)
    local listLen = sparseArray.sparseLength
    for i = 1, argsLen do
        sparseArray[listLen + i] = args[i]
    end
    sparseArray.sparseLength = listLen + argsLen
end

local function __TS__SparseArraySpread(sparseArray)
    local _unpack = unpack or table.unpack
    return _unpack(sparseArray, 1, sparseArray.sparseLength)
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
-- End of Lua Library inline imports
local ____exports = {}
local Rand, RateOf, TeamLead, Side, TeamKills, Level, Custom, Kda, NickOf, OurBots, PersonaOf, Tilted, WeightedPick, VoiceOf, Talkative, PickSpeaker, Vars, HeroLines, HeroKey, Pool, TeamBudget, Say, IsFeeder, FlameTeam, Swing, TowerLines, Customize, BOT_GAP, TEAM_PER_MIN, CHAT_RATE, CHAT_REPLY_RATE, RATE_BOOST, TOWER_GAP, SWING_GAP, BRAG_PER_MIN, KILL_GAP_VAR, RECENT_MAX, REGIONS, REGION_CHANCE, TALKATIVE, humans, queues, lastSpoke, sentTimes, recent, custom, voices, region, muted, towerAlive, lastTowerLine, side, lastSwing, NO_LAUGH, LANES, TIERS
local Utils = require(GetScriptDirectory().."/FunLib/utils")
local Rng = require(GetScriptDirectory().."/FunLib/behavior/rng")
local Persona = require(GetScriptDirectory().."/FunLib/behavior/persona")
local Mood = require(GetScriptDirectory().."/FunLib/behavior/mood")
local ____talk_lines = require(GetScriptDirectory().."/FunLib/behavior/talk_lines")
local LINES = ____talk_lines.LINES
local HERO_TARGET = ____talk_lines.HERO_TARGET
local HERO_SELF = ____talk_lines.HERO_SELF
local Text = require(GetScriptDirectory().."/FunLib/behavior/talk_text")
function Rand()
    return Rng.Float(0, 1)
end
function RateOf(kind)
    local reply = __TS__StringSubstring(kind, 0, 6) == "reply_"
    local ____reply_0
    if reply then
        ____reply_0 = Customize.Chat_Reply_Rate
    else
        ____reply_0 = Customize.Chat_Rate
    end
    local v = ____reply_0
    local base = type(v) == "number" and math.max(
        0,
        math.min(1, v)
    ) or (reply and CHAT_REPLY_RATE or CHAT_RATE)
    return math.min(1, base * (RATE_BOOST[kind] or 1))
end
function TeamLead()
    local bots = OurBots()
    for k in pairs(bots) do
        return Mood.Info(bots[__TS__Number(k)]).lead
    end
    return 0
end
function Side()
    local need = math.max(
        2500,
        150 * (DotaTime() / 60)
    )
    local lead = TeamLead()
    return lead >= need and "ahead" or (lead <= -need and "behind" or "even")
end
function TeamKills(team)
    local k = 0
    for ____, pid in ipairs(GetTeamPlayers(team)) do
        k = k + GetHeroKills(pid)
    end
    return k
end
function Level()
    if Customize.Allow_Trash_Talk == false then
        return 0
    end
    local l = Customize.Trash_Talk_Level
    return type(l) == "number" and l or 1
end
function Custom()
    if custom ~= nil then
        return custom
    end
    custom = {}
    for ____, path in ipairs({
        "game/Customize/trash_talk",
        GetScriptDirectory() .. "/Customize/trash_talk"
    }) do
        local ok, mod = pcall(require, path)
        if ok and type(mod) == "table" and mod ~= nil then
            custom = mod
            break
        end
    end
    return custom
end
function Kda(pid)
    return (tostring(GetHeroKills(pid)) .. "-") .. tostring(GetHeroDeaths(pid))
end
function NickOf(pid)
    return Text.Nick(GetSelectedHeroName(pid) or "")
end
function OurBots()
    local out = {}
    do
        local i = 1
        while i <= 5 do
            local m = GetTeamMember(i)
            if m ~= nil and m ~= nil and m:IsHero() and not m:IsIllusion() and IsPlayerBot(m:GetPlayerID()) then
                out[m:GetPlayerID()] = m
            end
            i = i + 1
        end
    end
    return out
end
function PersonaOf(pid)
    local b = OurBots()[pid]
    return b ~= nil and Persona.Get(b) or "playmaker"
end
function Tilted(pid)
    local b = OurBots()[pid]
    return b ~= nil and Mood.Info(b).mood == "tilted"
end
function WeightedPick(weights, keys)
    local total = 0
    for ____, k in ipairs(keys) do
        total = total + weights[k]
    end
    local roll = Rand() * total
    for ____, k in ipairs(keys) do
        if roll < weights[k] then
            return k
        end
        roll = roll - weights[k]
    end
    return keys[#keys]
end
function VoiceOf(pid)
    local known = voices[pid]
    if known ~= nil then
        return known
    end
    if region < 0 then
        local r = Rand()
        region = r < REGION_CHANCE[1] and 0 or (r < REGION_CHANCE[1] + REGION_CHANCE[2] and 1 or 2)
    end
    local lang = WeightedPick(REGIONS[region + 1], {"en", "id", "ph"})
    local ragers = 0
    local silents = 0
    local dries = 0
    for k in pairs(voices) do
        local s = voices[__TS__Number(k)].style
        if s == "rager" then
            ragers = ragers + 1
        elseif s == "silent" then
            silents = silents + 1
        elseif s == "dry" then
            dries = dries + 1
        end
    end
    local persona = PersonaOf(pid)
    local style = "normal"
    if persona == "hothead" and ragers == 0 and Rand() < 0.6 then
        style = "rager"
    elseif persona == "guardian" and silents == 0 and Rand() < 0.35 then
        style = "silent"
    else
        local r = Rand()
        if silents == 0 and r < 0.12 then
            style = "silent"
        elseif ragers == 0 and r < 0.27 then
            style = "rager"
        elseif dries < 2 and r < 0.55 then
            style = "dry"
        end
    end
    local v = {lang = lang, style = style}
    voices[pid] = v
    if Utils.DebugMode then
        print((((((("VOICE team=" .. tostring(GetTeam())) .. " hero=") .. __TS__StringReplace(
            GetSelectedHeroName(pid) or "",
            "npc_dota_hero_",
            ""
        )) .. " lang=") .. lang) .. " style=") .. style)
    end
    return v
end
function Talkative(pid, unit)
    local s = VoiceOf(pid).style
    return TALKATIVE[Persona.Get(unit)] * (s == "rager" and 1.4 or (s == "silent" and 0.05 or Text.STYLE_RATE[s]))
end
function PickSpeaker(exclude, prefer, forHumans)
    if forHumans == nil then
        forHumans = false
    end
    local bots = OurBots()
    local total = 0
    local ids = {}
    local weights = {}
    for k in pairs(bots) do
        do
            local __continue50
            repeat
                local pid = __TS__Number(k)
                if pid == exclude or forHumans and muted[pid] then
                    __continue50 = true
                    break
                end
                local w = Talkative(pid, bots[pid])
                if prefer ~= nil and prefer(pid) then
                    w = w * 3
                end
                ids[#ids + 1] = pid
                weights[#weights + 1] = w
                total = total + w
                __continue50 = true
            until true
            if not __continue50 then
                break
            end
        end
    end
    if #ids == 0 then
        return -1
    end
    local roll = Rand() * total
    do
        local i = 0
        while i < #ids do
            if roll < weights[i + 1] then
                return ids[i + 1]
            end
            roll = roll - weights[i + 1]
            i = i + 1
        end
    end
    return ids[#ids]
end
function Vars(speaker, target, n, ally, extra)
    local minute = math.max(
        0,
        math.floor(DotaTime() / 60)
    )
    local v = {
        me = NickOf(speaker),
        mk = Kda(speaker),
        lvl = tostring(GetHeroLevel(speaker)),
        min = tostring(minute)
    }
    if n ~= nil then
        v.n = tostring(n)
    end
    local ours = TeamKills(GetTeam())
    local theirs = TeamKills(GetOpposingTeam())
    v.score = (tostring(ours) .. "-") .. tostring(theirs)
    if ours - theirs >= KILL_GAP_VAR then
        v.up = tostring(ours - theirs)
    end
    if theirs - ours >= KILL_GAP_VAR then
        v.down = tostring(theirs - ours)
    end
    local u = OurBots()[speaker]
    if u ~= nil and minute >= 5 and u:GetLastHits() >= BRAG_PER_MIN * minute then
        v.lh = tostring(u:GetLastHits())
        v.dn = tostring(u:GetDenies())
    end
    if extra ~= nil then
        for k in pairs(extra) do
            v[k] = extra[k]
        end
    end
    local allies = {}
    for ____, pid in ipairs(GetTeamPlayers(GetTeam())) do
        if pid ~= speaker then
            allies[#allies + 1] = pid
        end
    end
    if ally ~= nil and ally >= 0 then
        v.ally = NickOf(ally)
    elseif #allies > 0 then
        v.ally = NickOf(allies[math.min(
            #allies - 1,
            math.floor(Rand() * #allies)
        ) + 1])
    end
    if target >= 0 then
        v.t = NickOf(target)
        v.tk = Kda(target)
        v.d = tostring(GetHeroDeaths(target))
        v.tlvl = tostring(GetHeroLevel(target))
        local h = humans[target]
        if h ~= nil and h.quote ~= nil then
            v.q = h.quote
        end
    end
    return v
end
function HeroLines(kind, speaker, target)
    if kind == "hero_taunt" and target >= 0 then
        return HERO_TARGET[HeroKey(target)] or ({})
    end
    if kind == "hero_self" then
        return HERO_SELF[HeroKey(speaker)] or ({})
    end
    return {}
end
function HeroKey(pid)
    return __TS__StringReplace(
        GetSelectedHeroName(pid) or "",
        "npc_dota_hero_",
        ""
    )
end
function Pool(kind, persona, harshOnly, hero)
    if hero == nil then
        hero = {}
    end
    local set = LINES[kind]
    local harsh = Level() >= 3 and set.harsh ~= nil and set.harsh or ({})
    local extra = Custom()[kind] or ({})
    if harshOnly and #harsh + #extra > 0 then
        local ____array_1 = __TS__SparseArrayNew(unpack(harsh))
        __TS__SparseArrayPush(
            ____array_1,
            unpack(extra)
        )
        return {__TS__SparseArraySpread(____array_1)}
    end
    local own = set.persona ~= nil and (set.persona[persona] or ({})) or ({})
    local ____array_2 = __TS__SparseArrayNew(unpack(set.mild))
    __TS__SparseArrayPush(
        ____array_2,
        unpack(harsh)
    )
    __TS__SparseArrayPush(
        ____array_2,
        unpack(own)
    )
    __TS__SparseArrayPush(
        ____array_2,
        unpack(own)
    )
    __TS__SparseArrayPush(
        ____array_2,
        unpack(extra)
    )
    __TS__SparseArrayPush(
        ____array_2,
        unpack(hero)
    )
    __TS__SparseArrayPush(
        ____array_2,
        unpack(hero)
    )
    __TS__SparseArrayPush(
        ____array_2,
        unpack(hero)
    )
    return {__TS__SparseArraySpread(____array_2)}
end
function TeamBudget(now)
    sentTimes = __TS__ArrayFilter(
        sentTimes,
        function(____, t) return now - t < 60 end
    )
    return #sentTimes < TEAM_PER_MIN
end
function Say(speaker, kind, target, extraDelay, n, ally, extra)
    if extraDelay == nil then
        extraDelay = 0
    end
    if speaker < 0 then
        return false
    end
    local now = DotaTime()
    if now - (lastSpoke[speaker] or -999) < BOT_GAP or not TeamBudget(now) then
        return false
    end
    local voice = VoiceOf(speaker)
    local always = kind == "muted" or kind == "muted_same"
    if not always and Rand() >= RateOf(kind) then
        return false
    end
    if voice.style == "silent" and __TS__ArrayIndexOf(Text.SILENT_KINDS, kind) < 0 then
        return false
    end
    if not always and Rand() >= Text.STYLE_RATE[voice.style] and voice.style ~= "silent" then
        return false
    end
    if muted[speaker] and (__TS__StringSubstring(kind, 0, 6) == "reply_" or kind == "pile_on" or kind == "throwback") then
        return false
    end
    local persona = PersonaOf(speaker)
    local tilted = Tilted(speaker)
    local h = target >= 0 and humans[target] or nil
    local harshOnly = Level() >= 3 and (tilted or h ~= nil and h.heat >= 3) and Rand() < 0.6
    local vars = Vars(
        speaker,
        target,
        n,
        ally,
        extra
    )
    local hero = HeroLines(kind, speaker, target)
    local line = Text.Choose(
        Text.VoicePool(
            Pool(kind, persona, harshOnly, hero),
            voice
        ),
        recent,
        vars,
        Rand
    ) or Text.Choose(
        Text.VoicePool(
            Pool(kind, persona, false, hero),
            voice
        ),
        recent,
        vars,
        Rand
    )
    if line == nil then
        return false
    end
    recent[#recent + 1] = line
    if #recent > RECENT_MAX then
        recent = __TS__ArraySlice(recent, #recent - RECENT_MAX)
    end
    local rager = voice.style == "rager"
    local ____rager_3
    if rager then
        ____rager_3 = Rand() < (tilted and 0.6 or 0.35)
    else
        ____rager_3 = (tilted or persona == "hothead") and Rand() < (tilted and 0.45 or 0.15)
    end
    local caps = ____rager_3
    local fast = (tilted or rager) and 0.6 or 1
    local parts = Text.Bursts(Text.Fill(line, vars))
    if #parts > 0 and __TS__ArrayIndexOf(NO_LAUGH, kind) < 0 and Text.LangOf(line) == "en" then
        local last = #parts - 1
        if voice.lang == "id" and Rand() < 0.15 then
            local ____parts_4, ____temp_5 = parts, last + 1
            ____parts_4[____temp_5] = ____parts_4[____temp_5] .. (Rand() < 0.5 and " wkwk" or " wkwkwk")
        elseif voice.lang == "ph" and Rand() < 0.12 then
            local ____parts_6, ____temp_7 = parts, last + 1
            ____parts_6[____temp_7] = ____parts_6[____temp_7] .. (Rand() < 0.5 and " haha" or " HAHAHA")
        end
    end
    if rager and #parts > 0 and Rand() < 0.3 then
        local last = parts[#parts]
        local ____end = __TS__StringSubstring(last, #last - 1)
        if ____end ~= "?" and ____end ~= "!" then
            parts[#parts] = last .. "!!!"
        end
    end
    local due = now + extraDelay
    local q = queues[speaker] or ({})
    do
        local i = 0
        while i < #parts do
            local typo = Text.Typo(parts[i + 1], kind == "spam" and 0 or (voice.style == "dry" and 0.03 or 0.07), Rand)
            local text = caps and string.upper(typo.text) or typo.text
            if kind == "spam" then
                due = due + (i == 0 and 0.4 + Rand() * 0.8 or 0.35 + Rand() * 0.35)
            else
                due = due + (i == 0 and Text.TypingTime(text, Rand) * fast or (0.3 + #text * 0.09) * fast)
            end
            q[#q + 1] = {
                due = due,
                made = now,
                text = text,
                kind = kind,
                to = target
            }
            if typo.fix ~= nil and Rand() < 0.6 then
                due = due + (0.7 + Rand() * 0.9)
                q[#q + 1] = {
                    due = due,
                    made = now,
                    text = caps and string.upper(typo.fix) or typo.fix,
                    kind = kind,
                    to = target
                }
            end
            i = i + 1
        end
    end
    queues[speaker] = q
    lastSpoke[speaker] = due
    if __TS__StringSubstring(kind, 0, 6) == "reply_" or kind == "pile_on" then
        if h ~= nil then
            h.lastReply = now
        end
    end
    return true
end
function IsFeeder(pid)
    local d = GetHeroDeaths(pid)
    return d >= 6 and d >= 2 * GetHeroKills(pid) + 3
end
function FlameTeam(bot, killer)
    local mates = {}
    local ours = OurBots()
    for k in pairs(ours) do
        local pid = __TS__Number(k)
        if pid ~= bot then
            mates[#mates + 1] = pid
        end
    end
    local ally = #mates > 0 and mates[math.min(
        #mates - 1,
        math.floor(Rand() * #mates)
    ) + 1] or -1
    if not Say(
        bot,
        "flame_team",
        killer,
        0,
        nil,
        ally
    ) or ally < 0 then
        return
    end
    if Rand() >= 0.4 or not Say(
        ally,
        "banter_back",
        bot,
        2 + Rand() * 2
    ) then
        return
    end
    if Rand() < 0.3 then
        local third = PickSpeaker(
            bot,
            function(pid) return pid ~= ally end
        )
        if third >= 0 and third ~= ally then
            Say(
                third,
                "banter_pile",
                -1,
                5 + Rand() * 2
            )
        end
    end
end
function Swing(now)
    local s = Side()
    if s == "even" then
        return
    end
    local before = side
    side = s
    if before == nil or before == s or now - lastSwing < SWING_GAP then
        return
    end
    lastSwing = now
    if s == "ahead" then
        Say(
            PickSpeaker(-1),
            "comeback",
            -1,
            1 + Rand() * 2
        )
    else
        Say(
            PickSpeaker(
                -1,
                function(pid) return Tilted(pid) or PersonaOf(pid) == "hothead" end
            ),
            "throw",
            -1,
            1 + Rand() * 2
        )
    end
end
function TowerLines(now)
    local first = towerAlive == nil
    local alive = towerAlive or ({})
    local fell
    for ____, team in ipairs({
        GetTeam(),
        GetOpposingTeam()
    }) do
        do
            local i = 0
            while i <= 10 do
                local t = GetTower(team, i)
                local up = t ~= nil and t ~= nil and t:IsAlive()
                local key = (tostring(team) .. ":") .. tostring(i)
                if not first and alive[key] == true and not up then
                    fell = {
                        ours = team == GetTeam(),
                        i = i
                    }
                end
                alive[key] = up
                i = i + 1
            end
        end
    end
    towerAlive = alive
    if fell == nil or now - lastTowerLine < TOWER_GAP or Rand() >= 0.6 then
        return
    end
    local extra = {lane = LANES[fell.i + 1]}
    local speaker = fell.ours and PickSpeaker(
        -1,
        function(pid) return Tilted(pid) or PersonaOf(pid) == "hothead" end
    ) or PickSpeaker(-1)
    if Say(
        speaker,
        fell.ours and "tower_lost" or "tower_taken",
        -1,
        1 + Rand() * 2,
        TIERS[fell.i + 1],
        nil,
        extra
    ) then
        lastTowerLine = now
    end
end
Customize = require(GetScriptDirectory().."/Customize/general")
local UPDATE_PERIOD = 0.5
BOT_GAP = 3
TEAM_PER_MIN = 5
CHAT_RATE = 0.2
CHAT_REPLY_RATE = 0.5
RATE_BOOST = {
    first_blood = 4,
    multi_kill = 4,
    shutdown = 4,
    throwback = 4,
    comeback = 4,
    laning_brag = 4,
    aegis = 3,
    death_smurf = 3,
    throw = 3,
    kill_underdog = 3,
    revenge = 2.5,
    fight_won_behind = 2.5,
    banter_back = 3,
    banter_pile = 3,
    game_start = 5,
    wrong_chat = 5,
    our_ancient_low = 5,
    their_ancient_low = 5,
    tower_taken = 1.5,
    tower_lost = 1.5,
    kill_behind = 1.5,
    afk_excuse = 2
}
local MULTI_WINDOW = 18
local SHUTDOWN_STREAK = 3
local UNDERDOG_LEVELS = 3
TOWER_GAP = 90
SWING_GAP = 300
local BRAG_TIME = 600
BRAG_PER_MIN = 4.5
KILL_GAP_VAR = 5
local REPLY_GAP = 4
local FIGHT_WINDOW = 12
local FIGHT_GAP = 30
local TEAM_LINE_GAP = 300
local HEAT_DECAY = 120
local QUOTE_MAX = 32
RECENT_MAX = 40
local SAME_SPOT = 900
local STALE = 25
local SPAM_COUNT = 6
local SPAM_HEAT = 8
local AFK_GAP = 600
local SMURF_GAP = 300
local FEEDER_GAP = 240
local CREEP_GAP = 60
REGIONS = {{en = 1, id = 3, ph = 0.3}, {en = 1, id = 0.3, ph = 3}, {en = 2, id = 1, ph = 1}}
REGION_CHANCE = {0.4, 0.3, 0.3}
--- Chance a persona taunts after a kill.
local KILL_TALK = {
    hothead = 0.7,
    bully = 0.6,
    playmaker = 0.5,
    greedy = 0.3,
    guardian = 0.15
}
TALKATIVE = {
    hothead = 1,
    bully = 0.9,
    playmaker = 0.7,
    greedy = 0.5,
    guardian = 0.3
}
--- Chance of replying, by intent.
local REPLY_CHANCE = {
    qmark = 0.6,
    report = 0.85,
    bot = 0.95,
    mom = 0.9,
    ez = 0.95,
    insult = 0.9,
    challenge = 0.85,
    excuse = 0.7,
    chill = 0.7,
    ["end"] = 0.75,
    gg = 0.7,
    compliment = 0.55,
    laugh = 0.45,
    greet = 0.6,
    question = 0.6,
    unknown = 0.3
}
local PILE_ON = {
    "insult",
    "ez",
    "bot",
    "report",
    "mom"
}
humans = {}
queues = {}
lastSpoke = {}
local killerOf = {}
local counts = {}
sentTimes = {}
recent = {}
local enemyDeaths = {}
local ourDeaths = {}
local lastUpdate = -999
local lastFightTalk = -999
local lastTeamLine = -999
local teamMood = "even"
local started = false
local ancientOurs = false
local ancientTheirs = false
local callbackInstalled = false
voices = {}
region = -1
local killsOn = {}
local deathsTo = {}
local deathSpots = {}
local fbVictim = -1
local lastSmurf = {}
local lastAfk = {}
local lastFeeder = {}
local lastCreepDeath = -999
muted = {}
local muteDone = false
local wrongChatAt = -1
local lastFlush = {}
local streak = {}
local endedStreak = {}
local killTimes = {}
lastTowerLine = -999
lastSwing = -999
local hadAegis = {}
local bragDone = false
local function HumanOf(pid)
    local h = humans[pid]
    if h == nil then
        h = {
            heat = 0,
            quote = nil,
            lastMsg = -999,
            lastReply = -999,
            lastBot = -1,
            greeted = false,
            msgTimes = {}
        }
        humans[pid] = h
    end
    return h
end
NO_LAUGH = {
    "spam",
    "death_tilt",
    "death_calm",
    "death_again",
    "afk_excuse",
    "muted",
    "muted_same",
    "wrong_chat",
    "our_ancient_low",
    "desperate",
    "fight_lost",
    "throw",
    "tower_lost",
    "laning_brag"
}
--- Remembers where `victim` died (at the killing bot's spot) and returns true when it died near there before.
local function SameSpot(victim, at)
    if at == nil then
        return false
    end
    local loc = at:GetLocation()
    local spots = deathSpots[victim] or ({})
    local same = false
    for ____, s in ipairs(spots) do
        if (s.x - loc.x) * (s.x - loc.x) + (s.y - loc.y) * (s.y - loc.y) <= SAME_SPOT * SAME_SPOT then
            same = true
        end
    end
    spots[#spots + 1] = {x = loc.x, y = loc.y}
    deathSpots[victim] = spots
    return same
end
--- Chance a bot spams a burst instead of a normal line, by style (dry and silent bots never spam).
local function SpamChance(pid)
    local s = VoiceOf(pid).style
    return s == "rager" and 0.3 or (s == "normal" and 0.12 or 0)
end
--- Another bot (not dry or silent) laughs at what just happened, with chance `p`.
local function SpamAlong(exclude, target, p)
    if Rand() >= p then
        return
    end
    local pid = PickSpeaker(
        exclude,
        function(other) return VoiceOf(other).style == "rager" end
    )
    if pid >= 0 and SpamChance(pid) > 0 then
        Say(
            pid,
            "spam",
            target,
            1 + Rand() * 1.5
        )
    end
end
local function OnKill(bot, victim, firstBlood)
    local key = (tostring(bot) .. ":") .. tostring(victim)
    local n = (killsOn[key] or 0) + 1
    killsOn[key] = n
    local b = OurBots()[bot]
    local sameSpot = SameSpot(victim, b)
    if firstBlood then
        fbVictim = victim
    end
    local now = DotaTime()
    local times = __TS__ArrayFilter(
        killTimes[bot] or ({}),
        function(____, t) return now - t <= MULTI_WINDOW end
    )
    times[#times + 1] = now
    killTimes[bot] = times
    if Level() < 2 then
        return
    end
    local persona = PersonaOf(bot)
    local p = KILL_TALK[persona] + (teamMood == "cocky" and 0.15 or 0)
    local kind = "kill"
    local count = n
    local h = humans[victim]
    local ended = endedStreak[victim] or 0
    if firstBlood then
        kind = "first_blood"
        p = 0.8
    elseif #times >= 3 then
        kind = "multi_kill"
        count = #times
        p = 0.9
    elseif ended >= SHUTDOWN_STREAK and Rand() < 0.8 then
        kind = "shutdown"
        count = ended
        p = 0.85
    elseif GetHeroLevel(victim) - GetHeroLevel(bot) >= UNDERDOG_LEVELS and Rand() < 0.6 then
        kind = "kill_underdog"
        p = math.max(p, 0.7)
    elseif h ~= nil and h.quote ~= nil and not muted[bot] and Rand() < 0.7 then
        kind = "throwback"
        p = 0.95
    elseif killerOf[bot] == victim or b ~= nil and Mood.Info(b).grudge == victim then
        kind = "revenge"
        p = 0.85
    elseif sameSpot and Rand() < 0.5 then
        kind = "same_spot"
        p = math.max(p, 0.6)
    elseif n >= 3 and Rand() < 0.55 then
        kind = "kill_again"
        p = math.max(p, 0.65)
    elseif victim == fbVictim and Rand() < 0.3 then
        kind = "remember_fb"
    elseif IsFeeder(victim) and DotaTime() - (lastFeeder[victim] or -999) >= FEEDER_GAP and Rand() < 0.45 then
        kind = "feeder"
        p = math.max(p, 0.6)
        lastFeeder[victim] = DotaTime()
    elseif GetHeroKills(bot) >= 5 and GetHeroDeaths(bot) <= 2 and Rand() < 0.35 then
        kind = "streak"
    elseif HERO_TARGET[HeroKey(victim)] ~= nil and Rand() < 0.25 then
        kind = "hero_taunt"
    elseif HERO_SELF[HeroKey(bot)] ~= nil and Rand() < 0.15 then
        kind = "hero_self"
    end
    if kind == "kill" and Side() == "behind" and Rand() < 0.75 then
        kind = "kill_behind"
    end
    if kind == "kill" and Rand() < SpamChance(bot) then
        kind = "spam"
        p = 1
    end
    if Rand() < p and Say(
        bot,
        kind,
        victim,
        0,
        count
    ) then
        if kind == "throwback" and h ~= nil then
            h.quote = nil
        end
        local funny = kind == "throwback" or kind == "same_spot" or kind == "kill_again" or kind == "first_blood" or kind == "feeder" or kind == "hero_taunt" or kind == "multi_kill" or kind == "shutdown"
        SpamAlong(bot, victim, funny and 0.3 or 0.08)
    end
end
local function OnDeath(bot, killer)
    local now = DotaTime()
    local persona = PersonaOf(bot)
    local tilted = Tilted(bot)
    local n = 0
    if killer >= 0 then
        local key = (tostring(bot) .. ":") .. tostring(killer)
        n = (deathsTo[key] or 0) + 1
        deathsTo[key] = n
        local kills = GetHeroKills(killer)
        if kills >= 8 and kills >= 3 * math.max(
            1,
            GetHeroDeaths(killer)
        ) and now - (lastSmurf[killer] or -999) >= SMURF_GAP and Rand() < 0.4 then
            lastSmurf[killer] = now
            if Say(bot, "death_smurf", killer) then
                return
            end
        end
        if n >= 3 and Rand() < 0.5 and Say(
            bot,
            "death_again",
            killer,
            0,
            n
        ) then
            return
        end
    end
    if now - (lastAfk[bot] or -999) >= AFK_GAP and Rand() < 0.06 then
        lastAfk[bot] = now
        if Say(
            bot,
            "afk_excuse",
            -1,
            1 + Rand() * 3
        ) then
            return
        end
    end
    if tilted or persona == "hothead" then
        if Rand() < 0.55 then
            if Rand() < 0.4 then
                FlameTeam(bot, killer)
            else
                Say(bot, "death_tilt", killer)
            end
        end
    elseif persona == "guardian" then
        if Rand() < 0.25 then
            Say(bot, "death_calm", killer)
        end
    elseif Rand() < 0.25 then
        Say(bot, "death_tilt", killer)
    end
end
--- An enemy hero died to creeps, a tower or neutrals: someone on our team points and laughs.
local function OnCreepDeath(victim, now)
    if Level() < 2 or now - lastCreepDeath < CREEP_GAP or Rand() >= 0.35 then
        return
    end
    local pid = PickSpeaker(-1)
    if pid < 0 then
        return
    end
    lastCreepDeath = now
    Say(
        pid,
        Rand() < SpamChance(pid) and "spam" or "died_to_creeps",
        victim,
        1 + Rand() * 2
    )
end
local function Scan(now)
    local ours = GetTeamPlayers(GetTeam())
    local theirs = GetTeamPlayers(GetOpposingTeam())
    local ourScorers = {}
    local theirScorers = {}
    local ourDied = {}
    local theirDied = {}
    local ourKills = 0
    local theirKills = 0
    local function track(pid, scorers, died)
        local k = GetHeroKills(pid)
        local d = GetHeroDeaths(pid)
        local c = counts[pid]
        if c ~= nil then
            if k > c.kills then
                scorers[#scorers + 1] = pid
                streak[pid] = (streak[pid] or 0) + (k - c.kills)
            end
            if d > c.deaths then
                died[#died + 1] = pid
                endedStreak[pid] = streak[pid] or 0
                streak[pid] = 0
            end
        end
        counts[pid] = {kills = k, deaths = d}
        return k
    end
    for ____, pid in ipairs(ours) do
        ourKills = ourKills + track(pid, ourScorers, ourDied)
    end
    for ____, pid in ipairs(theirs) do
        theirKills = theirKills + track(pid, theirScorers, theirDied)
    end
    for ____, victim in ipairs(theirDied) do
        enemyDeaths[#enemyDeaths + 1] = now
        local killer = #ourScorers > 0 and ourScorers[1] or -1
        if killer >= 0 then
            HumanOf(victim).lastBot = killer
            if IsPlayerBot(killer) then
                OnKill(killer, victim, ourKills == 1 and theirKills == 0)
            end
        elseif not IsPlayerBot(victim) or Utils.DebugMode then
            OnCreepDeath(victim, now)
        end
    end
    for ____, victim in ipairs(ourDied) do
        ourDeaths[#ourDeaths + 1] = now
        local killer = #theirScorers > 0 and theirScorers[1] or -1
        killerOf[victim] = killer
        if killer >= 0 then
            HumanOf(killer).lastBot = victim
        end
        if IsPlayerBot(victim) then
            OnDeath(victim, killer)
        end
    end
end
local function Fights(now)
    enemyDeaths = __TS__ArrayFilter(
        enemyDeaths,
        function(____, t) return now - t <= FIGHT_WINDOW end
    )
    ourDeaths = __TS__ArrayFilter(
        ourDeaths,
        function(____, t) return now - t <= FIGHT_WINDOW end
    )
    if now - lastFightTalk < FIGHT_GAP then
        return
    end
    if #enemyDeaths >= 3 and #ourDeaths <= 1 then
        local speaker = PickSpeaker(-1)
        local won = Side() == "behind" and "fight_won_behind" or "fight_won"
        if Say(
            speaker,
            won == "fight_won" and Rand() < SpamChance(speaker) * 1.5 and "spam" or won,
            -1
        ) then
            lastFightTalk = now
            SpamAlong(speaker, -1, 0.3)
        end
    elseif #ourDeaths >= 3 and #enemyDeaths <= 1 then
        if Say(
            PickSpeaker(
                -1,
                function(pid) return Tilted(pid) or PersonaOf(pid) == "hothead" end
            ),
            "fight_lost",
            -1
        ) then
            lastFightTalk = now
        end
    end
end
local function TeamLines(now)
    local bots = OurBots()
    local any
    for k in pairs(bots) do
        any = bots[__TS__Number(k)]
        break
    end
    if any == nil then
        return
    end
    local next = Mood.Info(any).team
    if next ~= teamMood then
        teamMood = next
        if next ~= "even" and now - lastTeamLine >= TEAM_LINE_GAP then
            local speaker = next == "desperate" and PickSpeaker(
                -1,
                function(pid) return PersonaOf(pid) == "hothead" end
            ) or PickSpeaker(-1)
            if Say(speaker, next, -1) then
                lastTeamLine = now
            end
        end
    end
    local function ancient(team)
        local a = GetAncient(team)
        return a ~= nil and a ~= nil and a:GetHealth() / math.max(
            1,
            a:GetMaxHealth()
        ) or 1
    end
    if not ancientOurs and ancient(GetTeam()) < 0.25 then
        ancientOurs = true
        Say(
            PickSpeaker(-1),
            "our_ancient_low",
            -1
        )
    end
    if not ancientTheirs and ancient(GetOpposingTeam()) < 0.25 then
        ancientTheirs = true
        Say(
            PickSpeaker(-1),
            "their_ancient_low",
            -1
        )
    end
    Swing(now)
    TowerLines(now)
    for k in pairs(bots) do
        local pid = __TS__Number(k)
        local has = bots[pid]:IsAlive() and bots[pid]:FindItemSlot("item_aegis") >= 0
        if has and not hadAegis[pid] then
            Say(
                pid,
                "aegis",
                -1,
                1 + Rand() * 2
            )
        end
        hadAegis[pid] = has
    end
    if not bragDone and now >= BRAG_TIME then
        bragDone = true
        local best = -1
        local most = -1
        for k in pairs(bots) do
            local lh = bots[__TS__Number(k)]:GetLastHits()
            if lh > most then
                most = lh
                best = __TS__Number(k)
            end
        end
        if best >= 0 and Rand() < 0.6 then
            Say(best, "laning_brag", -1)
        end
    end
end
LANES = {
    "top",
    "top",
    "top",
    "mid",
    "mid",
    "mid",
    "bot",
    "bot",
    "bot",
    "base",
    "base"
}
TIERS = {
    1,
    2,
    3,
    1,
    2,
    3,
    1,
    2,
    3,
    4,
    4
}
local function ReplyKind(intent)
    if intent == "gg" or intent == "end" then
        local bots = OurBots()
        local lead = 0
        for k in pairs(bots) do
            lead = Mood.Info(bots[__TS__Number(k)]).lead
            break
        end
        return (("reply_" .. intent) .. "_") .. (lead >= 0 and "ahead" or "behind")
    end
    return "reply_" .. intent
end
local function OnChat(c)
    local pid = c.player_id
    if Utils.DebugMode then
        print((((((((((((("CHATIN team=" .. tostring(GetTeam())) .. " t=") .. tostring(math.floor(DotaTime()))) .. " pid=") .. tostring(pid)) .. " bot=") .. tostring(IsPlayerBot(pid))) .. " ally=") .. tostring(IsTeamPlayer(pid))) .. " teamonly=") .. tostring(c.team_only)) .. " text=") .. c.string)
    end
    if pid == nil or c.team_only or IsTeamPlayer(pid) then
        return
    end
    if IsPlayerBot(pid) and not Utils.DebugMode then
        return
    end
    local now = DotaTime()
    local text = c.string or ""
    local intent = Text.Classify(text)
    local h = HumanOf(pid)
    h.heat = math.max(
        0,
        h.heat - math.floor((now - h.lastMsg) / HEAT_DECAY)
    )
    h.lastMsg = now
    if __TS__ArrayIndexOf(Text.TRASH_INTENTS, intent) >= 0 then
        h.heat = h.heat + (intent == "ez" and 2 or 1)
        if intent ~= "qmark" and #text <= QUOTE_MAX then
            h.quote = string.lower(text)
        end
    elseif intent == "compliment" or intent == "laugh" or intent == "greet" then
        h.heat = math.max(0, h.heat - 1)
    end
    h.msgTimes = __TS__ArrayFilter(
        h.msgTimes,
        function(____, t) return now - t < 60 end
    )
    local ____h_msgTimes_8 = h.msgTimes
    ____h_msgTimes_8[#____h_msgTimes_8 + 1] = now
    if intent == "greet" then
        if h.greeted then
            return
        end
        h.greeted = true
    end
    if not muteDone and (#h.msgTimes >= SPAM_COUNT or h.heat >= SPAM_HEAT) then
        local muter = PickSpeaker(
            -1,
            function(pid) return VoiceOf(pid).style == "dry" or VoiceOf(pid).style == "normal" end,
            true
        )
        if muter >= 0 and VoiceOf(muter).style ~= "rager" and Say(
            muter,
            "muted",
            -1,
            1 + Rand() * 2
        ) then
            muteDone = true
            muted[muter] = true
            if Rand() < 0.35 then
                local second = PickSpeaker(muter, nil, true)
                if second >= 0 and VoiceOf(second).style ~= "rager" and Say(
                    second,
                    "muted_same",
                    -1,
                    3 + Rand() * 2
                ) then
                    muted[second] = true
                end
            end
            return
        end
    end
    if now - h.lastReply < REPLY_GAP then
        return
    end
    local bots = OurBots()
    local ids = {}
    local nicks = {}
    for k in pairs(bots) do
        ids[#ids + 1] = __TS__Number(k)
        nicks[#nicks + 1] = NickOf(__TS__Number(k))
    end
    if #ids == 0 then
        return
    end
    local named = Text.FindAddressed(text, nicks)
    if named >= 0 and muted[ids[named + 1]] then
        return
    end
    local lang = Text.LangOf(text)
    local speaker = named >= 0 and ids[named + 1] or (bots[h.lastBot] ~= nil and not muted[h.lastBot] and h.lastBot or PickSpeaker(
        -1,
        lang ~= "en" and (function(pid) return VoiceOf(pid).lang == lang end) or nil,
        true
    ))
    if speaker < 0 then
        return
    end
    local persona = PersonaOf(speaker)
    local p = REPLY_CHANCE[intent] * (persona == "guardian" and 0.6 or (persona == "hothead" and 1.2 or 1))
    if named >= 0 then
        p = math.max(p, 0.85)
    end
    if Rand() >= p then
        return
    end
    if not Say(
        speaker,
        ReplyKind(intent),
        pid
    ) then
        return
    end
    if __TS__ArrayIndexOf(PILE_ON, intent) >= 0 and Level() >= 2 then
        local r = Rand()
        if r < 0.15 then
            Say(
                PickSpeaker(speaker, nil, true),
                "pile_on",
                pid,
                2.5
            )
        elseif r < 0.25 then
            local other = PickSpeaker(speaker, nil, true)
            if other >= 0 and SpamChance(other) > 0 then
                Say(
                    other,
                    "spam",
                    pid,
                    2 + Rand() * 1.5
                )
            end
        end
    end
end
local function Update()
    local now = DotaTime()
    if now - lastUpdate < UPDATE_PERIOD then
        return
    end
    lastUpdate = now
    if not started and now >= 0 then
        started = true
        if Rand() < 0.35 then
            Say(
                PickSpeaker(-1),
                "game_start",
                -1,
                Rand() * 4
            )
        end
        wrongChatAt = Rand() < 0.5 and 360 + Rand() * 1440 or -1
    end
    if wrongChatAt > 0 and now >= wrongChatAt then
        local enemies = GetTeamPlayers(GetOpposingTeam())
        local target = #enemies > 0 and enemies[math.min(
            #enemies - 1,
            math.floor(Rand() * #enemies)
        ) + 1] or -1
        if Say(
            PickSpeaker(-1),
            "wrong_chat",
            target
        ) then
            wrongChatAt = -1
        else
            wrongChatAt = now + 30
        end
    end
    Scan(now)
    Fights(now)
    TeamLines(now)
end
local function Flush(bot)
    local pid = bot:GetPlayerID()
    local q = queues[pid]
    local now = DotaTime()
    local dt = math.max(
        0,
        math.min(2, now - (lastFlush[pid] or now))
    )
    lastFlush[pid] = now
    if q == nil or #q == 0 then
        return
    end
    while #q > 0 and now - q[1].made > STALE do
        table.remove(q, 1)
    end
    if #q > 0 and bot:IsAlive() and bot:WasRecentlyDamagedByAnyHero(2.5) and #q[1].text > 3 then
        for ____, m in ipairs(q) do
            m.due = m.due + dt
        end
        if q[1].due < now + 1 then
            q[1].due = now + 1
        end
        return
    end
    while #q > 0 and q[1].due <= now do
        local m = table.remove(q, 1)
        bot:ActionImmediate_Chat(m.text, true)
        sentTimes[#sentTimes + 1] = now
        if Utils.DebugMode then
            local to = m.to >= 0 and __TS__StringReplace(
                GetSelectedHeroName(m.to) or "",
                "npc_dota_hero_",
                ""
            ) or "-"
            print((((((((((("TALK team=" .. tostring(GetTeam())) .. " hero=") .. __TS__StringReplace(
                bot:GetUnitName(),
                "npc_dota_hero_",
                ""
            )) .. " t=") .. tostring(math.floor(now))) .. " kind=") .. m.kind) .. " to=") .. to) .. " text=") .. m.text)
        end
    end
end
--- Called from each bot's courier think (every 0.5 s, alive or dead). Returns true (SafeCall reads nil as an error).
function ____exports.Tick(bot)
    if Level() <= 0 or not bot:IsHero() or bot:IsIllusion() then
        return true
    end
    if not callbackInstalled then
        callbackInstalled = true
        InstallChatCallback(function(c) return OnChat(c) end)
    end
    Update()
    Flush(bot)
    return true
end
return ____exports
