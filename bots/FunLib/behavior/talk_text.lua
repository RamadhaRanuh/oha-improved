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

local __TS__StringSplit
do
    local sub = string.sub
    local find = string.find
    function __TS__StringSplit(source, separator, limit)
        if limit == nil then
            limit = 4294967295
        end
        if limit == 0 then
            return {}
        end
        local result = {}
        local resultIndex = 1
        if separator == nil or separator == "" then
            for i = 1, #source do
                result[resultIndex] = sub(source, i, i)
                resultIndex = resultIndex + 1
            end
        else
            local currentPos = 1
            while resultIndex <= limit do
                local startPos, endPos = find(source, separator, currentPos, true)
                if not startPos then
                    break
                end
                result[resultIndex] = sub(source, currentPos, startPos - 1)
                resultIndex = resultIndex + 1
                currentPos = endPos + 1
            end
            if resultIndex <= limit then
                result[resultIndex] = sub(source, currentPos)
            end
        end
        return result
    end
end

local function __TS__StringCharCodeAt(self, index)
    if index ~= index then
        index = 0
    end
    if index < 0 then
        return 0 / 0
    end
    return string.byte(self, index + 1) or 0 / 0
end
-- End of Lua Library inline imports
local ____exports = {}
--- Intents that count as trash talk from a human: they raise heat and can be quoted back later.
____exports.TRASH_INTENTS = {
    "qmark",
    "report",
    "bot",
    "mom",
    "ez",
    "insult",
    "challenge"
}
local function IsAlnum(c)
    local b = string.byte(c, 1) or 0 / 0
    return b >= 48 and b <= 57 or b >= 97 and b <= 122
end
--- Lowercase words of a message; anything that is not a letter or digit splits words.
function ____exports.Words(msg)
    local text = string.lower(msg)
    local out = {}
    local cur = ""
    do
        local i = 0
        while i < #text do
            local c = __TS__StringSubstring(text, i, i + 1)
            if IsAlnum(c) then
                cur = cur .. c
            elseif #cur > 0 then
                out[#out + 1] = cur
                cur = ""
            end
            i = i + 1
        end
    end
    if #cur > 0 then
        out[#out + 1] = cur
    end
    return out
end
local function Trim(s)
    local a = 0
    local b = #s
    while a < b and __TS__StringSubstring(s, a, a + 1) == " " do
        a = a + 1
    end
    while b > a and __TS__StringSubstring(s, b - 1, b) == " " do
        b = b - 1
    end
    return __TS__StringSubstring(s, a, b)
end
--- "ez", "ezz", "ezzzz", "easy".
local function IsEz(w)
    if w == "easy" or w == "ezpz" or w == "izi" then
        return true
    end
    if #w < 2 or __TS__StringSubstring(w, 0, 2) ~= "ez" then
        return false
    end
    do
        local i = 2
        while i < #w do
            if __TS__StringSubstring(w, i, i + 1) ~= "z" then
                return false
            end
            i = i + 1
        end
    end
    return true
end
--- "lol", "lmao", "xd", "xddd", "haha", "hahaha", "kek".
local function IsLaugh(w)
    if w == "lol" or w == "lmao" or w == "lmfao" or w == "kek" or w == "rofl" or w == "lul" or w == "kekw" then
        return true
    end
    if #w >= 4 and (__TS__StringSubstring(w, 0, 4) == "wkwk" or __TS__StringSubstring(w, 0, 4) == "awok") then
        return true
    end
    if #w >= 2 and __TS__StringSubstring(w, 0, 2) == "xd" then
        return true
    end
    if #w >= 4 and (__TS__StringSubstring(w, 0, 4) == "haha" or __TS__StringSubstring(w, 0, 4) == "ahah" or __TS__StringSubstring(w, 0, 4) == "hehe") then
        return true
    end
    return false
end
local function Has(words, list)
    for ____, w in ipairs(words) do
        if __TS__ArrayIndexOf(list, w) >= 0 then
            return true
        end
    end
    return false
end
local function HasPair(words, a, b)
    do
        local i = 0
        while i + 1 < #words do
            if words[i + 1] == a and words[i + 1 + 1] == b then
                return true
            end
            i = i + 1
        end
    end
    return false
end
local EN_INSULTS = {
    "noob",
    "nub",
    "noobs",
    "newb",
    "trash",
    "garbage",
    "bad",
    "dog",
    "idiot",
    "stupid",
    "feeder",
    "feed",
    "feeding",
    "useless",
    "loser",
    "pathetic",
    "uninstall",
    "clown",
    "shit",
    "suck",
    "sucks",
    "dumb",
    "braindead",
    "boosted",
    "cringe",
    "l2p",
    "stfu",
    "noobest",
    "scrub",
    "potato",
    "rat",
    "monkey",
    "fuck",
    "fucking",
    "bitch",
    "bozo",
    "ass"
}
--- Indonesian / Javanese swearing.
local ID_INSULTS = {
    "anjing",
    "anjir",
    "anjg",
    "ajg",
    "bangsat",
    "bgst",
    "goblok",
    "goblog",
    "gblk",
    "tolol",
    "bego",
    "kontol",
    "kntl",
    "memek",
    "ngentot",
    "babi",
    "tai",
    "taik",
    "bacot",
    "kampret",
    "sialan",
    "asu",
    "jancok",
    "jancuk",
    "cok",
    "cuk",
    "cupu",
    "ndasmu"
}
--- Filipino swearing.
local PH_INSULTS = {
    "tangina",
    "putangina",
    "putang",
    "gago",
    "gaga",
    "tanga",
    "bobo",
    "ulol",
    "tarantado",
    "leche",
    "punyeta",
    "bwisit",
    "pakyu",
    "kupal",
    "hayop",
    "yawa",
    "pota",
    "ampota",
    "inutil",
    "engot",
    "siraulo"
}
local ____array_0 = __TS__SparseArrayNew(unpack(EN_INSULTS))
__TS__SparseArrayPush(
    ____array_0,
    unpack(ID_INSULTS)
)
__TS__SparseArrayPush(
    ____array_0,
    unpack(PH_INSULTS)
)
local INSULTS = {__TS__SparseArraySpread(____array_0)}
--- What a human's message is about, from its words. The first matching rule wins.
function ____exports.Classify(msg)
    local raw = Trim(msg)
    if #raw == 0 then
        return "unknown"
    end
    local allMarks = true
    do
        local i = 0
        while i < #raw do
            local c = __TS__StringSubstring(raw, i, i + 1)
            if c ~= "?" and c ~= "!" and c ~= " " then
                allMarks = false
            end
            i = i + 1
        end
    end
    if allMarks and (string.find(raw, "?", nil, true) or 0) - 1 >= 0 then
        return "qmark"
    end
    local w = ____exports.Words(raw)
    if #w == 0 then
        return "unknown"
    end
    if Has(w, {"report", "reported", "reporting"}) then
        return "report"
    end
    if Has(w, {
        "bot",
        "bots",
        "ai",
        "robot",
        "botting"
    }) then
        return "bot"
    end
    if Has(w, {
        "mom",
        "mother",
        "mum",
        "mama",
        "momma",
        "ur mom",
        "mamamu",
        "emakmu",
        "nanay",
        "inamo"
    }) then
        return "mom"
    end
    for ____, x in ipairs(w) do
        if IsEz(x) then
            return "ez"
        end
    end
    if Has(w, {"1v1", "1vs1", "fightme"}) or HasPair(w, "fight", "me") or HasPair(w, "come", "here") or #w <= 2 and w[1] == "come" then
        return "challenge"
    end
    if Has(w, INSULTS) then
        return "insult"
    end
    if Has(w, {
        "lag",
        "lagging",
        "door",
        "afk",
        "dc",
        "disconnect",
        "ping"
    }) then
        return "excuse"
    end
    if Has(w, {
        "toxic",
        "chill",
        "calm",
        "relax",
        "stop",
        "cry"
    }) then
        return "chill"
    end
    if Has(w, {
        "end",
        "ff",
        "surrender",
        "ff20",
        "ff15",
        "concede"
    }) then
        return "end"
    end
    if Has(w, {"gg", "ggwp", "ggs", "gege"}) then
        return "gg"
    end
    if Has(w, {
        "hi",
        "hello",
        "glhf",
        "gl",
        "hf",
        "hey",
        "yo",
        "sup",
        "hola",
        "hii"
    }) then
        return "greet"
    end
    if Has(w, {
        "wp",
        "nice",
        "gj",
        "ns",
        "respect",
        "well",
        "clean",
        "good",
        "gw",
        "nt"
    }) then
        return "compliment"
    end
    for ____, x in ipairs(w) do
        if IsLaugh(x) then
            return "laugh"
        end
    end
    if Has(w, {
        "why",
        "how",
        "what",
        "wtf",
        "who",
        "when"
    }) or __TS__StringSubstring(raw, #raw - 1) == "?" then
        return "question"
    end
    return "unknown"
end
--- Nicknames players actually type. Others: initials of multi-word names, or the single word.
local NICKS = {
    antimage = "am",
    earthshaker = "es",
    juggernaut = "jugg",
    faceless_void = "void",
    nevermore = "sf",
    queenofpain = "qop",
    skeleton_king = "wk",
    zuus = "zeus",
    rattletrap = "clock",
    furion = "np",
    obsidian_destroyer = "od",
    shredder = "timber",
    wisp = "io",
    windrunner = "wr",
    life_stealer = "naix",
    magnataur = "magnus",
    doom_bringer = "doom",
    abyssal_underlord = "underlord",
    vengefulspirit = "venge",
    drow_ranger = "drow",
    storm_spirit = "storm",
    ember_spirit = "ember",
    earth_spirit = "earth spirit",
    void_spirit = "void spirit",
    shadow_shaman = "shaman",
    bloodseeker = "bs",
    spirit_breaker = "bara",
    night_stalker = "ns",
    necrolyte = "necro",
    treant = "treant",
    centaur = "centaur",
    crystal_maiden = "cm",
    phantom_assassin = "pa",
    witch_doctor = "wd",
    templar_assassin = "ta",
    lone_druid = "ld",
    troll_warlord = "troll",
    ogre_magi = "ogre",
    naga_siren = "naga",
    winter_wyvern = "wyvern",
    skywrath_mage = "sky",
    dark_willow = "willow",
    monkey_king = "mk",
    legion_commander = "lc",
    death_prophet = "dp",
    primal_beast = "pb",
    marci = "marci",
    tinker = "tinker",
    sand_king = "sk",
    elder_titan = "et",
    keeper_of_the_light = "kotl"
}
--- "npc_dota_hero_crystal_maiden" -> "cm".
function ____exports.Nick(heroName)
    local prefix = "npc_dota_hero_"
    local base = (string.find(heroName, prefix, nil, true) or 0) - 1 == 0 and __TS__StringSubstring(heroName, #prefix) or heroName
    local known = NICKS[base]
    if known ~= nil then
        return known
    end
    local parts = __TS__StringSplit(base, "_")
    if #parts == 1 then
        return base
    end
    local out = ""
    for ____, p in ipairs(parts) do
        if #p > 0 then
            out = out .. __TS__StringSubstring(p, 0, 1)
        end
    end
    return out
end
--- Index of the first nickname a message names as a whole word, or -1.
function ____exports.FindAddressed(msg, nicks)
    local w = ____exports.Words(msg)
    local joined = (" " .. table.concat(w, " ")) .. " "
    do
        local i = 0
        while i < #nicks do
            do
                local __continue59
                repeat
                    local n = nicks[i + 1]
                    if #n < 2 then
                        __continue59 = true
                        break
                    end
                    if (string.find(joined, (" " .. n) .. " ", nil, true) or 0) - 1 >= 0 then
                        return i
                    end
                    __continue59 = true
                until true
                if not __continue59 then
                    break
                end
            end
            i = i + 1
        end
    end
    return -1
end
--- Replaces {name} with vars[name]; an unknown name is left as is.
function ____exports.Fill(template, vars)
    local out = ""
    local i = 0
    while i < #template do
        do
            local __continue63
            repeat
                local c = __TS__StringSubstring(template, i, i + 1)
                if c == "{" then
                    local close = (string.find(
                        template,
                        "}",
                        math.max(i + 1, 1),
                        true
                    ) or 0) - 1
                    if close > i then
                        local key = __TS__StringSubstring(template, i + 1, close)
                        local v = vars[key]
                        out = out .. (v ~= nil and v or __TS__StringSubstring(template, i, close + 1))
                        i = close + 1
                        __continue63 = true
                        break
                    end
                end
                out = out .. c
                i = i + 1
                __continue63 = true
            until true
            if not __continue63 then
                break
            end
        end
    end
    return out
end
--- True when a template only uses names that vars has (so no "{t}" reaches chat).
function ____exports.CanFill(template, vars)
    local i = (string.find(template, "{", nil, true) or 0) - 1
    while i >= 0 do
        local close = (string.find(
            template,
            "}",
            math.max(i + 1, 1),
            true
        ) or 0) - 1
        if close < 0 then
            return true
        end
        if vars[__TS__StringSubstring(template, i + 1, close)] == nil then
            return false
        end
        i = (string.find(
            template,
            "{",
            math.max(close + 1, 1),
            true
        ) or 0) - 1
    end
    return true
end
--- A line is one or more chat messages sent in a quick burst, split by "|".
function ____exports.Bursts(line)
    local out = {}
    for ____, p in ipairs(__TS__StringSplit(line, "|")) do
        local t = Trim(p)
        if #t > 0 then
            out[#out + 1] = t
        end
    end
    return out
end
--- Typing style: caps when tilted, an occasional swapped-letter typo in a longer word.
function ____exports.Style(text, o, rand)
    local out = text
    if o.typo > 0 and rand() < o.typo then
        local words = __TS__StringSplit(out, " ")
        local longIdx = {}
        do
            local i = 0
            while i < #words do
                if #words[i + 1] >= 5 and (string.find(words[i + 1], "{", nil, true) or 0) - 1 < 0 then
                    longIdx[#longIdx + 1] = i
                end
                i = i + 1
            end
        end
        if #longIdx > 0 then
            local wi = longIdx[math.min(
                #longIdx - 1,
                math.floor(rand() * #longIdx)
            ) + 1]
            local w = words[wi + 1]
            local p = 1 + math.min(
                #w - 3,
                math.floor(rand() * (#w - 2))
            )
            words[wi + 1] = ((__TS__StringSubstring(w, 0, p) .. __TS__StringSubstring(w, p + 1, p + 2)) .. __TS__StringSubstring(w, p, p + 1)) .. __TS__StringSubstring(w, p + 2)
            out = table.concat(words, " ")
        end
    end
    if o.caps then
        out = string.upper(out)
    end
    return out
end
--- Picks a line from a pool, skipping lines said recently and lines whose placeholders cannot be filled.
-- Returns undefined when nothing fits.
function ____exports.Choose(pool, recent, vars, rand)
    local fresh = {}
    local fillable = {}
    for ____, line in ipairs(pool) do
        do
            local __continue81
            repeat
                if not ____exports.CanFill(line, vars) then
                    __continue81 = true
                    break
                end
                fillable[#fillable + 1] = line
                if __TS__ArrayIndexOf(recent, line) < 0 then
                    fresh[#fresh + 1] = line
                end
                __continue81 = true
            until true
            if not __continue81 then
                break
            end
        end
    end
    local from = #fresh > 0 and fresh or fillable
    if #from == 0 then
        return nil
    end
    return from[math.min(
        #from - 1,
        math.floor(rand() * #from)
    ) + 1]
end
--- Indonesian / Javanese words that mark a line or message as Indonesian (beyond the swearing).
local ID_WORDS = {
    "lu",
    "lo",
    "gw",
    "gue",
    "bgt",
    "banget",
    "doang",
    "katanya",
    "terus",
    "mati",
    "ga",
    "gak",
    "nggak",
    "lagi",
    "semua",
    "tenan",
    "kalian",
    "pake",
    "kaki",
    "apa",
    "apanya",
    "apaan",
    "aja",
    "sini",
    "kalo",
    "berani",
    "yang",
    "yg",
    "nanya",
    "ada",
    "sabar",
    "menderita",
    "dulu",
    "karena",
    "tim",
    "masih",
    "balik",
    "ke",
    "sana",
    "inget",
    "lunas",
    "dek",
    "nangis",
    "kalah",
    "adil",
    "hoki",
    "peduli",
    "titip",
    "salam",
    "mamamu",
    "emakmu",
    "teriak",
    "makasih",
    "gampang",
    "minggir",
    "ini",
    "dendam",
    "balas",
    "ayam",
    "wkwk",
    "wkwkwk",
    "bentar",
    "makan",
    "maaf",
    "dipanggil",
    "emak",
    "udah",
    "kali",
    "tempat",
    "sama",
    "salah",
    "yuk",
    "mampus",
    "gas",
    "bang",
    "anjay",
    "ngapain",
    "joki",
    "beli",
    "akun"
}
--- Filipino / Cebuano words that mark a line or message as Filipino.
local PH_WORDS = {
    "ka",
    "mo",
    "pa",
    "na",
    "ang",
    "ng",
    "mga",
    "lang",
    "daw",
    "naman",
    "talaga",
    "kayo",
    "nyo",
    "sino",
    "kasi",
    "walang",
    "nagtanong",
    "patay",
    "tapos",
    "uwi",
    "ulit",
    "lods",
    "diyan",
    "nag",
    "salamat",
    "tara",
    "ikaw",
    "din",
    "ano",
    "unsa",
    "kita",
    "ingay",
    "nanay",
    "kain",
    "tinawag",
    "ko",
    "dito",
    "namatay",
    "naalala",
    "yan",
    "si",
    "tayo",
    "ay",
    "mali",
    "lahat",
    "dali",
    "bilis",
    "iyak",
    "tahimik",
    "kayong",
    "amp",
    "inamo",
    "lodi",
    "petmalu"
}
--- "kontoolllll" -> "kontol", "anjiiing" -> "anjing": repeated letters collapse, so shouted words still match.
local function Squash(w)
    local out = ""
    do
        local i = 0
        while i < #w do
            local c = __TS__StringSubstring(w, i, i + 1)
            if #out == 0 or __TS__StringSubstring(out, #out - 1) ~= c then
                out = out .. c
            end
            i = i + 1
        end
    end
    return out
end
local function CountIn(words, list)
    local n = 0
    for ____, w in ipairs(words) do
        if __TS__ArrayIndexOf(list, w) >= 0 then
            n = n + 1
        else
            local sq = Squash(w)
            if sq ~= w and __TS__ArrayIndexOf(list, sq) >= 0 then
                n = n + 1
            end
        end
    end
    return n
end
--- The language of a chat line or message: Indonesian, Filipino or (default) English. Placeholders are ignored.
function ____exports.LangOf(text)
    local plain = ""
    local depth = 0
    do
        local i = 0
        while i < #text do
            local c = __TS__StringSubstring(text, i, i + 1)
            if c == "{" then
                depth = depth + 1
            elseif c == "}" then
                depth = math.max(0, depth - 1)
            elseif depth == 0 then
                plain = plain .. c
            end
            i = i + 1
        end
    end
    local w = ____exports.Words(plain)
    local id = CountIn(w, ID_WORDS) + 2 * CountIn(w, ID_INSULTS)
    local ph = CountIn(w, PH_WORDS) + 2 * CountIn(w, PH_INSULTS)
    for ____, x in ipairs(w) do
        if #x >= 4 and __TS__StringSubstring(x, 0, 4) == "wkwk" then
            id = id + 2
        end
    end
    if id == 0 and ph == 0 then
        return "en"
    end
    return id >= ph and "id" or "ph"
end
--- Kinds a silent bot still says.
____exports.SILENT_KINDS = {
    "our_ancient_low",
    "their_ancient_low",
    "reply_gg_ahead",
    "reply_gg_behind",
    "game_start",
    "muted"
}
--- Chance a voice says something when it gets the chance to, by style.
____exports.STYLE_RATE = {normal = 1, rager = 1, dry = 0.55, silent = 0}
--- The lines a voice can say from a pool: English lines plus lines in its own language (counted twice,
-- so its language shows), never lines in the other language. A dry voice keeps only short lines when any
-- are short. Falls back to the English lines, then to the whole pool, so a kind never goes silent.
function ____exports.VoicePool(pool, v)
    local out = {}
    local en = {}
    for ____, line in ipairs(pool) do
        local l = ____exports.LangOf(line)
        if l == "en" then
            out[#out + 1] = line
            en[#en + 1] = line
        elseif l == v.lang then
            out[#out + 1] = line
            out[#out + 1] = line
        end
    end
    local res = #out > 0 and out or (#en > 0 and en or pool)
    if v.style == "dry" then
        local short = {}
        for ____, line in ipairs(res) do
            if #line <= 16 and (string.find(line, "|", nil, true) or 0) - 1 < 0 then
                short[#short + 1] = line
            end
        end
        if #short > 0 then
            res = short
        end
    end
    return res
end
--- A typo in a longer word, and the "*word" fix a human sends after it (undefined when no typo was made).
function ____exports.Typo(text, chance, rand)
    if chance <= 0 or rand() >= chance then
        return {text = text, fix = nil}
    end
    local words = __TS__StringSplit(text, " ")
    local longIdx = {}
    do
        local i = 0
        while i < #words do
            do
                local __continue116
                repeat
                    local w = words[i + 1]
                    if #w < 5 then
                        __continue116 = true
                        break
                    end
                    local letters = true
                    do
                        local j = 0
                        while j < #w do
                            local b = __TS__StringCharCodeAt(
                                string.lower(w),
                                j
                            )
                            if b < 97 or b > 122 then
                                letters = false
                            end
                            j = j + 1
                        end
                    end
                    if letters then
                        longIdx[#longIdx + 1] = i
                    end
                    __continue116 = true
                until true
                if not __continue116 then
                    break
                end
            end
            i = i + 1
        end
    end
    if #longIdx == 0 then
        return {text = text, fix = nil}
    end
    local wi = longIdx[math.min(
        #longIdx - 1,
        math.floor(rand() * #longIdx)
    ) + 1]
    local w = words[wi + 1]
    local p = 1 + math.min(
        #w - 3,
        math.floor(rand() * (#w - 2))
    )
    local bad = ((__TS__StringSubstring(w, 0, p) .. __TS__StringSubstring(w, p + 1, p + 2)) .. __TS__StringSubstring(w, p, p + 1)) .. __TS__StringSubstring(w, p + 2)
    if bad == w then
        return {text = text, fix = nil}
    end
    words[wi + 1] = bad
    return {
        text = table.concat(words, " "),
        fix = rand() < 0.5 and "*" .. w or w .. "*"
    }
end
--- Seconds a human takes to type a message while playing: a reaction pause plus about 9 characters a second.
function ____exports.TypingTime(text, rand)
    return 0.6 + #text * 0.11 + rand() * 1.2
end
return ____exports
