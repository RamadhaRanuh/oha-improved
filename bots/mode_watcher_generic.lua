-- Watchers (npc_dota_lantern): a hero channels the hidden ability_lamp_use (1 s, range 200) on one to
-- light it for its team (420 s); channeling an enemy-lit watcher turns it off (120 s).
--
-- Without this file the engine's own watcher mode runs. In 7.42 bots spent about 9% of every game in it,
-- standing at one watcher for up to 100 s and jiggling without ever finishing (seen in headless games
-- 2026-11-20: Kez at x=1100 y=-4300 from 0:00 to 1:47). This mode goes only for watchers that are close,
-- channels ability_lamp_use itself, and gives up on a watcher for a minute when trying does not change it.
--
-- Behaviour flag `fixes`: with the flag off for this team the file returns before defining GetDesire,
-- so the engine's watcher mode stays as it was.
local bot = GetBot()
local botName = bot:GetUnitName()
if bot == nil or bot:IsInvulnerable() or not bot:IsHero() or not bot:IsAlive() or not string.find(botName, "hero") or bot:IsIllusion() then return end
if not require(GetScriptDirectory()..'/FunLib/behavior/flags').IsOn('fixes') then return end

local J = require( GetScriptDirectory()..'/FunLib/jmz_func')
local Customize = require( GetScriptDirectory()..'/Customize/general' )
local Utils = require( GetScriptDirectory()..'/FunLib/utils' )

local USE_RANGE = 180       -- ability_lamp_use cast range is 200
local REACH_LANING = 900    -- during laning, only a watcher this close
local REACH = 1600
local TRY_TIME = 5          -- seconds of trying at a watcher before giving up on it
local MODE_TIME = 25        -- seconds in this mode for one watcher before giving up on it
local BLOCK_TIME = 60
local RESCAN = 10

local Lanterns = {}
local lastScan = -999
local blockedUntil = {}     -- lantern index -> DotaTime
local target = nil
local targetIdx = nil
local tryStart = nil
local tryTeam = nil
local modeStart = nil
local hLampUse = bot:GetAbilityByName('ability_lamp_use')

local function Trace(event, idx, extra)
	if Utils.DebugMode then
		print(string.format('WATCHER team=%d hero=%s t=%d idx=%s event=%s%s', GetTeam(), (botName:gsub('npc_dota_hero_', '')),
			math.floor(DotaTime()), tostring(idx), event, extra or ''))
	end
end

local function IsLantern(unit)
	if unit == nil or unit:IsNull() then return false end
	local name = unit:GetUnitName() or ''
	return name == 'npc_dota_lantern' or string.find(name, 'antern') ~= nil or string.find(name, 'Watcher') ~= nil
end

local function Scan()
	if #Lanterns > 0 or DotaTime() - lastScan < RESCAN then return end
	lastScan = DotaTime()
	for _, unit in pairs(GetUnitList(UNIT_LIST_ALL)) do
		if IsLantern(unit) then table.insert(Lanterns, unit) end
	end
	if #Lanterns > 0 and Utils.DebugMode then
		for i, l in ipairs(Lanterns) do
			local loc = l:GetLocation()
			Trace('found', i, string.format(' name=%s team=%d x=%d y=%d', l:GetUnitName(), l:GetTeam(), loc.x, loc.y))
		end
	end
end

-- Another bot of ours is already at (or channeling) this watcher.
local function AllyOnIt(lantern)
	for i = 1, 5 do
		local ally = GetTeamMember(i)
		if ally ~= nil and ally ~= bot and ally:IsAlive() and GetUnitToUnitDistance(ally, lantern) <= 400 then return true end
	end
	return false
end

local function Suitable()
	local botTarget = J.GetProperTarget(bot)
	if (J.IsGoingOnSomeone(bot) and J.IsValidTarget(botTarget) and GetUnitToUnitDistance(bot, botTarget) < 900)
	or J.IsDefending(bot)
	or J.IsPushing(bot)
	or J.IsDoingRoshan(bot)
	or J.IsDoingTormentor(bot)
	or (J.IsRetreating(bot) and bot:GetActiveModeDesire() > BOT_MODE_DESIRE_MODERATE)
	or bot:WasRecentlyDamagedByAnyHero(4)
	or bot:GetHealth() / bot:GetMaxHealth() < 0.4
	then
		return false
	end
	return true
end

local function Closest()
	local now = DotaTime()
	local reach = J.IsInLaningPhase() and REACH_LANING or REACH
	local best, bestIdx, bestDist = nil, nil, reach
	for i, l in ipairs(Lanterns) do
		if not l:IsNull() and l:GetTeam() ~= GetTeam() and (blockedUntil[i] or -999) <= now then
			local d = GetUnitToUnitDistance(bot, l)
			if d < bestDist and not AllyOnIt(l) then
				best, bestIdx, bestDist = l, i, d
			end
		end
	end
	return best, bestIdx, bestDist
end

local function Block(idx, why)
	if idx == nil then return end
	blockedUntil[idx] = DotaTime() + BLOCK_TIME
	Trace('give_up', idx, ' why='..why)
	target, targetIdx, tryStart, tryTeam = nil, nil, nil, nil
end

function GetDesire()
	if not bot:IsAlive() or hLampUse == nil then return BOT_MODE_DESIRE_NONE end
	Scan()
	if #Lanterns == 0 then return BOT_MODE_DESIRE_NONE end

	-- Stuck guards: trying at the watcher without it changing, or too long in this mode for it.
	local now = DotaTime()
	if target ~= nil and tryStart ~= nil and now - tryStart > TRY_TIME and not bot:IsChanneling() then
		if target:GetTeam() == tryTeam then Block(targetIdx, 'no_change') else
			Trace('done', targetIdx, ' team='..target:GetTeam())
			Block(targetIdx, 'done')
		end
	end
	if target ~= nil and modeStart ~= nil and now - modeStart > MODE_TIME then Block(targetIdx, 'mode_time') end

	if not Suitable() or J.GetEnemiesAroundAncient(bot, 3200) > 0 then return BOT_MODE_DESIRE_NONE end
	local lantern, idx, dist = Closest()
	if lantern == nil then return BOT_MODE_DESIRE_NONE end
	local nEnemy = J.GetEnemiesNearLoc(lantern:GetLocation(), 1200)
	if nEnemy ~= nil and #nEnemy >= 1 then return BOT_MODE_DESIRE_NONE end

	if idx ~= targetIdx then
		target, targetIdx, tryStart, tryTeam = lantern, idx, nil, nil
	end
	return RemapValClamped(dist, REACH, 0, BOT_MODE_DESIRE_VERYLOW, BOT_MODE_DESIRE_MODERATE)
end

function OnStart()
	modeStart = DotaTime()
end

function OnEnd()
	modeStart = nil
	tryStart = nil
end

function Think()
	if J.CanNotUseAction(bot) or bot:IsChanneling() then return end
	if target == nil or target:IsNull() then return end
	if GetUnitToUnitDistance(bot, target) > USE_RANGE then
		bot:Action_MoveToLocation(target:GetLocation())
		return
	end
	if tryStart == nil then
		tryStart = DotaTime()
		tryTeam = target:GetTeam()
		Trace('use', targetIdx, ' team='..tryTeam)
	end
	bot:Action_UseAbilityOnEntity(hLampUse, target)
end

-- Behaviour flag `arbiter` (docs/specs/smarter-bot-behaviour.md 3.2). Flag off: GetDesire stays the function above.
GetDesire = require(GetScriptDirectory()..'/FunLib/behavior/arbiter').Wrap(bot, BOT_MODE_WATCHER, GetDesire)
