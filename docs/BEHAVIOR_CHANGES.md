# Smarter bot behaviour: what changed

This document summarises the behaviour work on the `smarter-bot-behaviour` branch: what each part does, how to switch it on, and what was fixed after playtests. The design and the reasoning behind each stage are in [specs/smarter-bot-behaviour.md](specs/smarter-bot-behaviour.md). The file map is in [ARCHITECTURE.md](ARCHITECTURE.md).

Everything sits behind **feature flags**. With every flag off, the bots behave exactly as plain Open Hyper AI (OHA).

## 1. Why

In games against people, plain OHA bots:

- fight alone, and run only when nearly dead;
- push weakly in the early game, and throw at high ground with all five enemies alive;
- don't close out games when ahead;
- play the same way every game (the same pre-horn spots, the same rune timing), so a person learns them in two games.

Each stage below targets one of these problems and was checked against logs from real human-vs-bot games.

## 2. Flags

Flags are set per team in `bots/Customize/general.lua`:

```lua
Customize.Behavior = {
    Radiant = { arbiter = true, group = true },
    Dire    = { ... },
}
```

A missing table or key counts as off.

**Current base (2026-11-18, kept by eval batches against plain OHA):** `group,fixes,corefarm,roshsafe` for the goal (fixed lineups, where `heropick` does nothing). `heropick` stays in the code as backlog for free drafts (user, 2026-11-18). Since 2026-11-18 match-setup writes `Weak_Hero_Cap = 5` for fixed lineups, so every listed hero is played; batches before that are not comparable. The older recommended set (`arbiter`, `laning`, `group`, `roam`, `humanfeel`, `escape`, section 4a) predates those batches; `arbiter` was inconclusive on the base, and `escape`, `humanfeel`, `laning` and `roam` failed their screens and were removed (below). The fight/run decision is being replaced by a learned policy ([specs/learned-fight-decisions.md](specs/learned-fight-decisions.md)).

| Flag | What it switches on | Main modules |
|---|---|---|
| `arbiter` | Desire tiers, a bonus for the running mode (fewer mode flips), mode-change counting | `behavior/arbiter`, `behavior/desire_tiers`, `behavior/thrash` |
| `group` | Team defence assignments, group pushes, regrouping, high-ground gate and Roshan first, no lone trips into danger | `behavior/group`, `behavior/siege`, `behavior/alone` |
| `learned` | Learned fight/run policy acting on fight calls after 10:00 (parked: lost 1 of 6) | `behavior/decision_log` |
| `noregroup` | With `group`: no regroup walk to the rally point (in test) | `behavior/group` |
| `farmfree` | With `group`: farming is not moved off the enemy half when enemies are missing (in test) | `mode_farm_generic.lua` |
| `fixes` | Bug fixes for the new team (see the commits that added it). Watchers (2026-11-20; since 2026-12-02 for every team, not behind the flag, as a 7.42 fix): own `mode_watcher_generic.lua` instead of the engine mode, which kept bots jiggling at one watcher for up to 100 s (9% of all game time in 7.42 headless games); goes only for close watchers, channels `ability_lamp_use` itself, gives up on a watcher for 60 s after 5 s without a change or 25 s in the mode. Debug line `WATCHER team= hero= t= idx= event=found\|use\|done\|give_up` | several, `mode_watcher_generic.lua` |
| `corefarm` | With `group`: cores (pos 1-3) keep farming instead of joining group walks | `behavior/group` |
| `roshsafe` | Roshan attempts abort when a hero gets low or a hero dies (v2; kept 2026-11-17: 20/32 vs 19/32, Roshan deaths after 30:00 27 to 0) | `behavior/roshsafe`, `mode_roshan_generic.lua` |
| `heropick` | Free-draft picks: each slot takes the pickable role-pool hero with the highest OHA-vs-OHA win rate (ridge logistic regression over all finished games, `npm run herorates`, table `bots/FunLib/hero_win_rates.lua`); counter/synergy only breaks ties within 0.03 (kept 2026-11-18: dr-hp 58/64 = 91%, range 81-96%, +7.3k at 30:00, on fresh seeds 33-64 not used for the fit) | `hero_selection.lua` (PickByWinRate), `FunLib/hero_win_rates.lua` |
| `persona` | Hidden per-game personas for the team's bots (greedy, playmaker, bully, guardian, hothead), drawn by position, at most two per persona. Each scales retreat, farm, team roam, push, defend, rune, ward and Roshan desires; never shown to players (fun vs humans, 2026-11-20) | `behavior/persona`, `behavior/arbiter` (Wrap) |
| `mood` | Moods on top of the persona: a bot tilts after 3 deaths in 4 min or 2 deaths to the same enemy (grudge), calms after 4 min or a feed guard; the team turns cocky (spreads out, delays the end, never after 40:00) or desperate (groups, plays safe) on a scoreboard lead (kills, levels, towers; bots cannot read enemy net worth) | `behavior/mood`, `behavior/arbiter` (Wrap) |
| `smartchat` | Offline all-chat: taunts, revenge, throwbacks of a human's own trash talk, tilt lines, flaming its own team, fight and team-mood lines, and replies to every human all-chat message by intent, persona, mood and the human's heat. Replaces X.SetTalkMessage for the team. Trash_Talk_Level 3 adds the harsh lines; user lines in `Customize/trash_talk.lua`. Tests: `npm test` | `behavior/talk`, `behavior/talk_text`, `behavior/talk_lines`, `ability_item_usage_generic.lua` |
| `lasthit` | Laning last hits and denies before 12:00: a per-creep damage timeline, hits timed to land when the creep is killable (queued with a delay when the window opens between script runs), denies below 50% health, holding in range for a creep about to be killable. Replaces team roam's old last-hit grab. Kept 2026-11-21: 5v5 last hits +2.4 per hero at 10:00, denies +5.8 (16 fixed lineups vs the release flags); in the release set | `behavior/lasthit`, `mode_team_roam_generic.lua`, `behavior/arbiter` |
| `buyback` | Late-game buybacks (in test, 2026-11-21). Replaces OHA's buyback decision, whose ancient case compared `ancient:GetHealth() < 0.8` (absolute hp) and never fired. Buys back when an enemy hero is at our ancient; after 20:00 when 2+ enemy heroes are in our base and fewer of us are alive there; after 30:00 for an ally fight (2+ v 2+) not lost on numbers, near our ancient or with a ready TP (at most 2 per 20 s). Needs 20 s of respawn left (10 s for the ancient, 30 s for a fight). After 30:00 or level 20, build purchases keep the buyback cost in hand. Why: in the human lobbies of 2026-11-20 the bots lost two 60-minute games holding 5-18k gold each | `behavior/buyback`, `ability_item_usage_generic.lua`, `item_purchase_generic.lua` |
| `teamitems` | No duplicate team items (in test, 2026-11-21; Lotus Orb added as a family 2026-12-07: two bots finished Lotus in 2 of 3 lobbies of 2026-12-06, and Lotus was the flag's own first support alternative): when a bot starts Shiva's, Pipe, Guardian Greaves / Mekansm, Crimson Guard, Vladmir's, Assault, Spirit Vessel or Veil and a teammate owns one or started one first, it takes the first alternative it does not own or plan (supports: Lotus, Aeon Disk, Glimmer, Force Staff, BKB, Wind Waker; cores: BKB, Aeon Disk, Linken's, Lotus, Force Staff), or drops the item. Why: three bot supports had Shiva's in each lost human lobby of 2026-11-20 and none had BKB | `behavior/teamitems`, `item_purchase_generic.lua` |
| `smoke` | Team smoke ganks (2026-12-02; guardrail pass, not a proven gain: ev-742a-smoke2 19/32 vs rel2+rel3 27/48, gold at 30:00 -1.1k (-3.6k to +1.5k), paired wins +0; 106 casts and 39 smoke kills in 32 games, a smoke kill in 23 of them; in the release config since 2026-12-03, for human games): from 10:00 to 35:00, a plan is rolled about every 30 s (45%, 65% with a playmaker or hothead persona) when a support carries a smoke in slots 0-8 (main inventory first; no swap of the team moves the smoke out of slots 0-5, and a backpack item swaps in for a ward or dust only when no cheap item can go instead), 90-150 s after the last plan, with no base or forced defence and nobody at Roshan. Target: an enemy seen in the last 10 s, alone (no other enemy within 1500), away from enemy towers and base, picked by weighted chance (isolation, our side of the map, low health, low level). Squad: both supports and the closer of pos 3 / pos 2 (3-4, never pos 1, 60%+ health). They gather out of sight on the way, the holder swaps the smoke in and orders the cast in the same think (the engine undid a lone swap within a frame) when 3+ are within 1200 and no enemy hero or tower is within 1300, they walk to the target together and attack it once seen within 900. Aborts on 35 s without contact, the target unseen 12 s, a member under 40%, 2+ more enemies than squad, a defence or Roshan. OHA's own smoke cast (pre-horn, ROAM/GANK with 2 allies, Roshan) and the 15 s backpack swap are off for the team. Why: OHA's pos 5 buys smoke but cast it once in 32 games (ev-v2-base4); the user wants bots that find kills with smoke and are less predictable. The earlier `roam` smoke gank (removed 2026-11-17) took any nearby ally, carries included. Squad members do not push during a plan (push desire capped at LOW) | `behavior/smoke`, `mode_team_roam_generic.lua`, `ability_item_usage_generic.lua`, `aba_global_overrides.lua`, `aba_push`, `behavior/arbiter` |
| `bank` | Spend the bank after the build (2026-12-03; 4 `--shortbuild` smoke games pass, no eval possible headless; in the release config since 2026-12-03, for human games). Once a bot's purchase list (`sBuyList`) is done, it picks the first item of a short pool for its position that it does not have, never started and never sold, and that no teammate holds as a team aura (`teamitems`' families): pos 1 Shard, BKB, Aghanim's Blessing, Satanic, Butterfly, Abyssal (melee) / Bloodthorn (ranged), Skadi, Heart, Moon Shard, Travel Boots 2; pos 2 and 3 the same idea with Refresher, Scythe, Octarine, Assault, Shiva's, Lotus, Pipe; supports Shard, BKB, Glimmer, Force Staff, Lotus, Pipe, Blessing, Aeon Disk, Scythe, Octarine, Travel Boots 2, Moon Shard. Starts it only with the item's cost plus a reserve (buyback cost + net worth / 40) in hand; OHA's own component buying builds it. With all six main slots full it sells, at the fountain and at most once a minute, the cheapest main item that is under 70% of the new item's cost and is not protected (TP, wards, gem, BKB, Aghanim's, moon shard, boots, Blink, a pool item, an item the bank bought, a component of the new item). Each pool item is started at most once a game, so nothing is re-bought after a sale. Shard is bought directly; a held moon shard is swapped into the main inventory and eaten by the bot. No Divine Rapier. Why: in the human lobbies of 2026-11-20 (FretBots bonus gold) each bot team ended with 48-66k unspent gold, 10-13k per bot, because nothing is bought after the build. Test hook `--shortbuild` ([TESTING.md](TESTING.md)) | `behavior/bank`, `item_purchase_generic.lua` |
| `ultfight` | Use the ultimate in fights (2026-12-03; kept on the keep rule, not a proven gain; in the release config since 2026-12-03, for human games: ev-rel12-ultfight 17/32 vs ev-rel12 16/32 at the same time, paired wins +3 points (-21 to +27), gold at 30:00 +0.2k (-2.2k to +2.6k); 22 ULTFIGHT casts per game (herorule 307, lastgasp 223, teamfight 179 in 32 games), 0 errors). `lastditch` (defensive items before death) was evaluated with it and not kept: 15/32, -3 points, -0.1k; code on wt/lastditch with a nil-position fix (2786fb4). `groupsafe` (no group defend/push floors and no regroup walks for low-HP bots, forced retreat at low HP) was evaluated on top of the 13 release flags and not kept: ev-rel13-groupsafe 15/32 vs ev-rel13 15/32, paired wins +0, gold -0.4k; low-HP defend/push deaths fell 25% and team-roam deaths 18%, but total deaths stayed the same (55.3 vs 54.5 per game): 72% of deaths came after its forced retreat, so the bots were already caught; code on wt/groupsafe (d60f246). `earlydef` (one defensive item earlier in every build: glimmer/force for supports, BKB/blade mail for cores, BKB inserted where missing) was worse: ev-rel14-earlydef 12/32 vs ev-rel14 19/32 at the same time, paired wins -22 points (-45 to +1), -16 vs ev-rel14+ev-rel13; gold at 30:00 -1.7k; our deaths up 52.6 -> 57.7 per game. Dropped; code on wt/earlydef (e1f15cf). `closeout` (high ground opens on an estimated 8k+ lead, a running window holds at allies>=enemies while 6k+ ahead, the team gathers at the high-ground lane instead of farming or Roshan) did not close faster: ev-rel15-closeout 16/32 vs ev-rel15 15/32, paired wins +3 (-21 to +27), -1 vs rel13-15 pooled; games led by 5k+ at 30:00 went 8.1k -> -2.2k at 45:00 (baselines 8.4-10.0k -> 1.8-7.0k), won 8/11 vs 20/24 pooled, wins no shorter (51.7 vs 49.6-56.2 min). Dropped; code on wt/closeout (a28f762). Why: in 80 bot-vs-bot 7.42a games, 65% of deaths at level 6+ with the ult off cooldown had no ult cast in the last 10 s (crystal_maiden 198/244, faceless_void 156/176, witch_doctor 123/133, zuus 107/124), and 44% of heroes within 1200 of an enemy kill with the ult ready never cast it; most ults wait for jmz `IsInTeamFight` (2 heroes in attack mode), open for the losing side in 9% of its deaths. Three parts. **teamfight**: while the team's hero ability scripts run (`SkillsComplement` in `AbilityUsageThink`, `J.UltFightScope`), `IsInTeamFight` is also true for a small fight: 2+ real enemy heroes within min(radius, 1200), the bot in attack or retreat mode or another ally hero in attack mode within the radius, and one of those enemies in attack range of the bot or having damaged it or an ally near it in the last 3 s. Mode, item and minion code keep the original test. **lastgasp**: before the hero script, a bot at level 6+ under 30% health, hit by a hero in the last 2 s, with a real enemy hero within 700, not invisible, channelling or casting, casts a castable ult by its behaviour flags: unit target on the lowest-health enemy hero in range (Oracle's False Promise on itself), point on the best enemy cluster in range, no target when an enemy is inside its radius. Skipped: passive, toggle and vector ults, self-movement escapes and choice ults (Ball Lightning, Relocate, Astral Step, Hookshot, Fire Remnant, Replicate, Rearm, Invoke, Spell Steal, Sunder, Duel, Life Break, Culling Blade, Psionic Trap, Fiend's Gate, Solar Guardian, Techies). At most one order per 1.5 s; the hero script is skipped in the think that ordered it. **herorule** (`BotLib`): Freezing Field on 2+ enemy heroes in its radius while retreating too, unless an enemy tower is within 750; Chronosphere on 2+ enemies in its area with an ally hero within 1200; Thundergod's Wrath under 28% health when hit with an enemy within 1600, on any visible enemy it kills (even when an ally could), on 2+ visible enemies under 40%, or in a fight with 2+ enemies within 1600 (the old retreat test compared `GetRespawnTime`, which only holds once dead); Death Ward without waiting for Cask and Maledict, on 2+ enemies in reach in a fight and on a fighting target over 300 health whatever the ally count; Finger of Death in a fight on the enemy it takes half or more of the health from (was: a sure kill); Stone Gaze on 2+ enemies within 900 facing her within 90 degrees in a fight, or 1 when under half health and hit (was: a real hero in attack range facing within 50 degrees); Unleash in a fight on any enemy hero within 500, not only cores; Dream Coil when retreating with 2+ enemies in its area within 700 and a hero hit in the last 3 s (was: 3+ enemies, at most 1 ally, no ally tower, away from the ancient); Io's Relocate not ordered while not castable. Shadow Shaman unchanged: Mass Serpent Ward is cast (18 times in one game of the 2026-12-02 smoke runs), so its 96% "never cast" reading is not a missing cast path. Debug line `ULTFIGHT team= t= hero= ability= why=teamfight\|lastgasp\|herorule enemies= allies= hp=` | `behavior/ultfight`, `jmz_func.lua` (`IsInTeamFight`), `ability_item_usage_generic.lua`, 8 `BotLib` hero files, `hero_wisp.ts` |
| `harass` | One right-click on the enemy laner between last hits, before 10:00, when no creep is about to die and the trade is safe (2026-12-04; guardrail pass, not a proven gain: ev-rel16-harass 17/32 vs ev-rel16 10/32 at the same time, paired wins +22 points (-3 to +46), +7 (-12 to +26) vs rel13-16 pooled 59/128; gold at 10:00 +0.3k (-0.4k to +0.9k), at 30:00 +1.5k (-0.9k to +3.8k); deaths before 10:00 8.2 vs 8.0; team last hits at 10:00 111 vs 106; 22.5 HARASS hits per game, mostly ranged mids. Off unless configured) | `behavior/harass`, `behavior/harass_rules`, `mode_team_roam_generic.lua`; CSREC `hd` (hero damage) in `tools/match_recorder.lua`, both teams |
| `posfit` | Free-draft picks fit the position (2026-12-04; guardrail pass, not a proven win gain: free-draft evals dr-rel13-posfit 16/32 vs dr-rel13 15/32 and dr-rel13b-posfit 19/32 vs dr-rel13b 23/32, pooled 35/64 vs 38/64, paired wins +3 and -12 points (both inconclusive); gold at 10:00 +0.7k (+0.0k to +1.4k) and +0.2k, at 30:00 +2.3k and -0.7k; misfit picks 29% -> 0% (mids 28% -> 0%), 19 distinct mids vs 28, top mid 14% of picks. Off unless configured). For the flagged team's bot picks: a position's pool keeps only heroes with weight >= 50 for it (`aba_hero_pos_weights`; plain OHA keeps a hero when its weight beats `RandomInt(5, 50)`), plain OHA's pool if fewer than 6 are left; the score is counter + synergy + (weight - 50) / 25 + a random 0-2 (plain OHA only scaled the counter score by weight/100, so fit did nothing before the enemy had picked), then the top-5 fuzz, or `heropick` over the same filtered list; the weight is that of the slot's real position (the pick-order shuffle moves roles between slots; plain OHA used the slot number). Mid: a melee hero needs a pos-2 weight of 60, or 75 when the enemy's guessed mid is ranged (the picked enemy hero with the highest pos-2 weight >= 60 that is also its best position; the enemy's real positions are in its own Lua state; in dr-gfc* the guess named a hero in 32% of mid picks, right 80%, ranged/melee right 90%). Why: in dr-gfc, dr-gfc-draft, dr-gfcr, dr-gfcr-b (448 drafts per position, true positions from `DRAFTPICK`; MATCHREC's lineup is in slot order, which is the position in only 52% of slots) 27% of mids had weight < 50 and won 36% vs 55%; pos 5 misfits won 41% vs 55%; a melee mid against a ranged mid had 34.6 vs 40.7 last hits at 10:00 and won 45%. No post-draft position swap (see the flag's hand-off). Debug lines `POSFIT`, `POSFITPOOL` ([TESTING.md](TESTING.md)); `npm test` models pools and variety | `hero_selection.lua`, `behavior/posfit` |
| `wards` | Vision for human lobbies (2026-12-04; guardrail pass, positive but not proven: ev-rel17-wards 17/32 vs ev-rel17 12/32 at the same time, paired wins +16 points (-4 to +36), gold at 30:00 +2.1k (-0.5k to +4.8k), at 10:00 -0.1k; our deaths 55.3 vs 60.2 per game in the baseline; 35.6 sentries, 29 DEWARD and 3.3 enemy wards killed per game; ward-mode deaths 46 vs 42 (plain OHA) in 32 games; 17.5 distinct observer spots per game (plain OHA 14.3), top spot in 12 of 16 games per side (plain OHA 16 of 16). The bot API does not list invisible enemy wards (WARDSEE always 0), so the WardCheat branch never fires. In the release config since 2026-12-04, for human games; meant for the bot team humans play against, who ward deep and deward). Plain OHA: only pos 4/5 ward, sentries only re-cover our own dewarded spots, nothing hunts an enemy ward, and the same observer spots come up every game (ev-rel13..16, 128 games: the most used spot per side in 92% / 80% of games). For pos 4/5 of the flagged team, as plans in ward mode ahead of OHA's own choice (0.8, at most 35 s, ended by retreat, health under 50%, a visible enemy hero within 1200, a hero hit in the last 3 s, a team fight or attack mode): **deward** with a sentry near a `group` push or defence (a spot within 1000 of the walk to the target), near a likely fight after 8:00 (3+ allies within 2000 and an enemy seen within 2500 of them), and a **tower check** every 2-3 min after 8:00 (one bot at a time: our lowest tower in the lane the enemy pressures, else our nearest T1/T2; a spot within 1600 of it); the target is an enemy ward from `GetUnitList(UNIT_LIST_ENEMY_WARDS)` that we cannot see (WardCheat, below), else the likely spot (every observer spot of both teams' lists in `aba_ward_utility`) nearest the area, skipping spots under our sentry (900), checked by the team in the last 3 min, with 2+ enemy heroes seen within 1200 or near an enemy tower; after planting, the bot attacks what the sentry reveals for up to 8 s. **Observer on the approach** of a push or defence (bot within 3000, no allied observer within 1600). **Observer spots** drawn by weighted random (behavior/rng, real-time seeded) among OHA's available spots plus the pooled spots of both teams within 3000: situation value (push/defend approach x3, Roshan pits after 15:00 x2, enemy half x0.5, enemy third only when 5+ kills ahead or pushing), recency (a spot used in the last 8 min x0.15-0.6, earlier this game x0.6), distance cost; offset up to 150 onto passable ground; before the horn any of our 4 game-start spots. **Every bot** (team roam, 0.65) attacks a revealed enemy ward within 800 when safe (health 40%+, same safety, not near an enemy tower). **Sentry stock**: pos 4/5 keep 2 sentries after 8:00 when gold covers the sentry plus 200 (or the buyback reserve), only while fewer than 6 non-ward items fill slots 0-8; an empty main slot takes the best backpack item (`Refill`, debug line `WARDREFILL`). Why (2026-12-07): the engine keeps a bot's wards in the main inventory (a ward swapped to the backpack was back within 15 s, smoke-wardswap), so an unlimited stock left Glimmer / Force Staff in the backpack of 5 of 6 supports in the 2026-12-06 human lobbies. **WardCheat** (`Customize.Behavior.WardCheat`, or per team `Customize.Behavior.Radiant.WardCheat`; default true): plans may use listed enemy wards our team cannot see, a deliberate cheat for the user's own lobbies; it only does something if the API lists such wards (WARDSEE says). The FretBots server vscript (`Entities:FindAllByClassname`) sees every ward but has no easy channel to the bot scripts; not built. 2026-12-11: the 12-10 lobbies still ended with a ward in a main slot over a real backpack item (WD observer over Force Staff + Glimmer, Dazzle sentry over Tranquils): a plan's SwapIn pushes the cheapest main item out, OHA's stow needs an empty backpack slot, and a script swap back does not hold (the engine put the ward back within a second, 13 of 14 in smoke-wstow5). Now Refill sells such a ward at the fountain after 20 s (backpack item worth 400+), and OHA's own pos 4 sentry / pos 5 observer buys wait for `RoomForWard` (fewer than 6 items worth 400+); smoke-wsell2: sold at 38:18, Headdress back in main, no rebuy. Debug lines `WARD`, `WARDSEE` (every team), `WARDCHEAT`, `WARDPLAN`, `DEWARD`, `WARDKILL`, `WARDSLOTS`, `WARDREFILL`, `WARDSELL` ([TESTING.md](TESTING.md)) | `behavior/wards`, `behavior/wards_rules`, `behavior/ward_trace`, `mode_ward_generic.lua`, `mode_team_roam_generic.lua`, `item_purchase_generic.lua`, `aba_ward_utility.lua` (`GetAllSpots`, `GetGameStartAllSpots`), `behavior/group` (`PlanTarget`) |
| `spells` | React to enemy spells that counter bots (2026-12-07; guardrail pass, off unless configured: ev-rel18s-spells 8/16 vs ev-rel18s 8/16 at the same time (16 games per batch, user rule for the night), paired wins +0 (-38 to +38), gold at 30:00 +0.2k (-4.1k to +4.4k), at 10:00 +0.5k; team deaths 889 vs 856 (+2 per game), deaths after Freezing Field 34 -> 19 and after Chain Frost 14 -> 8). A team-roam bid (`roamSub` spells; 0.99 for hard dodges, 0.95 for soft; personas, moods and the lane cap leave it alone) wins while the bot stands in a spell, then hands back. **leave**: area debuffs carried only inside the area (hard: Pit of Malice, Static Storm, Freezing Field, Epicenter, Mystic Flare; soft: Firestorm, Sand Storm, Shrapnel, Upheaval, Macropyre, Magma, Chaos Meteor burn) and enemy GetAvoidanceZones (EMP, Sun Strike, LSA, Torrent, Split Earth, Static Storm). Exit away from the centre: the zone, the caster for caster-centred spells, the caster's facing ray at the first scan for cast-at-a-point areas, else away from enemies; a guessed exit point is fixed and the bid stops once it is reached. Soft areas are left only in a fight (2+ enemy heroes within 1200, 3+ before 10:00) or below 50% hp, and accepted after 2 dodges in 20 s (user: a bot pushing into a Sand Storm must not walk in and out). **keepout**: where a bot carried a stationary hard debuff stays a team-wide keep-out spot for a few seconds (Pit 6 s). **spread**: a Chain Frost in flight at the bot or an ally within 1200 (or an ally slowed by it): walk away from allied heroes and creeps within 650. **wall**: an enemy Wall of Replica (a chain of r=200 zones) within 450: step back on the bot's own side. No dodge while magic immune, stunned, rooted, hexed or channelling, or (not at the wall) when an enemy hero under 25% hp is within 700 and the bot is above 35%; one dodge lasts at most 4 s, then 1.5 s cooldown. Spell lineup pair 9 (games 33-36), 8 games each, release flags with vs without: Wall crossed again 39% -> 24% of hit bots (time slowed 8.3 -> 4.6 s), Pit rooted again 63% -> 50%, Chain Frost hit twice 16% -> 12%, team deaths 453 -> 426, wins 5/8 both, gold at 30:00 -1.0k vs -3.3k (inconclusive). Why: the spell smoke games of 2026-12-07 (plain behaviour) and the user's lobby reports (bots fight their replicas, stand in Pit, do not spread from Chain Frost). Debug lines `SPELLDODGE` (start / end / accept / skip why= / lost mode=); traces `SPELLMOD`, `SPELLZONE`, `SPELLLINE`, `SPELLPROJ`, `SPELLUNIT` (behavior/spell_trace, every team) | `behavior/spells`, `behavior/spell_trace`, `mode_team_roam_generic.lua`, `behavior/arbiter` |
| `blink` | Chase blink (2026-12-08; guardrail pass, off unless configured: ev-r19-blink 9/16 vs ev-r19 7/16 at the same time, gold at 30:00 +2.7k (-2.0k to +7.5k), at 10:00 +0.0k; Blink casts 1029 vs 952). The BLINK trace (dat-blink1, 8 games: 489 samples while chasing a hero 400-1600 away with Blink ready, 67 cast) showed the chase blink held back by the item loop's own gate while the bot walks to cast a spell (`IsUsingAbility`, 119) and by the target just beyond Blink range (107). With the flag a target up to 350 beyond Blink range is blinked toward at full range (chase samples `far` 168 -> 129, `cast` 126 -> 151), and while the bot only walks to cast, Blink is considered and pushed on top so the spell order resumes (only 3 pushes in 16 games: most walk-to-cast cases also have queued actions). Debug `BLINK team= hero= t= target= dist= mode= why=` (every team) | `ability_item_usage_generic.lua` |
| `saveitems` | Escape items to survive (2026-12-08, user backlog; guardrail pass on top of `spells`, off unless configured: ev-r19-save 8/16 vs ev-r19-spells 7/15 at the same time, gold at 30:00 +1.3k (-2.4k to +5.1k), +2.4k adjusted for the 10:00 lead). Eul's / Wind Waker on self after a burst (>= 30% max hp lost in 2 s, below 45%, enemy hero within 900) or under a hard root (Pit ensnare, Cold Snap, Frostbite, Overgrowth, Searing Chains, Naga / Meepo nets) below 60%; Force Staff / Hurricane Pike on self towards the exit of a `spells` hard dodge when facing it. 17 uses in 16 games (Eul's 6, Force 11). Ally saves stay with OHA's Force Staff logic. Debug `SAVEITEM` | `behavior/saveitems`, `ability_item_usage_generic.lua` |
| `lhsafe` | Last hits yield to retreat (2026-12-08; tested, no effect, parked off: ev-r20-lhsafe vs ev-r20 at the same time, deaths before 10:00 6.9 vs 6.8 per game (new - old 1.9 both), last hits at 10:00 new - old +15 vs +20, gold at 30:00 -2.2k (-5.2k to +0.8k), wins 9/16 vs 7/16; 2880 LHSAFE yields. The last-hit bid seen before early deaths was a correlate, not the cause): no `lasthit` bid while retreat's raw desire is >= 0.5 or below 35% hp with an enemy hero within 700. Why: release-flag team dies 7.7 vs 5.8 per game before 10:00 in headless games, 48% of those deaths with a 0.9 last-hit bid in the last 7 s, half of them with retreat >= 0.5 (docs/specs/overnight-2026-12-07.md). Debug `LHSAFE` | `behavior/lasthit`, `mode_retreat_generic.lua` |
| `hornsafe` | No river rune fight at the horn (2026-12-11; with `lanesafe`, guardrail pass, in the release config for human lobbies: 15-min screens ev-r21-safe vs ev-r22-base at the same time, 16 games each, gold at 15:00 -0.8k (-2.8k to +1.2k), at 10:00 -0.1k, new-team deaths before 10:00 89 vs 123). The bots that walk to a river power-rune spot before the horn (Radiant: not bottom lane; Dire: not top lane) wait at a hold spot on their own side instead (Radiant -3457,650; Dire 2735,-1155); river power spots are not taken before 0:30 unless the bot is within 600 of the rune with no enemy hero in sight within 1600 of it; the pre-horn rule "more enemy heroes in sight than allies within 1200: retreat 0.9" holds until 0:30. Why: in all three human lobbies of 2026-12-10 the humans took the river rune at 0:00 with 5 heroes and killed 2-3 bots there between 0:00 and 0:20 (7 of 36 deaths before 10:00). Plain OHA never does this, so a headless test only checks it costs nothing. Debug `HORNSAFE` | `mode_rune_generic.lua`, `mode_retreat_generic.lua` |
| `lanesafe` | Leave the lane before a kill combo (2026-12-11; guardrail pass with `hornsafe`, see there; 709 LANESAFE starts in 16 games). In the laning phase below 50% health: when the enemy heroes in sight within 1400 can deal at least our health in 4 s (`GetEstimatedDamageToTarget`, summed) and we cannot kill one of them in 2 s in attack range, retreat bids 0.95 for 3 s (above the 0.9 last-hit bid), and the laning-phase cut of -0.75 (no hero hit us in 3 s) is off for 8 s after. Why: in the 2026-12-10 lobbies 12 of 29 deaths before 10:00 (horn excluded) came after the bot stood in lane below 40% health for 15-40 s; the -0.75 cut kept retreat near 0.1 while two humans stood next to it. Debug `LANESAFE` | `mode_retreat_generic.lua` |

**Hero-script fixes for every team (2026-12-03, not behind a flag, plain OHA included):** the bug fixes of the former flags `herofix` (wt/herofix3) and `herofix2` (wt/herofix4), checked against the 7.42 hero files. They were inconclusive as A/B flags (herofix 15/32, -1.6k; herofix2 stopped at 7/16): a fix both teams would want cannot be measured by the new-vs-old test, so they now ship for both teams. Each one removes a script bug:
- `lone_druid`: keeps his items. `item_purchase_generic.lua` dropped every carry item to the bear (and bought nothing while an enemy hero was within 1000) and skipped items the bear held; the hero buys the `pos_1` list instead of the two-body `pos_1_w_bear` list. The bear is still summoned (3 wins of 104 games before).
- `kez`: Raven's Veil (enemy hero within 700) or Grappling Claw to a tree or enemy creep towards the escape point when retreating, ahead of the laning early return (no escape cast in retreat before).
- `hoodwink`: Scurry when retreating with an enemy hero within 800, without the `IsFacingLocation(escape, 30)` gate that kept it from ever being cast (0 casts in 106 games).
- `phantom_assassin`: retreating under 50% hp with an enemy hero within 800, Phantom Strike to the unit nearest the escape point that is farther from the enemies; Blur under 50% hp with an enemy within 1000, towers or not; the escape Strike no longer waits for no attacking allies.
- `axe`: Culling Blade threshold from the ability's `damage` (275/375/475) plus `special_bonus_unique_axe_5` (+150). It was 250/350/450 plus `sTalentList[5]`, which is +15 Strength; reach cast range + 250, regen counted over cast point and walk-in, lowest hp target first.
- `puck`: the Dream Coil pickoff counted the bot's allies as the target's, so "target alone" never held; it now counts the other enemy heroes near the target and fires for 2 or more allies chasing a lone runner.
- `tidehunter`: core lists (pos 1-3) buy Phase Boots before Soul Ring (Phase Boots came at 25 min).

Not ported: the herofix Acorn Shot lane-harass branch (tuning, never fired in its smoke) and the herofix2 override-lane last-hit stand for primal_beast/kez (tuning, fed lane deaths in its first smoke); both stay on their branches. Debug line `HEROFIX team= t= hero= fix=kez_escape|hoodwink_escape|pa_escape|axe_cull|puck_coil|ld_items` (`ability=` for kez and PA), at most once per 5 s per fix (10 s for `ld_items`, printed where the old code would have dropped items). Tidehunter's order shows in the `ITEM` lines.

**Tested and removed (2026-11-16, 32-game eval batches against `group`):** `bail` (group roles dropped below 55% health; 13/32 vs 18/32), `yield` (retreat outbids attack and group modes below 45% health; 14/32 vs 15/32), `siegecut` (a hero lead alone no longer opens high ground; 15/32 vs 17/32). How changes are tested and judged: [TESTING.md](TESTING.md).

**Tested and removed (2026-11-17, screens on the base `group,fixes,corefarm` against the pooled baseline, gold at 30:00, all Gold FAIL):**
- `fight` (−5.9k): one shared fight state per engagement (engage, hold or disengage), one focus target and an initiator; it replaced Valve's attack mode for every hero. Module `behavior/fight`, removed.
- `retreat` (−3.9k): retreat rules tied to the fight state (`fight_outnumbered`, `fight_disengage`, `fight_survive`, `fight_lane_burst`, `too_deep`), evasive-maneuvers and tower-dive exceptions, and cancelling a TP into a lost fight (item-usage hooks into `behavior/tpcancel`).
- `farm` (−3.3k): supports stacking camps in the laning phase, and jungling after repeated lane deaths. Module `behavior/jungle`, removed; the stacking part of `behavior/camps`, removed.

All three had already lost the bot-vs-bot games of 2026-11-15 (section 4a). Kept for the remaining flags: `behavior/tpcancel` (`roam`: counter-gank TPs skip a lost fight; removed with `roam`, below) and the camp list in `behavior/camps` (`humanfeel`: camp block; removed with `humanfeel`, below). Sections 3 to 4a below keep their history.

**Tested and removed (2026-11-17, screen `sc-gfcr-escape` on the base `group,fixes,corefarm,roshsafe` against the pooled baseline):** `escape`, Gold FAIL: gold at 30:00 −2.2k (range −4.1k to −0.2k), −2.5k adjusted for the 10:00 lead (+0.2k at 10:00). It walked retreating bots home along a route away from the chasing enemies (a scripted `Think` in `mode_retreat_generic.lua`); without it the engine walks straight to the fountain. Module `behavior/escape`, removed. The fountain guard in retreat (section 4a) now runs for `arbiter` only. Alone against plain OHA it had won 15/31 on 2026-11-16.

**Tested and removed (2026-11-17, screen `sc-gfcr-humanfeel` on the base `group,fixes,corefarm,roshsafe` against the pooled baseline):** `humanfeel`, Gold FAIL: gold at 30:00 −3.3k (range −6.2k to −0.4k), already −0.9k at 10:00 (range −1.6k to −0.2k), so the harm started in the laning phase. It gave each game one pre-horn plan (standard, feint, bounty steal, ambush or camp block) with per-bot spot jitter and timing, through a desire and a scripted `Think` in `mode_rune_generic.lua` before 0:00; without it the rune mode runs as it did with the flag off. Modules `behavior/prehorn` and `behavior/camps` (its only user was the camp block), removed. Kept: `behavior/rng`, the per-game random generator, which `behavior/decision_log` (`learned`) uses for its explore roll. The pre-horn retreat rule in `mode_retreat_generic.lua` (reason `prehorn`) runs for every team and stays. Alone against plain OHA it had won 5/10 on 2026-11-16.

**Tested and removed (2026-11-17, screen `sc-gfcr-laning` on the base `group,fixes,corefarm,roshsafe` against the pooled baseline):** `laning`, Gold FAIL: gold at 10:00 −1.2k (range −1.8k to −0.6k), clearly negative in the laning phase where it acts; −2.1k at 30:00 (range −5.3k to +1.1k). With Valve's laning Think kept, it set a flat laning desire, ran lane trades and step-outs from harass as team-roam bursts, had the supports pull camps and pick lotuses, kept a support helping its core for 3 s in the laning phase, and let the retreat creep-aggro rule, the retreat and farm anti-chase rules and jmz `CheckBotIdleState` skip a bot during a burst (`bot.laningHoldUntil`). Modules `behavior/laning`, `behavior/pull` and `behavior/lotus`, removed; no other flag used them. Without it the laning, team roam, retreat and farm modes run as they did with the flag off. It had been neutral in the bot-vs-bot games of 2026-11-15 (section 4a).

**Tested and removed (2026-11-17, screen `sc-gfcr-roam` on the base `group,fixes,corefarm,roshsafe` against the pooled baseline):** `roam`, Gold FAIL: early-stopped at 30/32 with gold at 30:00 −2.8k (range −4.8k to −0.8k), −0.4k at 10:00, so the harm came after the laning phase, where it acts. It sent a squad to gather, smoke and gank a lone visible enemy away from its towers (10:00 to 40:00), and had a healthy bot with a ready TP join an ally fighting at one of our towers when that evened the numbers (skipping a TP into a lost fight); both ran as desires and scripted `Think`s in `mode_team_roam_generic.lua`. Modules `behavior/gank` and `behavior/tpcancel` (its only user was the counter-gank TP), removed; no other flag used them. Without it team roam runs as it did with the flag off. Alone against plain OHA it had won 3/9 on 2026-11-16, and its earlier screen on `group,fixes,corefarm` was −1.7k (inconclusive).

### Match tooling

Run these from `typescript/`:

```
npm run match -- play arbiter,group   # human-vs-bot: flags on both teams, debug prints on
npm run match -- play none             # plain OHA baseline
npm run match -- reset                 # restore general.lua and utils.lua (do this before committing)
```

To record a game, load the recorder from the in-game console:

```
sv_cheats 1; script_reload_code bots/tools/match_recorder
```

It records human-played heroes and K/D/A as well.

Every `npm run match` setup also turns on the fight decision log (`FIGHTDEC` / `FIGHTOUT` lines for every bot on both teams). Add `--explore=0.03` for data-collection games. Add `--draft` for a free draft: both teams pick their own heroes with plain OHA's drafting, and `Customize.Draft_Seed = ceil(game/2)` makes both drafts reproducible (all random draws in `hero_selection.lua` come from streams seeded with the seed, the team and the decision; [TESTING.md](TESTING.md) "Drafting changes" says what still varies); the new team is Radiant on odd games and Dire on even games. `npm run decisions` builds `datasets/fight_decisions.csv` from the logs. See [specs/learned-fight-decisions.md](specs/learned-fight-decisions.md).

## 3. The modules

All modules are TypeScript in `typescript/bots/FunLib/behavior/`, compiled to Lua in `bots/FunLib/behavior/` with `npm run build`. Every module is called under `pcall` from the mode files. An error prints once as `BEHAVIOR_ERROR <module> ...` and the mode carries on.

### Foundations (`arbiter`)

- **Desire tiers:**

  | Tier | Desire |
  |---|---|
  | SURVIVE | 0.96 |
  | FORCED | 0.9 |
  | HIGH | 0.75 |
  | MODERATE | 0.5 |
  | LOW | 0.25 |

- **Compression:** legacy desires above 1 are compressed into 0.95–0.99, keeping their order.
- **Incumbent bonus:** the running mode gets +0.12, so it must be clearly beaten before it is replaced. Every mode except retreat is capped at 0.95, just under SURVIVE. Without that cap, a defend mode at FORCED kept bots in place while retreat said "about to die".
- **Team brain** (`team_brain`): a shared memory of every enemy (last seen spot and time, health, power) for all five bots of a team.

### Laning (`laning`, removed 2026-11-17)

- Valve's own laning Think does the last hitting and denying; it out-farmed a custom one by about 20 last hits by 10:00.
- What Valve's laning lacks runs as short bursts through team roam: trades when ahead, and stepping out of harass range.
- **Pulls:** position 5 pulls the safe lane. Position 4 pulls the offlane, or the offlaner when it is alone in its lane. Timing comes from the real creep wave.
- **Lotus pool:** a nearby support picks lotuses. Valve's own lotus mode never ran.

### Fight (`fight`, removed 2026-11-17)

- Enemies in contact are grouped into engagements. Each engagement has a ratio: how much faster we kill them than they kill us.
- **States, with hysteresis:**
  - `none` → `engage`: the ratio is 1.25 or more after laning, or 2.0 or more during laning.
  - `engage` → `hold`: the ratio falls between the engage and disengage thresholds for 1.5 s.
  - `engage` or `hold` → `disengage`: the ratio drops to 0.8 or below, or two allies in the fight die within 5 s.
- **Shared target and initiator:** the team has one focus target (`SetTarget`, so hero spell code uses it too). Followers wait for the initiator.
- **Safeguards:**
  - No engage unless an enemy is actually visible.
  - No engage when more enemies are unaccounted for than we have allies there (a likely trap), unless the target is low.
  - Human enemies scale the ratio down (HUMAN_FACTOR 0.75).
  - An enemy out of sight counts at 50% of max health or more, never at the health it had when last seen nearly dead.
  - Below 15% health a bot leaves unless it is finishing a kill.

### Retreat (`retreat`) and escape (`escape`), both removed 2026-11-17

- **Fight-aware retreat** (`retreat`):
  - `fight_outnumbered` 0.88;
  - `fight_disengage` 0.88;
  - `fight_survive` 0.96;
  - `fight_lane_burst` 0.9 during laning, when the enemies near us can kill us in 3 s;
  - pre-horn: retreat when outnumbered.
- **TP cancel** (`retreat`): a TP into a spot that has become a lost fight is stopped mid-channel.
- **Escape route** (`escape`): when enemies were seen within 2000 in the last 3 s, the bot compares routes home:
  - direct;
  - through one of our towers;
  - a sidestep to either side;
  - through a healthy ally.

  Cost is travel time plus how long a chasing enemy could be waiting at a point of the next 1500 units. Ground near our towers counts as half the danger. The bot plans again every 0.4 s. Without this flag, the engine walks straight to the fountain.

### Grouping (`group`)

- **Defence:** after laning (team-wide laning test: before 10:00, or before 14:00 while the bots' average net worth is under 8000).
  - A tower needs defenders when 2+ enemies are near it, or 1 is near and the tower is being hit.
  - Defenders needed: 2 for one enemy, 3 for two or three, all bots for four or more or a tier-3 tower.
  - Defenders are picked by travel time (a TP counts). They meet behind the tower before going in.
- **Group push:** starts on a hero lead of 2+, a won fight while still ahead, the Aegis, or after 30:00 against 3 or fewer.
  - Members meet behind the lane front first. The gather clock waits while most of them are at Roshan.
  - Ends when we are no longer ahead in heroes, 2 deaths within 10 s, enemies missing after gathering, or after 120 s.
  - Without a team push, lone pushing is capped at LOW.
- **Regroup:** once 3 enemies have been seen together, far-away bots walk back to the push point, the defence point, or the first healthy core. Their farm, runes, wards and shopping are capped while they do.
- **Siege:** no high-ground push unless we have the numbers (2+ more heroes alive, 2 or fewer enemies alive, or the Aegis). Otherwise Roshan first, then one committed high-ground lane.
- **Alone:** no lone farming or warding deep in enemy territory while enemies are missing, and no lone tower defence against 2+.

### Farm (`farm`, removed 2026-11-17)

- Supports stack our camps at x:53.
- A core that keeps dying in lane may jungle for a while and come back once caught up.
- Camp lists are refreshed every minute.

### Roam (`roam`, removed 2026-11-17)

- **Smoke gank:** a squad gathers, smokes, and goes for a lone visible enemy away from its towers.
- **Counter-gank TP:** a healthy bot with a ready TP joins an ally fighting at one of our towers, when that evens the numbers.

### Fun against humans (`persona`, `mood`, `smartchat`, 2026-11-20)

Goal: playability and enjoyment against human players, not win rate against plain OHA. Judged by guardrails (the flagged team must not collapse against plain OHA), mechanism checks (each persona plays differently) and game closeness, then in human lobbies. Meant for the bot team the humans fight.

- **Personas** (`behavior/persona`): one per bot per game from `behavior/rng`, weighted by position (pos 1 mostly greedy, pos 3 mostly bully, pos 5 mostly guardian), at most two bots per persona. `arbiter.Wrap` multiplies the raw desire of retreat, farm, team roam, push, defend, rune, ward and Roshan by the persona's knob. Limits: a raw desire of 0.9 or more (forced defence, survive) is never changed, a scaled desire stays below 0.9, a desire of 0.05 or less is left alone. Attack mode is the engine's and is not scaled; retreat is the aggression lever. Hidden: the persona only appears in the debug line `PERSONA team= hero= pos= persona=`.
- **Moods** (`behavior/mood`): team-level scan every 0.5 s of kills and deaths (the killer is the enemy whose kill count rose in the same scan). Tilted: riskier (retreat 0.85, gank 1.15). Cocky team: retreat 0.9, farm 1.15, push 0.85, defend 0.9. Desperate team: retreat 1.1, defend 1.15. Hothead moods hit 1.5x; a guardian needs a fourth death to tilt. Lead = kills x200 + summed levels x250 + towers x600 (enemy `GetNetWorth()` reads -1 to -5 for bots, checked in the smoke game). Debug lines `MOOD`, `TEAMMOOD`, `LEAD` (every 60 s, with our net worth for calibration).
- **Chat** (`behavior/talk`): built from studies of real Dota all chat (Lim et al. 2024; Halonen 2024): taunts right after small wins, "?" after mistakes, provocations while losing, minimising ("lucky"), quoting scores, challenges, throwing a player's words back, flaming one's own team, short lowercase messages. Every line has to be funny; no slurs and nothing about self-harm (the test fails on a banned-word list). Persona sets who talks and how much (hothead most, guardian least) and adds its own lines; tilt adds caps and harsh lines; a human's heat (+1 per trash message, +2 for ez, -1 for wp / lol / hi, decays 1 per 2 min) escalates replies. Rate limits: one message per bot per 3 s, five per team per minute (ten before 2026-11-21), one reply per human per 4 s. In debug mode the all chat of enemy bots counts as human, so bot-vs-bot smoke games exercise the replies. Debug line `TALK team= hero= t= kind= to= text=`.
- **Chat voices, memory and typing** (`behavior/talk`, `behavior/talk_text`, 2026-11-20):
  - **Voices:** each bot gets a language and a typing style per game, apart from its persona.
    - **Language:** each team leans to one region per game: Indonesian 40%, Filipino 30%, mixed 30%. Each bot then draws English, Indonesian or Filipino by that region's weights.
    - **Line filter:** a bot says English lines plus lines in its own language, counted twice. It never says lines in the other language. `Text.LangOf` tags each line by marker words, with repeated letters collapsed ("KONTOOLLL" counts as kontol).
    - **Styles:** normal; rager (talks more, caps, "!!!"); dry (short lines, talks about half as often); silent (only gg and glhf). A team has at most one rager, one silent and two dry bots. Hotheads lean rager, guardians lean silent.
    - **Replies:** a human message in Indonesian or Filipino goes first to a bot that types that language.
    - **Debug line:** `VOICE team= hero= lang= style=`.
  - **Memory:**
    - **Kills:** three or more kills on the same enemy (`kill_again`, `{n}`); a death near an earlier death spot (`same_spot`, within 900); the first-blood victim (`remember_fb`).
    - **Deaths:** dying to the same enemy three or more times (`death_again`); dying to a human with 8+ kills and three times as many kills as deaths (`death_smurf`, at most once per 5 min per human).
  - **Typing:**
    - **Speed:** about 9 characters a second.
    - **Typos:** a swapped-letter typo, then a "*word" fix 60% of the time.
    - **Fights:** nothing is typed while the bot is taking hero damage (2.5 s window), except messages of 3 characters or less such as "?" and "ez". Messages held more than 25 s are dropped.
    - **Wrong chat:** in half the games, one team-chat line goes to all chat between 6:00 and 30:00, followed by "oops wrong chat".
    - **Excuses:** "brb" or "mom called" after 6% of deaths, at most once per 10 min per bot.
    - **Spam** (`spam`): bursts of 2–4 short messages ("xd|XDD|LMAO", "?|??|???", "wkwkwk|WKWKWK"), about 0.5 s apart, with no typos. They replace a plain kill line (rager 30%, normal 12%; dry and silent bots never spam) and a won-fight line. A teammate laughs along after a funny kill (30%: throwback, same spot, third kill, first blood; otherwise 8%) and after a won fight (30%). 10% of the time a bot laughs at a human's trash talk.
    - **Banter** (2026-11-20): about 350 more lines (about 150 hero-specific) across kills, deaths, fights and replies (MMR jokes, "buy wards", "322", tilt excuses). New kinds: `hero_taunt` (a roast of the victim's hero, 45 heroes, 25% of plain kills) and `hero_self` (the killer's own catchphrase, 15%), `feeder` (a human with 6+ deaths and at least twice their kills plus 3, once per 4 min each), `died_to_creeps` (a human dies with no hero credited, 35%, once a minute), and bot-to-bot squabbles: a tilted bot flames a named teammate, that teammate answers 40% of the time (`banter_back`), a third bot tells both to shut up 30% of the time after that (`banter_pile`).
    - **Muted:** a human with 6 messages in a minute, or heat 8, gets one bot (not a rager) to type "muted". That bot ignores human chat for the rest of the game; a second bot says "same" 35% of the time.
  - **Less chat, more game sense** (2026-11-21, after a human game with about 50 bot messages in 30 minutes, mostly generic insults):
    - **Rate:** only `Customize.Chat_Rate` (default 0.2) of the bots' own chat chances are typed and `Chat_Reply_Rate` (0.5) of replies. The team cap is now 5 a minute. `RATE_BOOST` lets big moments through more often (first blood, multi-kill, shutdown, throwback, comeback x4; Aegis, throw, underdog kill x3); a plain "ez" stays at 0.2. "muted" is never dropped.
    - **New kinds:**
      - `multi_kill`: 3+ kills by one bot within 18 s.
      - `shutdown`: killing an enemy who had 3+ kills since their last death.
      - `kill_underdog`: the victim is 3+ levels higher.
      - `kill_behind` and `fight_won_behind`: no "ez" while the team is behind. Behind means a lead (mood scoreboard) under −2500, or −150 per game minute later on.
      - `comeback` and `throw`: the team's side flips (at most once per 5 min).
      - `tower_taken` and `tower_lost`: `{lane}` and tier `{n}`, at most one per 90 s.
      - `aegis`: a bot of ours picks it up.
      - `laning_brag`: at 10:00, the core with the most last hits, when they have at least 4.5 a minute.
    - **True-only placeholders:** `{up}` / `{down}` (kill difference, set only at 5+), `{lh}` / `{dn}` (set only with good last hits), plus `{lvl}`, `{tlvl}`, `{min}` and `{lane}`. `Text.Choose` skips a line whose placeholder is unset, so "{up} kills up btw" only comes out when it is true.
    - Untested in game yet; `npm test` covers the lines.
- **Names** (`Customize.Human_Like_Names`, not a flag): 'Random' bot names become pub-style names from `FunLib/pub_names.lua`, each team from its own half of the list.

### Laning last hits and denies (`lasthit`, 2026-11-21)

Goal: bots that last-hit and deny like a sharp human in lane. Measured with `CSREC`, the solo/duel drill and `npm run cs` ([TESTING.md](TESTING.md), "Last hits and denies").

- **Before:** with the release flags, carries took 27% of their lane's creeps by 10:00 (21 last hits; 69 alone in a drill). The old team-roam grab fired only on a creep already killable within the attack delay, counted only lane creeps' swings and never denied; Valve's laning Think did the rest.
- **How** (`behavior/lasthit`, called by team roam's Desire and Think):
  - **Prediction:** a damage timeline per creep (projectiles in flight, and the swings of every visible lane creep, tower and hero attacking it), our hit time (walk, attack cooldown, wind-up, projectile) and our damage (attack damage minus half the variance, plus Quelling Blade, after armor).
  - **Actions:** hit when the predicted health at our landing is in (0, our damage]; a queued hit (`Action_Delay` then `ActionQueue_AttackUnit`) when that window opens before the next script run; deny an own creep below 50%; hold in range when a creep becomes killable within 1.5 s; cancel an issued hit only when the creep would survive it.
  - **Rules:** supports leave enemy creeps to a core within 900 (they still deny); since 2026-11-21 (in test, not yet measured) a support also stops its own attack on an enemy creep that a nearby core or human ally can last-hit within 1.5 s (`yields=` in the `LASTHIT` line); next to an enemy tower only while it shoots a creep and above 50% health; no hold while retreating or outnumbered; nothing in a team fight, while casting, or below 30% health with an enemy within 800.
- **Three findings that made it work:**
  1. The bot script runs only about 3 times a game second (also at timescale 1), so a hit has to be queued for its exact moment.
  2. Team roam caps every bid at 0.72 in the laning phase (`CapForLanePush`) and `persona` scaled it again, so laning or harass often won over a timed hit. A last-hit bid now skips both (0.9 for a hit; it wins 92% of calls).
  3. Cancelling a hit that would land after the creep dies threw creeps away (9-13% of those lost near cores): the engine drops that attack for free, and a wrong prediction still gets the creep.
- **Results** (screens to 11:00, release flags with vs without `lasthit`, paired by game and hero):

| Batch | Last hits at 10:00 | Denies at 10:00 |
|---|---|---|
| 5v5 games 1-8 (`cs-match-lh6` vs `cs-match-rel-miss`) | +1.8 ± 1.2 | +6.3 |
| 5v5 games 9-16 (`cs-match-lh6b` vs `cs-match-rel-b`) | +3.0 ± 0.9 | +5.3 |
| Solo mid drill (`cs-solo2-lh6` vs `cs-solo2-rel`) | +4.5 ± 1.8 | +11.5 |

  Share of nearby own creeps denied: 28% vs 16-17% in 5v5, 50% vs 33% solo. Earlier rounds without the three findings: last hits within ±1, denies +3 to +9.
- **Debug lines:** `LASTHIT`, `LHBID`, `LHWHY` (why each nearby enemy creep that died was not ours), `LHPRED`, `LHCANCEL`, `LHHOLDMISS`; formats in the module header.
- **Not done:** reading a human's attack animation to race them for a creep; harass between last hits; spells for last hits.

### Human feel (`humanfeel`, removed 2026-11-17)

- **Pre-horn plans:** one plan per game, with per-bot spot jitter and timing:
  - standard;
  - feint;
  - bounty steal;
  - ambush;
  - camp block (sentry or body block).
- **Per-game randomness** (`behavior/rng`): a Park-Miller generator seeded from real time. Valve's `RandomFloat` gave the same sequence every game, so the same plan came up every time. Kept for `learned`.

## 4. Fixes from human-vs-bot playtests (latest round)

| Game | Problem seen | Fix |
|---|---|---|
| 9090005145 | Group defence pulled laners out of lane from −0:06 | No defences during laning. After laning, a defence needs 2+ enemies or the tower being hit |
| 9090005145 | Regroup flipped on and off every second (12:00–14:00) | `jmz.IsInLaningPhase()` reads the calling bot's net worth. Group now uses one team-wide laning test |
| 9090005145 | Push cancelled 9 s in ("enemies unseen") before gathering; another timed out with 0/5 gathered while the team took Roshan | Unseen check only after gathering; the gather clock pauses while most members are at Roshan |
| 9090005145 | Bots held in defend mode while retreat said "about to die" (FORCED 0.9 + bonus = 1.0) | Incumbent bonus capped at 0.95 for every mode except retreat |
| 9090005145 | Team wipe at 49:06: three bots engaged at ratio 1020 against one enemy they couldn't see, last seen nearly dead | An enemy out of sight counts at 50% of max health or more; hold → engage also needs a visible enemy and no likely trap |
| 9090005145 | Push started after a won fight at 4v4 and ended a second later | A won-fight push needs more heroes alive than the enemy |
| 9090005145 | "regroup start" logged repeatedly with no rally point | Logged only on a real start, plus `regroup end why=no_rally` |
| 9090116913 | Lion and Jakiro stopped to eat a tango while three enemies chased them | No tango while retreating hard with an enemy hero within 1600 (`mode_roam_generic.lua`) |
| 9090116913 | Defend, push and regroup (0.75 + 0.12 = 0.87) beat "outnumbered, back off" (0.85) | `fight_outnumbered` raised to 0.88 |
| 9090116913 | 16 of 30 deaths after laning came while already retreating, on the straight walk home | New `escape` flag: retreat route that avoids chasers |

## 4a. Bot-vs-bot results and fixes (2026-11-15)

The new bot against plain OHA, both teams bots (`npm run match`, lineups from `docs/specs/measurement-lineups.md`). Pair 1:
- lineup A: Juggernaut, Puck, Axe, Earthshaker, Crystal Maiden;
- lineup B: Luna, Templar Assassin, Centaur, Lion, Witch Doctor.

With plain OHA on both sides, lineup B beat lineup A 51–3 and 67–13 (games 1 and 2, OHA side), and 54–31 earlier (9089218870).

| Match | New bot: side, lineup | Flags on (new bot) | Kills (new – OHA) | Result |
|---|---|---|---|---|
| 9090959010 | Radiant, A | all 9 | 3 – 51 | lost |
| 9090987563 | Dire, A | all 9 | 13 – 67 | lost |
| 9091005196 | Radiant, B | all 9 | 14 – 47 | lost |
| 9091028639 | Dire, B | 7 (`fight`, `retreat` off) | 49 – 63 | lost |
| 9091057862 | Radiant, pair 2 (Io not picked: buggy list) | 5 (also `laning`, `farm` off) | 24 – 47 | lost (no baseline for pair 2) |
| 9091087510 | Dire, B | 5 | 50 – 22 | won |
| 9091139294 | Dire, B | 6 (5 + `laning`) | 52 – 27 | won |
| 9091167580 | Radiant, A | 6 | 60 – 78 | lost, close (76 min, towers 11–11) |

**Conclusions** (one game per step, so directional):
- `fight` and `retreat` did most of the damage.
- `farm` cost the rest.
- `laning` is neutral.
- With the recommended 6 flags the bot is about even with plain OHA: a close game with the weaker lineup, a smaller margin than OHA's with the stronger one.

**Why `fight` and `retreat` lost.** With `fight` on, Valve's attack mode is replaced, and bots attack heroes only on the module's engage or hold call. Rules tuned on human-vs-bot games made that call rare:
- engaging needed 2x strength in laning;
- a "trap" check blocked most engages after laning, because in bot vs bot most enemies are out of sight;
- OHA's "help an ally" was off after laning;
- `fight_disengage` and `fight_outnumbered` made caught bots run at full health instead of fighting back.

**Fixes made during the screen.** They're kept, but the flags stay off:
- **Fight:**
  - laning engage at 1.6x instead of 2.0x;
  - the trap check only blocks below a 2x edge, and logs `FIGHT ... trap`;
  - OHA's help-ally is off only while the bot's engagement has a decision (`OwnsHeroTargets(bot)`);
  - the lane veto no longer cancels the team's engage;
  - a "caught" rule (enemy within 450 and at least as fast, health above 45%) makes the bot fight back instead of running, and logs `FIGHT ... caught`.
- **Farm:** stacking only in the laning phase (supports stacked every minute until 51:00).
- **Retreat (all flagged teams):**
  - **The bug:** 9091079067 had all five bots standing in their fountain in retreat mode for 3–4 game minutes at full health. The retreat formula itself was negative there (`RETREATSTUCK` lines), so the cause is elsewhere.
  - **The guard:** at the fountain with health above 90%, mana above 80% and no enemy within 1600, retreat returns 0.
  - **Scope:** the guard runs only for teams with `arbiter` or `escape` on, so plain OHA is untouched (`arbiter` only since `escape` was removed on 2026-11-17).

**Speed:** the Windows client never reached the timescale it was given. Games set to `host_timescale` 4 or 8 ran at 2–3x, because the client renders every tick. Headless Linux games in WSL hold the target (see the spec, step 0).

Earlier rounds fixed the following:

- stale enemy handles throwing errors in the fight code;
- focus-leash log spam;
- a pull-plan log flood (Lua `nil` vs TypeScript `undefined`);
- the same pre-horn plan every game;
- an attack mode that stayed on beating SURVIVE;
- team roam beating retreat;
- a lane engage capping lane retreat.

## 5. Tests and debugging

Headless bot-vs-bot testing, the trace lines and how a change is judged: [TESTING.md](TESTING.md).

- Each module has a Lua unit test with stubbed game APIs (kept outside the repo). The current runs:

  | Test | Result |
  |---|---|
  | group | 40/40 |
  | arbiter | all pass |

- With debug prints on (`play` turns them on), the console log (`game/dota/console.<matchid>.log`) has one line per decision. Lines start with:
  - `GROUP` and `SIEGE`: one per decision;
  - `MODES`: once a minute per bot;
  - `THRASH`: mode-change counts;
  - `DEATH`: the last 8 s of each bot death (health, mode, retreat desire and reason, enemies and allies near).
- Human lobbies: `Customize.Trace_Log = true` in `bots/Customize/general.lua` turns the same debug prints on without `npm run match` (read once when `FunLib/utils` loads). Added 2026-12-07 because the 2026-12-06 lobby logs had only the end-of-game item dump, so deaths and fights could not be analysed. A 45-minute game adds about 17k lines (2 MB) to the console log; nothing shows in game.

## 6. Known gaps and next steps

- **Team fight coordination:** chained stuns, saving BKB and big ultimates, and starting a fight with the initiator's spell.
- **Vision:**
  - ward before Roshan and before pushes;
  - remove enemy wards in the area being fought over;
  - treat several missing enemies as a smoke gank.
- **Push timing on item and level spikes:** push when key items finish or ultimates come online, and go straight from Roshan to a high-ground push.
- **Buyback:** save gold for buyback late in the game.
- **Wave clear when defending:** clear the creep wave with spells from a safe distance.
- **Smarter escape items:** blinking or forcing away from the chasing enemies instead of straight at the ancient.
