--==============================================================================
--  DRAFTER — with per-team weak-hero cap + configurable
--  penalty curve, matchup-aware selection, and strict ban/repeat policy.
--
--  Key guarantees:
--    1) Prefer matchup-ranked heroes that are pickable (not banned, not above
--       weak cap, not repeated unless allowed) AND inside the role's pool.
--    2) If none from matchup list are pickable, randomly pick within pool
--       under the same constraints.
--    3) Repeats are allowed ONLY when Customize.Allow_Repeated_Heroes == true.
--    4) Weak-hero cap is tracked per-team (Radiant/Dire) per game.
--    5) Weak penalty curve during scoring is configurable in Customize.*
--==============================================================================

require( GetScriptDirectory()..'/FunLib/aba_global_overrides' )

--==============================================================================
-- Reproducible test drafts (docs/TESTING.md, "Drafting changes")
--   Customize.Draft_Seed = <n> (npm run match -- <game> <flags> --draft): every
--   random draw this file makes (RandomInt, RandomFloat, math.random, also inside
--   the modules it calls) comes from a Park-Miller stream seeded with the seed, the
--   team and the decision, so a seed reproduces both teams' drafts. The drafting
--   itself is plain OHA's. Read from the raw config, even when Customize.Enable is
--   false. Without a seed, nothing here changes how heroes are picked.
--
--   Each decision restarts its own stream (DraftRngFork): the module setup, the
--   role pools, the preselects, the pick schedule, the pick-order shuffle and
--   every slot's pick. One continuous stream did not reproduce in real games: the
--   pools draw once per hero in pairs() order, the game's Lua iterates string keys
--   in a different order every process, so the setup used 657 to 669 draws and
--   every later draw shifted. Seeded, the hero map is also walked in a fixed order
--   (a seeded shuffle of the sorted names, as random as pairs() but repeatable).
--==============================================================================

local nDraftSeed = nil
do
	local tCustomizeRaw = require( GetScriptDirectory()..'/FunLib/custom_loader' )
	if type(tCustomizeRaw) == 'table' and tonumber(tCustomizeRaw.Draft_Seed) ~= nil then
		nDraftSeed = math.floor(tonumber(tCustomizeRaw.Draft_Seed))
	end
end

local DraftRngLib = nil
local DraftRng = nil
local DraftRngSaved = nil
if nDraftSeed ~= nil then
	local okRng, Rng = pcall(require, GetScriptDirectory()..'/FunLib/behavior/rng')
	if okRng and type(Rng) == 'table' and Rng.Seeded then
		DraftRngLib = Rng
	end
end

-- Sub-stream per decision, from (seed, team, tag); tag DRAFT_RNG.PICK + slot for a pick.
local DRAFT_RNG = { SETUP = 1, ORDER = 2, POOLS = 3, PRESELECT = 4, SCHEDULE = 5, SHUFFLE = 6, PICK = 10 }

-- a * b mod 2^31-1, exact in doubles for a, b in [0, 2^31-1).
local DRAFT_MOD = 2147483647
local function DraftMulMod(a, b)
	local hi = math.floor(b / 65536)
	local lo = b - hi * 65536
	return ((a * hi) % DRAFT_MOD * 65536 + a * lo) % DRAFT_MOD
end

-- Non-linear mix of the stream's inputs. Park-Miller is linear in its start value, so
-- starts that differ by a constant (seed + 1, the other team, the next slot) would give
-- copies of one stream shifted by a constant: the teams' and slots' rolls would be coupled.
local function DraftMixSeed(seed, team, tag)
	local h = 1234567
	for _, v in ipairs({ seed, team, tag }) do
		h = (h + math.abs(v) % DRAFT_MOD + 1) % DRAFT_MOD
		for _ = 1, 2 do
			h = (DraftMulMod(h, h) + DraftMulMod(h, 48271) + 1) % DRAFT_MOD
		end
	end
	return h
end

local function NewDraftStream(tag)
	return DraftRngLib.Seeded(DraftMixSeed(nDraftSeed, GetTeam(), tag), 0)
end

if DraftRngLib ~= nil then
	DraftRng = NewDraftStream(DRAFT_RNG.SETUP)
end

-- Swap the seeded stream in for the global random functions, and back.
local function DraftRngOn()
	if DraftRng == nil or DraftRngSaved ~= nil then return end
	DraftRngSaved = { RandomInt = RandomInt, RandomFloat = RandomFloat, random = math.random }
	RandomInt = DraftRng.Int
	RandomFloat = DraftRng.Float
	math.random = function(m, n)
		if m == nil then return DraftRng.Next() end
		if n == nil then return DraftRng.Int(1, m) end
		return DraftRng.Int(m, n)
	end
end

local function DraftRngOff()
	if DraftRngSaved == nil then return end
	RandomInt = DraftRngSaved.RandomInt
	RandomFloat = DraftRngSaved.RandomFloat
	math.random = DraftRngSaved.random
	DraftRngSaved = nil
end

-- Restart the seeded stream for one decision, so its draws never depend on how many
-- draws came before it (frames, pool sizes, pairs() order). No-op without a seed.
local function DraftRngFork(tag)
	if DraftRngLib == nil then return end
	local bOn = DraftRngSaved ~= nil
	DraftRngOff()
	DraftRng = NewDraftStream(tag)
	if bOn then DraftRngOn() end
end

-- pairs() over a hero-keyed map. Seeded: a fixed order (the sorted names shuffled by
-- their own sub-stream), the same in every process. Unseeded: plain pairs().
local function HeroPairs(map)
	if DraftRngLib == nil then return pairs(map) end
	local keys = {}
	for k in pairs(map) do keys[#keys + 1] = k end
	table.sort(keys)
	local r = NewDraftStream(DRAFT_RNG.ORDER)
	for n = #keys, 2, -1 do
		local j = r.Int(1, n)
		keys[n], keys[j] = keys[j], keys[n]
	end
	local idx = 0
	return function()
		idx = idx + 1
		local k = keys[idx]
		if k ~= nil then return k, map[k] end
	end
end

-- Trace only (seeded): a checksum of what the setup drew, equal in two games of one seed.
local function DraftChecksum(h, s)
	s = tostring(s)
	for n = 1, #s do h = (h * 31 + string.byte(s, n)) % 2147483647 end
	return h
end

print('DRAFTFLAG team='..GetTeam()..' seed='..tostring(nDraftSeed or 'none')..(nDraftSeed ~= nil and DraftRng == nil and ' rng=missing' or ''))

-- The module's own setup (pools, preselects, names) draws from the seeded stream too.
DraftRngOn()

local X = {}

local PickSchedule = {
	initialized = false,
	NextPickAt = { [1]=math.huge,[2]=math.huge,[3]=math.huge,[4]=math.huge,[5]=math.huge },
}

local sBanList = {}
local sSelectList = {}
local tSelectPoolList = {}
local tLaneAssignList = {}
local bLineupReserve = false

-- matchup data: matchups[cand][enemy] = enemy_advantage_vs_cand (Dotabuff-style)
local matchups = require( GetScriptDirectory()..'/FretBots/matchups_data' )

local Role = require( GetScriptDirectory()..'/FunLib/aba_role' )
local Utils = require( GetScriptDirectory()..'/FunLib/utils' )
local Dota2Teams = require( GetScriptDirectory()..'/FunLib/aba_team_names' )
local CaptainMode = require( GetScriptDirectory()..'/FunLib/captain_mode' )
local Localization = require( GetScriptDirectory()..'/FunLib/localization' )
local HeroPositionMap = require( GetScriptDirectory()..'/FunLib/aba_hero_pos_weights' )
local heroUnitNames = require( GetScriptDirectory()..'/FretBots/HeroNames')
local Customize = require(GetScriptDirectory()..'/FunLib/custom_loader')
local okMatchupLib, HeroMatchups = pcall(require, GetScriptDirectory()..'/FunLib/aba_matchups')
if not okMatchupLib then HeroMatchups = nil end
HeroPositionMap = HeroPositionMap.GetHeroPositions()

-- Flag `heropick` (per team): pick the role candidate OHA bots win with most, from
-- FunLib/hero_win_rates.lua (npm run herorates). Off: nothing below reads the table.
local tHeroWinRates = nil
do
	local okFlags, Flags = pcall(require, GetScriptDirectory()..'/FunLib/behavior/flags')
	if okFlags and type(Flags) == 'table' and Flags.IsOn and Flags.IsOn('heropick') == true then
		local okRates, Rates = pcall(require, GetScriptDirectory()..'/FunLib/hero_win_rates')
		tHeroWinRates = (okRates and type(Rates) == 'table') and Rates or {}
	end
end

-- Flag `posfit` (per team): the bots' picks fit the position they will play, a mid fits its
-- lane opponent (FunLib/behavior/posfit). Off: PosFit stays nil, nothing below reads it, and
-- every random draw is as before.
local PosFit = nil
do
	local okFlags, Flags = pcall(require, GetScriptDirectory()..'/FunLib/behavior/flags')
	if okFlags and type(Flags) == 'table' and Flags.IsOn and Flags.IsOn('posfit') == true then
		local okFit, Fit = pcall(require, GetScriptDirectory()..'/FunLib/behavior/posfit')
		if okFit and type(Fit) == 'table' then
			PosFit = Fit
		else
			print('BEHAVIOR_ERROR posfit require: '..tostring(Fit))
		end
	end
end

if GAMEMODE_TURBO == nil then GAMEMODE_TURBO = 23 end

--==============================================================================
-- Game Modes notes
--==============================================================================
--[[

[x]: to be added.

GAMEMODE_NONE
GAMEMODE_AP = 1 -- All Pick
GAMEMODE_CM = 2 -- Captain Mode
GAMEMODE_RD = 3 -- Random Draft. Players take turns choosing from a pool of 33 random heroes.
GAMEMODE_SD = 4 -- Single Draft. Choose from 4 random heroes.
GAMEMODE_AR = 5 -- All Random. Each player gets a random hero.
[x] GAMEMODE_REVERSE_CM
GAMEMODE_MO = 11 -- Mid Only
[x] GAMEMODE_CD = 16 -- Captains Draft. Captains ban and choose from a selection of 28 heroes.
[X] GAMEMODE_ABILITY_DRAFT -- Play a hero with four abilities selected from a random pool of abilities.
GAMEMODE_LP -- Least Played. Choose from a pool of your least played heroes.
[X] GAMEMODE_ARDM -- All Random Deathmatch. Players receive a random hero when they respawn after dying. First team to exhaust either teams 40 respawns, reach 45 kills on either team, or when the Ancient is destroyed, wins.
GAMEMODE_1V1MID = 21
GAMEMODE_ALL_DRAFT = 22 -- Ranked All Pick. The All Pick mode in ranked matches works different than the regular All Pick mode, and is called "Ranked Matchmaking".
GAMEMODE_TURBO = 23

]]

--==============================================================================
-- Configuration (can be overridden in Customize)
--==============================================================================

-- Upper bound threshold for considering a hero a good fit for a position
local ROLE_WEIGHT_THRESHOLD = 50
-- Only pick top-k by role weight when building the pool
local ROLE_LIST_TOP_K_LIMIT = 35

-- Default weak-hero cap per-team (can override via Customize.Weak_Hero_Cap)
local DEFAULT_WEAK_HERO_CAP = 1

-- Default weak penalty curve. Can override via Customize.Weak_Penalty:
--   { type="linear", k=0.25 }         ->  penalty = max(0, 1 - k * (weakPicked/cap))
--   { type="quad",   k=1.0 }          ->  penalty = (1 - min(1, weakPicked/cap))^2
--   { type="exp",    base=0.6 }       ->  penalty = base^(weakPicked)  (more weak -> smaller)
-- Missing params fall back to sensible defaults.
local DEFAULT_WEAK_PENALTY = { type = "exp", base = 0.6 }

--==============================================================================
-- State
--==============================================================================

local SupportedHeroes = {}

local CorrectRadiantAssignedLanes = false
local CorrectDireAssignedLanes = false
local CorrectDirePlayerIndexToLaneIndex = { }

-- Track how many "durable" etc. have been allowed per role during pool build
local countDurableHeroes = {}

-- Per-team, per-game weak-hero counter (hard cap enforcement)
local WeakHeroCount = {
	[TEAM_RADIANT] = 0,
	[TEAM_DIRE]    = 0
}

--==============================================================================
-- Weak & Buggy hero lists (tunable)
--   Note: They're still eligible, but we throttle picks and score-penalize.
--==============================================================================

-- A list of to be improved heroes. They maybe selected for bots, but shouldn't have more than one in a team to ensure the bar of gaming experience for human players.
-- Weak due to 1, some have bugs from Valve side, I try my best to improve. 2, I'm not familir with the hero game play itself, or it's not easy hero in terms of do it with coding.
local WeakHeroes = {
	-- Weaks, meaning they are too far from being able to apply their power:
	'npc_dota_hero_chen',
	'npc_dota_hero_ancient_apparition',
	'npc_dota_hero_tinker',
	'npc_dota_hero_pangolier',
	'npc_dota_hero_tusk',
	'npc_dota_hero_morphling',
	'npc_dota_hero_visage',
	'npc_dota_hero_void_spirit',
	'npc_dota_hero_ember_spirit',
	'npc_dota_hero_rubick',
	'npc_dota_hero_brewmaster',
	'npc_dota_hero_puck',

	-- Buggys (as of 2024/8/1):
    'npc_dota_hero_marci',
    'npc_dota_hero_lone_druid',
    'npc_dota_hero_primal_beast',
    'npc_dota_hero_dark_willow',
    'npc_dota_hero_hoodwink',
    'npc_dota_hero_wisp',
}

--==============================================================================
-- Helpers: global options
--==============================================================================

if Customize and not Customize.Enable then Customize = nil end

-- Per-team string name for Role.RoleAssignment keying
local sTeamName = GetTeam() == TEAM_RADIANT and 'TEAM_RADIANT' or 'TEAM_DIRE'

--==============================================================================
-- Role-pool construction helpers
--==============================================================================

local function GetAllHeroNames(heroPosMap)
    local heroNames = {}
    for heroName, _ in HeroPairs(heroPosMap) do
        table.insert(heroNames, heroName)
    end
    return heroNames
end

local function ShouldPickDurableOrOtherCores(name, position, minCount)
	return (countDurableHeroes[position] <= minCount and Role.IsDurable(name))
	       or (Role.IsDisabler(name) or Role.IsNuker(name))
end

local function ShouldPickDurableOrOtherInitiator(name, position, minCount)
	return (countDurableHeroes[position] <= minCount and Role.IsDurable(name))
	       or (Role.IsInitiator(name) or (Role.IsDisabler(name) and Role.IsDurable(name)))
end

local function ShouldPickDurableOrOtherSupports(name, position, minCount)
	return (countDurableHeroes[position] <= minCount and Role.IsDurable(name))
	       or (Role.IsDisabler(name) or Role.IsHealer(name) or Role.IsInitiator(name))
end

-- The role conditions a position's pool asks of a hero (counts the heroes already taken in countDurableHeroes).
local function PoolRoleFits(name, weight, position)
	return (position == 1 and ShouldPickDurableOrOtherCores(name, position, 6))
		or (position == 2 and ShouldPickDurableOrOtherCores(name, position, 6))
		or (position == 3 and (not Role.IsRanged(name) or weight > 50) and ShouldPickDurableOrOtherInitiator(name, position, 6))
		or (position == 4 and Role.IsSupport(name) and ShouldPickDurableOrOtherSupports(name, position, 4))
		or (position == 5 and Role.IsSupport(name) and (Role.IsRanged(name) or weight >= 60) and (Role.IsDisabler(name) or Role.IsHealer(name) or Role.IsInitiator(name)))
end

-- Build a weighted/screened list for a position, then cut to top-k
local function GetPositionedPool(heroPosMap, position)
    local heroList = {}
	-- Pick from weighted options for the pos first.
    for heroName, roleWeights in HeroPairs(heroPosMap) do
        local weight = roleWeights[position]
        if weight > RandomInt(5, ROLE_WEIGHT_THRESHOLD) then
			if not Utils.HasValue(WeakHeroes, heroName) or RandomInt(1, 10) > 7 then
				table.insert(heroList, {name = heroName, weight = weight})
			end
        end
    end
    table.sort(heroList, function(a, b) return a.weight > b.weight end)

    local sortedHeroNames = {}
    for _, hero in ipairs(heroList) do
		local name = hero.name
		if countDurableHeroes[position] == nil then countDurableHeroes[position] = 0 end
		if PoolRoleFits(name, hero.weight, position) then
			table.insert(sortedHeroNames, name)
			countDurableHeroes[position] = countDurableHeroes[position] + 1
			if #sortedHeroNames >= ROLE_LIST_TOP_K_LIMIT then
				return sortedHeroNames
			end
		end
    end

	-- In case pool is small (rare), re-merge another pass
	if #sortedHeroNames < 6 then
		sortedHeroNames = Utils.CombineTablesUnique(sortedHeroNames, GetPositionedPool(heroPosMap, position))
	end
    return sortedHeroNames
end

-- Flag `posfit`: only heroes that fit the position (PosFit.PoolKeeps: weight >= 50, a melee mid >= 60),
-- best weight first, with the role conditions and weak-hero throttle above. Fewer than
-- PosFit.POOL_MIN_SIZE heroes (never seen with today's weights): plain OHA's pool.
local function GetPositionedPoolFit(heroPosMap, position)
	local heroList = {}
	for heroName, roleWeights in HeroPairs(heroPosMap) do
		local weight = roleWeights[position]
		if PosFit.PoolKeeps(weight, position, Role.IsRanged(heroName)) then
			if not Utils.HasValue(WeakHeroes, heroName) or RandomInt(1, 10) > 7 then
				table.insert(heroList, {name = heroName, weight = weight})
			end
		end
	end
	table.sort(heroList, function(a, b) return a.weight > b.weight end)

	countDurableHeroes[position] = 0
	local pool = {}
	for _, hero in ipairs(heroList) do
		if PoolRoleFits(hero.name, hero.weight, position) then
			table.insert(pool, hero.name)
			countDurableHeroes[position] = countDurableHeroes[position] + 1
			if #pool >= ROLE_LIST_TOP_K_LIMIT then break end
		end
	end

	local fallback = #pool < PosFit.POOL_MIN_SIZE
	if fallback then
		countDurableHeroes[position] = 0
		pool = GetPositionedPool(heroPosMap, position)
	end
	print('POSFITPOOL team='..GetTeam()..' pos='..position..' n='..#pool..' fallback='..(fallback and 1 or 0))
	return pool
end

--==============================================================================
-- Setup supported heroes & initial pools
--==============================================================================

SupportedHeroes = GetAllHeroNames(HeroPositionMap)

DraftRngFork(DRAFT_RNG.POOLS)
local GetPool = PosFit ~= nil and GetPositionedPoolFit or GetPositionedPool
tSelectPoolList = {
	[1] = GetPool(HeroPositionMap, 1),
	[2] = GetPool(HeroPositionMap, 2),
	[3] = GetPool(HeroPositionMap, 3),
	[4] = GetPool(HeroPositionMap, 4),
	[5] = GetPool(HeroPositionMap, 5),
}

DraftRngFork(DRAFT_RNG.PRESELECT)
sSelectList = {
	[1] = tSelectPoolList[1][RandomInt( 1, #tSelectPoolList[1] )],
	[2] = tSelectPoolList[2][RandomInt( 1, #tSelectPoolList[2] )],
	[3] = tSelectPoolList[3][RandomInt( 1, #tSelectPoolList[3] )],
	[4] = tSelectPoolList[4][RandomInt( 1, #tSelectPoolList[4] )],
	[5] = tSelectPoolList[5][RandomInt( 1, #tSelectPoolList[5] )],
}

--==============================================================================
-- Default lane mapping scaffolding
--==============================================================================

local tDefaultLaningRadiant = {
	[1] = LANE_BOT,
	[2] = LANE_MID,
	[3] = LANE_TOP,
	[4] = LANE_TOP,
	[5] = LANE_BOT,
}
local tDefaultLaningDire = {
	[1] = LANE_TOP,
	[2] = LANE_MID,
	[3] = LANE_BOT,
	[4] = LANE_BOT,
	[5] = LANE_TOP,
}

tLaneAssignList = {
	TEAM_RADIANT = Utils.Deepcopy(tDefaultLaningRadiant),
	TEAM_DIRE    = Utils.Deepcopy(tDefaultLaningDire)
}

local MidOnlyLaneAssignment = { [1]=LANE_MID,[2]=LANE_MID,[3]=LANE_MID,[4]=LANE_MID,[5]=LANE_MID }
local OneVoneLaneAssignment = { [1]=LANE_MID,[2]=LANE_TOP,[3]=LANE_TOP,[4]=LANE_TOP,[5]=LANE_TOP }

--==============================================================================
-- Customize overrides (preset picks)
--==============================================================================

if Customize then
	if GetTeam() == TEAM_RADIANT and Customize.Radiant_Heros then
		for i = 1, #Customize.Radiant_Heros do
			local hero = Utils.TrimString(Customize.Radiant_Heros[i])
			if hero and hero ~= 'Random' and Utils.HasValue(SupportedHeroes, hero) then
				sSelectList[i] = hero
			end
		end
	elseif GetTeam() == TEAM_DIRE and Customize.Dire_Heros then
		for i = 1, #Customize.Dire_Heros do
			local hero = Utils.TrimString(Customize.Dire_Heros[i])
			if hero and hero ~= 'Random' and Utils.HasValue(SupportedHeroes, hero) then
				sSelectList[i] = hero
			end
		end
	end
end

-- Customize.Draft_Seed: one line per team that two games of one seed must share.
if DraftRngLib ~= nil then
	local hPools, hPre = 0, 0
	for pos = 1, 5 do
		for _, h in ipairs(tSelectPoolList[pos]) do hPools = DraftChecksum(hPools, h) end
		hPools = DraftChecksum(hPools, '|')
		hPre = DraftChecksum(hPre, sSelectList[pos])
	end
	print('DRAFTSETUP team='..GetTeam()..' seed='..nDraftSeed..' heroes='..#SupportedHeroes
		..' pools='..hPools..' preselect='..hPre)
end

--==============================================================================
-- Utility: customization checks & shuffles
--==============================================================================

function X.IsInCustomizedPicks(name)
	if not Customize then return false end
	local heroes = {}
	if GetTeam() == TEAM_RADIANT and Customize.Radiant_Heros then
		heroes = Customize.Radiant_Heros
	elseif GetTeam() == TEAM_DIRE and Customize.Dire_Heros then
		heroes = Customize.Dire_Heros
	end
	return Utils.HasValue(heroes, name)
end

function X.ShuffleArray(array)
	if type(array) ~= "table" then error("Expected a table, got " .. type(array)) end
    local n = #array
    for i = n, 2, -1 do
        local j = RandomInt(1, i)
        array[i], array[j] = array[j], array[i]
    end
    return array
end

function X.ShufflePickOrder(teamPlayers)
	local shuffleSelection = X.ShuffleArray({1, 2, 3, 4, 5})
	for i = 1, #shuffleSelection do
		local targetIndex = shuffleSelection[i]
		if teamPlayers[i] and teamPlayers[i] >= 0 and IsPlayerBot(teamPlayers[i]) and IsPlayerBot(teamPlayers[targetIndex]) then
			sSelectList[i], sSelectList[targetIndex] = sSelectList[targetIndex], sSelectList[i]
			tSelectPoolList[i], tSelectPoolList[targetIndex] = tSelectPoolList[targetIndex], tSelectPoolList[i]
			tLaneAssignList['TEAM_RADIANT'][i], tLaneAssignList['TEAM_RADIANT'][targetIndex] = tLaneAssignList['TEAM_RADIANT'][targetIndex], tLaneAssignList['TEAM_RADIANT'][i]
			tLaneAssignList['TEAM_DIRE'][i],    tLaneAssignList['TEAM_DIRE'][targetIndex]    = tLaneAssignList['TEAM_DIRE'][targetIndex],    tLaneAssignList['TEAM_DIRE'][i]
			Role.RoleAssignment['TEAM_RADIANT'][i], Role.RoleAssignment['TEAM_RADIANT'][targetIndex] = Role.RoleAssignment['TEAM_RADIANT'][targetIndex], Role.RoleAssignment['TEAM_RADIANT'][i]
			Role.RoleAssignment['TEAM_DIRE'][i],    Role.RoleAssignment['TEAM_DIRE'][targetIndex]    = Role.RoleAssignment['TEAM_DIRE'][targetIndex],    Role.RoleAssignment['TEAM_DIRE'][i]
		end
	end
end

--==============================================================================
-- Ban List plumbing
--==============================================================================

if Customize and Customize.Ban then
	sBanList = Customize.Ban
end

function X.SetChatHeroBan( sChatText )
	sBanList[#sBanList + 1] = string.lower( sChatText )
end

-- Safer bans: exact match on unit-name by default; optional guarded substring
function X.IsBannedHero( sHero )
	if not sHero then return true end

	-- CM bans enforced by engine
	if (GetGameMode() == GAMEMODE_CM or GetGameMode() == GAMEMODE_REVERSE_CM) and IsCMBannedHero(sHero) then
		return true
	end

	local strict = true
	if Customize and Customize.Strict_Ban_Match ~= nil then
		strict = Customize.Strict_Ban_Match
	end

	for i = 1, #sBanList do
		local ban = sBanList[i]
		if ban ~= nil then
			ban = Utils.TrimString(string.lower(ban))
			if string.lower(sHero) == ban then
				return true
			end
			if not strict then
				-- only allow fuzzy if ban token is reasonably long to avoid false positives
				if #ban >= 6 and string.find(string.lower(sHero), ban, 1, true) then
					return true
				end
			end
		end
	end
	return false
end

--==============================================================================
-- Per-team Weak-Hero Cap & Penalty
--==============================================================================

-- Returns per-team weak cap
local function GetWeakCapForTeam(team)
	if Customize and Customize.Weak_Hero_Cap ~= nil then
		return tonumber(Customize.Weak_Hero_Cap) or DEFAULT_WEAK_HERO_CAP
	end
	return DEFAULT_WEAK_HERO_CAP
end

-- Returns multiplicative score penalty given how many weak heroes already on team
--  1.0 = no penalty; 0.0 = completely exclude (we never set to zero; CanPickHero blocks by cap)
local function WeakPenaltyFactor(team)
	local cfg = (Customize and Customize.Weak_Penalty) or DEFAULT_WEAK_PENALTY
	local picked = WeakHeroCount[team] or 0
	local cap = math.max(1, GetWeakCapForTeam(team))  -- avoid divide by zero

	-- Normalize 0..1
	local ratio = math.min(1.0, picked / cap)

	if cfg.type == "linear" then
		local k = (cfg.k ~= nil and tonumber(cfg.k)) or 0.25
		local p = 1.0 - (k * ratio)
		if p < 0 then p = 0 end
		return p

	elseif cfg.type == "quad" then
		-- More aggressive near cap
		local k = (cfg.k ~= nil and tonumber(cfg.k)) or 1.0
		local p = (1.0 - ratio) ^ 2
		return p * k + (1.0 - k)  -- allow scaling if k != 1

	elseif cfg.type == "exp" then
		-- Simple exponential decay by count (ignores cap)
		local base = (cfg.base ~= nil and tonumber(cfg.base)) or 0.6
		if base < 0.05 then base = 0.05 end
		if base > 0.99 then base = 0.99 end
		return base ^ picked
	end

	-- Default (exp-like)
	return DEFAULT_WEAK_PENALTY.base ^ picked
end

--==============================================================================
-- Pickability policy (centralized)
--==============================================================================

local function AlreadyPickedOnTeam(sHero)
	for id = 0, 20 do
		if IsTeamPlayer(id) and GetSelectedHeroName(id) == sHero then
			return true
		end
	end
	return false
end

-- Should we *block* picking a weak hero due to cap?
local function IsWeakHeroOverCap(team, sHero)
	if not Utils.HasValue(WeakHeroes, sHero) then return false end
	return WeakHeroCount[team] >= GetWeakCapForTeam(team)
end

-- Single source of truth whether a hero can be picked *right now* by this team
function X.CanPickHero(team, sHero)
	if not sHero then return false end

	-- Bans always block
	if X.IsBannedHero(sHero) then return false end

	-- Weak cap enforcement per team
	if IsWeakHeroOverCap(team, sHero) then return false end

	-- Repeats policy
	if Customize and Customize.Allow_Repeated_Heroes then
		return true
	end
	-- Otherwise, no duplicates within the team
	return not AlreadyPickedOnTeam(sHero)
end

-- Random pick within a role pool under the policy above
function X.GetRandomAvailableHero(team, pool)
	if type(pool) ~= "table" or #pool == 0 then return nil end
	local copy = {}
	for i = 1, #pool do copy[i] = pool[i] end
	X.ShuffleArray(copy)
	for _, cand in ipairs(copy) do
		if X.CanPickHero(team, cand) then
			return cand
		end
	end
	return nil
end

-- Backwards-compat wrapper; avoid using this in new code
function X.GetNotRepeatHero(nTable)
	if type(nTable) ~= "table" or #nTable == 0 then return nil end
	local pick = X.GetRandomAvailableHero(GetTeam(), nTable)
	return pick or nTable[1]
end

-- Kept for compatibility when code checks "repeatness" only
function X.IsRepeatHero(sHero)
	if Customize and Customize.Allow_Repeated_Heroes then
		return false
	end
	return AlreadyPickedOnTeam(sHero)
end

-- Skip weak heroes only if over cap (policy uses CanPickHero anyway)
function X.SkipPickingWeakHeroes(sHero)
	-- If repeats allowed, we still enforce weak cap
	return IsWeakHeroOverCap(GetTeam(), sHero)
end

--==============================================================================
-- Team snapshots & lane utilities
--==============================================================================

function X.IsHumanNotReady( nTeam )
	if GameTime() > 20 or bLineupReserve then return false end
	local humanCount, readyCount = 0, 0
	for _, id in pairs( GetTeamPlayers( nTeam ) ) do
        if not IsPlayerBot( id ) then
			humanCount = humanCount + 1
			if GetSelectedHeroName( id ) ~= "" then
				readyCount = readyCount + 1
			end
		end
    end
	return readyCount < humanCount
end

function X.GetCurrentTeam(nTeam, bEnemy)
	local nHeroList = {}
	for i, id in pairs(GetTeamPlayers(nTeam)) do
		local hName = GetSelectedHeroName(id)
		if hName ~= nil and hName ~= '' then
			if bEnemy then
				table.insert(nHeroList, {name=hName, pos=Role.GetBestEffortSuitableRole(hName)})
			else
				table.insert(nHeroList, {name=hName, pos=Role.RoleAssignment[sTeamName][i] })
			end
		end
	end
	return nHeroList
end

local ShuffledPickOrder = { TEAM_RADIANT = false, TEAM_DIRE = false }

local function CorrectPotentialLaneAssignment()
	if GetTeam() == TEAM_RADIANT and not CorrectRadiantAssignedLanes then
		for i, id in pairs( GetTeamPlayers(TEAM_RADIANT) ) do
			local role = Role.RoleAssignment['TEAM_RADIANT'][i]
			tLaneAssignList.TEAM_RADIANT[i] = tDefaultLaningRadiant[role]
		end
		CorrectRadiantAssignedLanes = true
	elseif GetTeam() == TEAM_DIRE and not CorrectDireAssignedLanes then
		-- Put humans first
		local index = 1
		for i, id in pairs( GetTeamPlayers(TEAM_DIRE) ) do
			local role = Role.RoleAssignment['TEAM_DIRE'][i]
			if not IsPlayerBot( id ) then
				tLaneAssignList.TEAM_DIRE[index] = tDefaultLaningDire[role]
				CorrectDirePlayerIndexToLaneIndex[i] = index
				index = index + 1
			end
		end
		for i, id in pairs( GetTeamPlayers(TEAM_DIRE) ) do
			local role = Role.RoleAssignment['TEAM_DIRE'][i]
			if IsPlayerBot( id ) then
				tLaneAssignList.TEAM_DIRE[index] = tDefaultLaningDire[role]
				CorrectDirePlayerIndexToLaneIndex[i] = index
				index = index + 1
			end
		end
		CorrectDireAssignedLanes = true
	end
end

-- Enemy hero unit-name list
local function GetEnemyHeroNames()
    local enemies = {}
    for _, id in pairs(GetTeamPlayers(GetOpposingTeam())) do
        local h = GetSelectedHeroName(id)
        if h ~= nil and h ~= '' then table.insert(enemies, h) end
    end
    return enemies
end

local function GetAllyHeroNames()
    local allies = {}
    for _, id in pairs(GetTeamPlayers(GetTeam())) do
        local h = GetSelectedHeroName(id)
        if h ~= nil and h ~= '' then table.insert(allies, h) end
    end
    return allies
end

--==============================================================================
-- Draft core (AllPick)
--==============================================================================

local RemainingPos = {
	TEAM_RADIANT = {'1', '2', '3', '4', '5'},
	TEAM_DIRE    = {'1', '2', '3', '4', '5'},
}

local function CountWeakHeroesSelectedOnTeam(team)
	local cnt = 0
	for _, id in pairs(GetTeamPlayers(team)) do
		local h = GetSelectedHeroName(id)
		if h and h ~= '' and Utils.HasValue(WeakHeroes, h) then
			cnt = cnt + 1
		end
	end
	return cnt
end

local function TeamOfPlayer(id)
	return GetTeamForPlayer(id) -- returns TEAM_RADIANT/TEAM_DIRE for that player
end

-- fitPos: flag `posfit` only, the position the slot plays (nil: plain OHA's scoring).
local function ScoreCandidatesForTeam(team, rolePool, enemyNames, posIndex, fitPos)
	local list = {}
	local weakPenalty = WeakPenaltyFactor(team)
	local allyNames = GetAllyHeroNames()

	for _, cand in ipairs(rolePool) do
		if X.CanPickHero(team, cand) then
			local score = 0

			-- 1. Counter-pick score: negate enemy advantage, with sqrt dampening
			-- sqrt prevents one extreme matchup from dominating
			if matchups[cand] then
				for _, e in ipairs(enemyNames) do
					local adv = matchups[cand][e]
					if adv ~= nil then
						local counterScore = -1 * adv
						-- Sqrt dampening: preserves sign, reduces magnitude
						if counterScore >= 0 then
							score = score + math.sqrt(counterScore)
						else
							score = score - math.sqrt(math.abs(counterScore))
						end
					end
				end
			end

			-- 2. Synergy bonus: reward heroes that synergize with already-picked allies
			if HeroMatchups and #allyNames > 0 then
				for _, ally in ipairs(allyNames) do
					if ally ~= cand then
						if HeroMatchups.IsSynergy and HeroMatchups.IsSynergy(cand, ally) then
							score = score + 1.5  -- bonus for synergy match
						end
						if HeroMatchups.IsCounter and HeroMatchups.IsCounter(ally, cand) then
							score = score - 0.5  -- small penalty if ally is countered by us (bad pairing)
						end
					end
				end
			end

			-- 3. Role weight multiplier: heroes that fit the position better score higher
			if fitPos ~= nil then
				-- Flag `posfit`: fit is added, so it counts before the enemy has picked (score 0),
				-- with a random term for variety; weighted by the real position, not the slot.
				local w = (HeroPositionMap[cand] and HeroPositionMap[cand][fitPos]) or 0
				score = score + PosFit.FitScore(w, RandomFloat(0, 1))
			elseif posIndex and HeroPositionMap[cand] then
				local posWeight = HeroPositionMap[cand][posIndex] or 50
				score = score * (posWeight / 100)
			end

			-- 4. Weak hero penalty
			if Utils.HasValue(WeakHeroes, cand) then
				score = score * weakPenalty
			end

			table.insert(list, { name = cand, score = score })
		end
	end

	table.sort(list, function(a, b) return a.score > b.score end)
	return list
end

local function SelectTopWithFuzz(scored)
	-- Keep top 5 candidates, weighted random selection
	-- 35% / 25% / 20% / 12% / 8% — favors counters but adds variety
	while #scored > 5 do table.remove(scored) end
	if #scored == 0 then return nil end

	local weights = {35, 25, 20, 12, 8}
	local roll = RandomInt(1, 100)
	local cumulative = 0
	for i, w in ipairs(weights) do
		cumulative = cumulative + w
		if roll <= cumulative and scored[i] then
			return scored[i].name
		end
	end
	return scored[1].name
end

-- Flag `heropick`: the win rate decides, the counter/synergy score only breaks near-ties.
-- `scored` is ScoreCandidatesForTeam's list (pickable role-pool heroes, best score first).
-- Heroes the enemy already picked are left out (the engine refuses them). Draws nothing
-- from the random streams. Returns the hero, its rate and the candidate count.
local HEROPICK_TIE = 0.03
local function PickByWinRate(scored, enemyNames)
	local enemy = {}
	for _, e in ipairs(enemyNames) do enemy[e] = true end
	local cands, good = {}, 0
	for _, c in ipairs(scored) do
		if not enemy[c.name] then
			local rate = tonumber(tHeroWinRates[c.name]) or 0.5
			table.insert(cands, { name = c.name, rate = rate })
			if rate >= 0.5 then good = good + 1 end
		end
	end
	if #cands == 0 then return nil, nil, 0 end
	local best = -1
	for _, c in ipairs(cands) do
		if (good < 3 or c.rate >= 0.45) and c.rate > best then best = c.rate end
	end
	for _, c in ipairs(cands) do
		if (good < 3 or c.rate >= 0.45) and c.rate >= best - HEROPICK_TIE then
			return c.name, c.rate, #cands
		end
	end
	return nil, nil, #cands
end

-- Flag `posfit`, pos 2: keep the scored candidates that suit the mid lane (PosFit.MidMinWeight: a melee
-- mid needs 60, or 75 when the enemy's guessed mid is ranged). Returns the kept list (all of `scored` when
-- none passes), the guessed enemy mid (or nil), whether it is ranged, and 'ok' or 'none'.
local function PosFitMidFilter(scored, enemyNames)
	local enemyMid = PosFit.GuessEnemyMid(enemyNames, HeroPositionMap)
	local enemyMidRanged = nil
	if enemyMid ~= nil then enemyMidRanged = Role.IsRanged(enemyMid) end
	local kept = {}
	for _, c in ipairs(scored) do
		local w = (HeroPositionMap[c.name] and HeroPositionMap[c.name][2]) or 0
		if w >= PosFit.MidMinWeight(Role.IsRanged(c.name), enemyMidRanged) then
			table.insert(kept, c)
		end
	end
	if #kept == 0 then return scored, enemyMid, enemyMidRanged, 'none' end
	return kept, enemyMid, enemyMidRanged, 'ok'
end

-- Trace only (flag `posfit`): one line per flagged bot pick.
local function PrintPosFit(fitPos, pick, enemyMid, enemyMidRanged, why, mid, nCands)
	local w = (HeroPositionMap[pick] and HeroPositionMap[pick][fitPos]) or -1
	local em = '-'
	if fitPos == 2 then
		em = enemyMid ~= nil and (string.gsub(enemyMid, 'npc_dota_hero_', '')..(enemyMidRanged and ':ranged' or ':melee')) or 'none'
	end
	print('POSFIT team='..GetTeam()..' pos='..tostring(fitPos)..' hero='..tostring(pick)..' w='..w
		..' ranged='..(Role.IsRanged(pick) and 1 or 0)..' enemymid='..em..' why='..why..' mid='..mid..' cands='..nCands)
end

local function PickHeroForBotSlot(i, id)
	DraftRngFork(DRAFT_RNG.PICK + i)
	local team = TeamOfPlayer(id)
	local rolePool = tSelectPoolList[i]
	local preselect = sSelectList[i]

	-- Default to preselect for variety path; can be overridden below
	local pick = preselect

	-- Flag `posfit`: the position this slot plays (the pick-order shuffle moves roles between slots).
	local fitPos = PosFit ~= nil and Role.RoleAssignment[sTeamName][i] or nil
	local fitWhy, fitMid, fitCands, enemyMid, enemyMidRanged = 'preset', 'na', 0, nil, nil

	-- Use matchup data most of the time unless user forced picks
	if not X.IsInCustomizedPicks(preselect) and RandomInt(1, 5) >= 1 then
		local enemyNames = GetEnemyHeroNames()
		local scored = ScoreCandidatesForTeam(team, rolePool, enemyNames, i, fitPos)
		if fitPos == 2 then
			scored, enemyMid, enemyMidRanged, fitMid = PosFitMidFilter(scored, enemyNames)
		end
		fitCands = #scored
		fitWhy = tHeroWinRates ~= nil and 'heropick' or 'fuzz'

		local teamName = (team == TEAM_RADIANT and 'Radiant' or 'Dire')
		print('==== top 5 heroes for team: '..teamName..' pos: '..i..' id: '..id..' ====')
		for k = 1, math.min(5, #scored) do
			print(k, scored[k].score, scored[k].name)
		end

		if tHeroWinRates ~= nil then
			local rate, nCands
			pick, rate, nCands = PickByWinRate(scored, enemyNames)
			print('HEROPICK team='..GetTeam()..' pos='..tostring(Role.RoleAssignment[sTeamName][i])..' hero='..tostring(pick)
				..' rate='..(rate and string.format('%.3f', rate) or 'none')..' cands='..nCands)
		else
			pick = SelectTopWithFuzz(scored)
		end

		-- Fallback: if none are pickable (due to bans/repeats/weakcap), random available
		if not pick then
			pick = X.GetRandomAvailableHero(team, rolePool) or preselect
			fitWhy = 'random'
		end
	end

	-- Final safety: ensure policy still holds (e.g., late ban added)
	if not X.CanPickHero(team, pick) then
		pick = X.GetRandomAvailableHero(team, rolePool) or preselect
		fitWhy = 'random'
	end

	if fitPos ~= nil then
		PrintPosFit(fitPos, pick, enemyMid, enemyMidRanged, fitWhy, fitMid, fitCands)
	end

	-- Update per-team weak count if needed
	if Utils.HasValue(WeakHeroes, pick) then
		-- Refresh live count (defensive) and then increment by pick
		WeakHeroCount[team] = CountWeakHeroesSelectedOnTeam(team)
		WeakHeroCount[team] = WeakHeroCount[team] + 1
	end

	return pick
end

-- Picks made / players still to pick on a team (humans included), from the selection API.
local function CountTeamPicks(team)
	local picked, pending = 0, 0
	for _, id in ipairs(GetTeamPlayers(team, true)) do
		local h = GetSelectedHeroName(id)
		if h ~= nil and h ~= '' then picked = picked + 1 else pending = pending + 1 end
	end
	return picked, pending
end

-- Trace only: DRAFTPICK team pos hero t seq (this team's pick number) enemy (enemy picks before it) seed why
local function PrintDraftPick(i, hero, ownBefore, enemyBefore, why)
	print('DRAFTPICK team='..GetTeam()..' pos='..tostring(Role.RoleAssignment[sTeamName][i])..' hero='..tostring(hero)
		..' t='..string.format('%.1f', GameTime())..' seq='..(ownBefore + 1)..' enemy='..enemyBefore
		..' seed='..tostring(nDraftSeed or 'none')..' why='..why)
end

local function AllPickHeros()
	local teamPlayers = GetTeamPlayers(GetTeam(), true)

	-- Shuffle internal pick order when all-bot team to mix patterns
	if not ShuffledPickOrder[sTeamName] and not Utils.IsHumanPlayerInTeam(GetTeam()) then
		DraftRngFork(DRAFT_RNG.SHUFFLE)
		X.ShufflePickOrder(teamPlayers)
		ShuffledPickOrder[sTeamName] = true
	end

	for i, id in pairs(teamPlayers) do
		-- Only pick when: this is a bot, slot is unpicked, and its scheduled time has arrived.
		if IsPlayerBot(id) and GetSelectedHeroName(id) == ""
		and IsPlayerInHeroSelectionControl(id)
		and GameTime() >= (PickSchedule.NextPickAt[i] or math.huge)
		then
			local ownBefore = CountTeamPicks(GetTeam())
			local enemyBefore = CountTeamPicks(GetOpposingTeam())
			local finalPick = PickHeroForBotSlot(i, id)
			SelectHero(id, finalPick)
			PrintDraftPick(i, finalPick, ownBefore, enemyBefore, 'schedule')

			-- Mark this slot as done so it won’t pick again
			PickSchedule.NextPickAt[i] = math.huge
			break
		end
	end
end

--==============================================================================
-- Commands & chat handling
--==============================================================================

-- Function to check if a string starts with "!"
local function startsWithExclamation(str)
    return string.len(str) > 3 and str:sub(1, 1) == "!"
end

local function parseCommand(command)
    local action, target = Utils.TrimString(command):match("^(%S+)%s+(.*)$")
    return action, target
end

local userSwitchedRole = false

local function handleCommand(inputStr, PlayerID, bTeamOnly)
    local actionKey, actionVal = parseCommand(inputStr)
	if actionKey == nil then
		print('[WARN] Invalid command: '..tostring(inputStr))
		return
	end

	local teamPlayers = GetTeamPlayers(GetTeam())

	print('Handling command starting with: '..tostring(actionKey)..', text: '..tostring(actionVal))

	local commands = {}
    for command in inputStr:gmatch("[^;]+") do
        table.insert(commands, command:match("^%s*(.-)%s*$"))
    end

    for _, command in ipairs(commands) do
		local subKey, subVal = command:match("(!%w+)%s*(.*)")

		if subKey == "!pick" and GetGameMode() ~= GAMEMODE_CM and GetGameMode() ~= GAMEMODE_REVERSE_CM then
			print("Picking hero " .. subVal .. ', is-for-ally: ' .. tostring(bTeamOnly))
			local hero = GetHumanChatHero(subVal);
			if hero ~= "" then
				if not X.CanPickHero(GetTeam(), hero) then
					print('Hero '..hero..' cannot be picked now (banned/repeat/weakcap)')
					return
				end
				if bTeamOnly then
					for _, id in pairs(teamPlayers) do
						if IsPlayerBot(id) and IsPlayerInHeroSelectionControl(id) and GetSelectedHeroName(id) == "" then
							SelectHero(id, hero);
							if Utils.HasValue(WeakHeroes, hero) then
								WeakHeroCount[GetTeam()] = WeakHeroCount[GetTeam()] + 1
							end
							break;
						end
					end
				elseif bTeamOnly == false and GetTeamForPlayer(PlayerID) ~= GetTeam() then
					for _, id in pairs(teamPlayers) do
						if IsPlayerBot(id) and IsPlayerInHeroSelectionControl(id) and GetSelectedHeroName(id) == "" then
							SelectHero(id, hero);
							if Utils.HasValue(WeakHeroes, hero) then
								WeakHeroCount[GetTeam()] = WeakHeroCount[GetTeam()] + 1
							end
							break;
						end
					end
				end
				userSwitchedRole = true
			else
				print("Hero name not found or not supported! See: https://github.com/forest0xia/dota2bot-OpenHyperAI/discussions/71");
			end

		elseif subKey == "!ban" and GetGameState() == GAME_STATE_HERO_SELECTION then
			print("Banning hero " .. subVal)
			local hero = GetHumanChatHero(subVal);
			if hero ~= "" then
				if AlreadyPickedOnTeam(hero) then
					print('Hero  ' .. hero .. ' has already been picked')
					return
				end
				X.SetChatHeroBan( hero )
				print("Banned hero " .. hero.. '. Banned list:')
				Utils.PrintTable(sBanList)
			else
				print("Hero name not found or not supported! See: https://github.com/forest0xia/dota2bot-OpenHyperAI/discussions/71");
			end

		elseif subKey == "!pos" and GetGameState() == GAME_STATE_PRE_GAME then
			print("Selecting pos " .. subVal)
			local sTeamNameLocal = GetTeamForPlayer(PlayerID) == TEAM_RADIANT and 'TEAM_RADIANT' or 'TEAM_DIRE'
			local remainingPos = RemainingPos[sTeamNameLocal]
			if Utils.HasValue(remainingPos, subVal) then
				local role = tonumber(subVal)
				local playerIndex = PlayerID + 1
				for idx, id in pairs(teamPlayers) do
					if id == PlayerID then playerIndex = idx end
				end
				for index, id in pairs(teamPlayers) do
					if Role.RoleAssignment[sTeamNameLocal][index] == role then
						if IsPlayerBot(id) then
							Role.RoleAssignment[sTeamNameLocal][playerIndex], Role.RoleAssignment[sTeamNameLocal][index] = role, Role.RoleAssignment[sTeamNameLocal][playerIndex]
							if GetTeamForPlayer(PlayerID) == TEAM_DIRE then
								tLaneAssignList[sTeamNameLocal][CorrectDirePlayerIndexToLaneIndex[playerIndex]], tLaneAssignList[sTeamNameLocal][CorrectDirePlayerIndexToLaneIndex[index]] =
									tLaneAssignList[sTeamNameLocal][CorrectDirePlayerIndexToLaneIndex[index]], tLaneAssignList[sTeamNameLocal][CorrectDirePlayerIndexToLaneIndex[playerIndex]]
							else
								tLaneAssignList[sTeamNameLocal][playerIndex], tLaneAssignList[sTeamNameLocal][index] = tLaneAssignList[sTeamNameLocal][index], tLaneAssignList[sTeamNameLocal][playerIndex]
							end
							print('Switch role ok. Team: '..sTeamNameLocal.. ' PID: '..PlayerID..', idx: '..playerIndex..', new role: '..Role.RoleAssignment[sTeamNameLocal][playerIndex])
							print('Switch role ok. Team: '..sTeamNameLocal.. ' PID: '..id..', idx: '..index..', new role: '..Role.RoleAssignment[sTeamNameLocal][index])
						else
							print('Switch role failed: target role belongs to human.')
						end
						break;
					end
				end
			else
				print("Cannot select pos: " .. subVal..' (not available).')
			end

		elseif subKey:match("^!(%d+)pos$") ~= nil and GetGameState() == GAME_STATE_PRE_GAME then
			local x, y = inputStr:match("^!(%d+)pos (%d+)$")
			if x and y then
				print("Swap position for #" .. x .. " to play pos " .. y)
			else
				print("Invalid command format for swapping pos")
				return
			end
			local sTeamNameLocal = GetTeamForPlayer(PlayerID) == TEAM_RADIANT and 'TEAM_RADIANT' or 'TEAM_DIRE'
			local remainingPos = RemainingPos[sTeamNameLocal]
			if Utils.HasValue(remainingPos, y) then
				local role = tonumber(y)
				local playerIndex = PlayerID + 1
				for idx, id in pairs(teamPlayers) do
					if idx == tonumber(x) then playerIndex = idx end
				end
				for index, id in pairs(teamPlayers) do
					if Role.RoleAssignment[sTeamNameLocal][index] == role then
						Role.RoleAssignment[sTeamNameLocal][playerIndex], Role.RoleAssignment[sTeamNameLocal][index] = role, Role.RoleAssignment[sTeamNameLocal][playerIndex]
						if GetTeamForPlayer(PlayerID) == TEAM_DIRE then
							tLaneAssignList[sTeamNameLocal][CorrectDirePlayerIndexToLaneIndex[playerIndex]], tLaneAssignList[sTeamNameLocal][CorrectDirePlayerIndexToLaneIndex[index]] =
								tLaneAssignList[sTeamNameLocal][CorrectDirePlayerIndexToLaneIndex[index]], tLaneAssignList[sTeamNameLocal][CorrectDirePlayerIndexToLaneIndex[playerIndex]]
						else
							tLaneAssignList[sTeamNameLocal][playerIndex], tLaneAssignList[sTeamNameLocal][index] =
								tLaneAssignList[sTeamNameLocal][index], tLaneAssignList[sTeamNameLocal][playerIndex]
						end
						print('Switch role ok. Team: '..sTeamNameLocal.. ' PID: '..PlayerID..', idx: '..playerIndex..', new role: '..Role.RoleAssignment[sTeamNameLocal][playerIndex])
						print('Switch role ok. Team: '..sTeamNameLocal.. ' PID: '..id..', idx: '..index..', new role: '..Role.RoleAssignment[sTeamNameLocal][index])
						break;
					end
				end
			else
				print("Cannot select pos: " .. y..' (not available).')
			end

		elseif subKey == "!sp" or subKey == "!speak" then
			HandleLocaleSetting(subVal)
		else
			print("Unknown action: " .. subKey .. ', command text: '..tostring(inputStr))
		end
	end
end

function HandleLocaleSetting(locale)
	Customize.Localization = locale
	print("Set to speak: ".. locale)
end

-- Initialize a clean, staggered per-slot schedule once we’re allowed to pick.
-- Slots pick at: base + (slot-1)*step + jitter
local function InitPickScheduleOnce()
	if PickSchedule.initialized then return end

	-- Don’t even initialize until basic preconditions are met
	if (GameTime() < 3.0 and not bLineupReserve)
	or X.IsHumanNotReady(GetTeam())
	or X.IsHumanNotReady(GetOpposingTeam()) then
		return
	end

	-- Tweak these three to taste:
	local base  = GameTime() + 3          -- when the *first* bot may pick
	local step  = GetTeam() * 3           -- spacing between slots
	local jitter_min, jitter_max = 1, 3   -- small variability per slot

	local teamPlayers = GetTeamPlayers(GetTeam(), true)
	DraftRngFork(DRAFT_RNG.SCHEDULE)
	for slot = 1, #teamPlayers do
		-- tiny jitter per-slot for a more organic feel
		local jitter = RandomFloat(jitter_min, jitter_max)
		PickSchedule.NextPickAt[slot] = base + (slot - 1) * step + jitter
	end

	PickSchedule.initialized = true

	-- Debug:
	-- print("Pick schedule init @ "..string.format("%.2f", GameTime()))
	-- for i=1,5 do print("slot "..i.." at "..string.format("%.2f", PickSchedule.NextPickAt[i])) end
end

--==============================================================================
-- Think loop
--==============================================================================

local function ThinkBody()
	if GetGameMode() == GAMEMODE_CM or GetGameMode() == GAMEMODE_REVERSE_CM then
		CaptainMode.CaptainModeLogic(SupportedHeroes);
		CaptainMode.AddToList();
	elseif GetGameMode() == GAMEMODE_1V1MID then
		OneVsOneLogic()
	else
		if (GameTime() < 3.0 and not bLineupReserve)
		or X.IsHumanNotReady(GetTeam())
		or X.IsHumanNotReady(GetOpposingTeam()) then
			if GetGameMode() ~= GAMEMODE_TURBO then return end
		end

		-- Initialize schedule once preconditions are OK
		InitPickScheduleOnce()
		-- If still not initialized, we’re waiting on readiness/3s gate
		if not PickSchedule.initialized then return end

		AllPickHeros()
	end
end

function Think()
	if DraftRng == nil then return ThinkBody() end
	-- Customize.Draft_Seed: the seeded stream only while this file thinks,
	-- restored even when ThinkBody errors.
	DraftRngOn()
	local ok, err = pcall(ThinkBody)
	DraftRngOff()
	if not ok then error(err, 0) end
end

--==============================================================================
-- Human chat helper: map human input to unit name
--==============================================================================

function GetHumanChatHero(name)
	if name == nil then return ""; end
	name = name:lower()
	for _, hero in pairs(SupportedHeroes) do
		if heroUnitNames['en'][hero]:lower() == name then
			print('Found hero ' .. hero .. ' for '..name)
			return hero;
		end
	end
	for _, hero in pairs(SupportedHeroes) do
		if string.find(hero, name) then
			print('Found hero ' .. hero .. ' for '..name)
			return hero;
		end
	end
	print('Hero not supported with name: '..name)
	return "";
end

function SelectHeroChatCallback(PlayerID, ChatText, bTeamOnly)
	local text = string.lower(ChatText);

	if GetGameState() == GAME_STATE_HERO_SELECTION and string.len(ChatText) == 2 then
		if Localization.Supported(ChatText) then
			HandleLocaleSetting(ChatText)
		end
	end

	if startsWithExclamation(text) then
		handleCommand(text, PlayerID, bTeamOnly)
	end
end

--==============================================================================
-- Names per team (cosmetics)
--==============================================================================

local playerNameOverrides = { Radiant = {}, Dire = {} }

if Customize then
	for i = 1, #Customize.Radiant_Names do
		if Customize.Radiant_Names[i] ~= nil then
			playerNameOverrides.Radiant[i] = Utils.TrimString(Customize.Radiant_Names[i])
		end
	end
	for i = 1, #Customize.Dire_Names do
		if Customize.Dire_Names[i] ~= nil then
			playerNameOverrides.Dire[i] = Utils.TrimString(Customize.Dire_Names[i])
		end
	end
	-- Pub-style names for every 'Random' slot (no team tag, no pro name, no .OHA suffix).
	if Customize.Human_Like_Names then
		local PubNames = require( GetScriptDirectory()..'/FunLib/pub_names' )
		local side = GetTeam() == TEAM_RADIANT and 'Radiant' or 'Dire'
		local picked = PubNames.Pick(5, GetTeam())
		for i = 1, 5 do
			local cur = playerNameOverrides[side][i]
			if cur == nil or cur == '' or cur == 'Random' then playerNameOverrides[side][i] = picked[i] end
		end
	end
end

local teamPlayerNames = Dota2Teams.generateTeams(playerNameOverrides)

function GetBotNames()
	return GetTeam() == TEAM_RADIANT and teamPlayerNames.Radiant or teamPlayerNames.Dire
end

--==============================================================================
-- Lane assignment plumbing
--==============================================================================

function UpdateLaneAssignments()
	local team = GetTeam() == TEAM_RADIANT and 'TEAM_RADIANT' or 'TEAM_DIRE'

	if GetGameMode() == GAMEMODE_MO then
		Role.RoleAssignment[team] = {2, 2, 2, 2, 2}
		return MidOnlyLaneAssignment
	end
	if GetGameMode() == GAMEMODE_1V1MID then
		return OneVoneLaneAssignment
	end

	if GetGameMode() == GAMEMODE_CM or GetGameMode() == GAMEMODE_REVERSE_CM then
		tLaneAssignList[team] = CaptainMode.CMLaneAssignment(Role.RoleAssignment, userSwitchedRole)
	end

	if GetGameState() == GAME_STATE_HERO_SELECTION or GetGameState() == GAME_STATE_STRATEGY_TIME or GetGameState() == GAME_STATE_PRE_GAME then
		InstallChatCallback(function (attr) SelectHeroChatCallback(attr.player_id, attr.string, attr.team_only); end);
	end

	CorrectPotentialLaneAssignment()
	return tLaneAssignList[team]
end

-- Keep lanes in sync with roles
function AlignLanesBasedOnRoles(team)
	for idx, nRole in pairs(Role.RoleAssignment[team]) do
		if nRole == 1 or nRole == 5 then
			if GetTeam() == TEAM_RADIANT then
				tLaneAssignList[team][idx] = LANE_BOT
			else
				tLaneAssignList[team][idx] = LANE_TOP
			end
		elseif nRole == 2 then
			tLaneAssignList[team][idx] = LANE_MID
		elseif nRole == 3 or nRole == 4 then
			if GetTeam() == TEAM_RADIANT then
				tLaneAssignList[team][idx] = LANE_TOP
			else
				tLaneAssignList[team][idx] = LANE_BOT
			end
		end
	end
end

--==============================================================================
-- 1v1 mode (unchanged logic, with policy-aware fallbacks)
--==============================================================================

local oboselect = false;
function OneVsOneLogic()
	local hero;
	if Utils.IsHumanPlayerInTeam(GetTeam()) then
		oboselect = true;
	end

	for _, i in pairs(GetTeamPlayers(GetTeam())) do
		if not oboselect and IsPlayerBot(i) and IsPlayerInHeroSelectionControl(i) and GetSelectedHeroName(i) == "" then
			if Utils.IsHumanPlayerInAnyTeam() then
				hero = GetSelectedHumanHero(GetOpposingTeam());
			else
				hero = X.GetRandomAvailableHero(GetTeam(), tSelectPoolList[2])
				     or sSelectList[2]
			end
			if hero ~= nil then
				SelectHero(i, hero);
				oboselect = true;
				if Utils.HasValue(WeakHeroes, hero) then
					WeakHeroCount[GetTeam()] = WeakHeroCount[GetTeam()] + 1
				end
			end
			return

		elseif oboselect and IsPlayerBot(i) and IsPlayerInHeroSelectionControl(i) and GetSelectedHeroName(i) == "" then
			local tech = 'npc_dota_hero_techies'
			if X.CanPickHero(GetTeam(), tech) then
				SelectHero(i, tech);
			else
				local fallback = X.GetRandomAvailableHero(GetTeam(), tSelectPoolList[2]) or sSelectList[2]
				SelectHero(i, fallback)
				if Utils.HasValue(WeakHeroes, fallback) then
					WeakHeroCount[GetTeam()] = WeakHeroCount[GetTeam()] + 1
				end
			end
			return
		end
	end
end

function GetSelectedHumanHero(team)
	for _, id in pairs(GetTeamPlayers(team)) do
		if not IsPlayerBot(id) and GetSelectedHeroName(id) ~= "" then
			return GetSelectedHeroName(id);
		end
	end
end

-- End of the module setup: back to the game's random functions (Customize.Draft_Seed).
DraftRngOff()
