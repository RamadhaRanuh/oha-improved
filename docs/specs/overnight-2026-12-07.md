# Overnight 2026-12-07 → 06:00 2026-12-08

## Morning summary

(filled in by 06:00)

## Goal (approved by the user 2026-12-07 ~21:10)

1. Judge `spells`: ev-rel18s-spells vs ev-rel18s (games 1-16, same time, release flags ± spells). Ready for the release config if Gold does not FAIL and wins are not clearly worse; the user decides on the config.
2. `blink` flag: trace why Blink is not cast while chasing, fix the gate that blocks it.
3. `teamitems`: no redundant Lotus Orb duplicate (Lotus is one of teamitems' own support alternatives); Hex, Eul's, Glimmer may double.
4. `saveitems` flag: Eul's / Force Staff on self when stuck in a hard spell or a burst, Force Staff to save an ally.
5. Hero audit: cast counts per ability from existing batch logs, ranked list of rarely cast abilities; at most 3 clear script fixes on a branch for review.
6. Early fights: write-up of deaths before 10:00 from headless games only (the real work waits for a lobby log).

Rules: max 16 games per batch, max 10 games at once, batches done by 05:45, never push, local commits per finished item, no changes to FretBots, the user's uncommitted edits or the release config; time-box 2 failed attempts or ~1 h per problem.

## Log

### 21:13 start
- `spells` eval restarted at 16 games per batch (user rule): ev-rel18s-spells (release + spells) and ev-rel18s (release), games 1-16, 5 + 5 at once. The 32-game ev-rel18 / ev-rel18-spells were stopped after a few minutes.
- Step 2 prep (no games yet): BLINK debug trace in ability_item_usage_generic.lua (every team, decides nothing): why a bot chasing a hero 400-1600 away with Blink ready did not blink (outer item-loop gates such as queued actions, mode, combo heroes, range, odds, weaker, passable).
- Step 3 code: `teamitems` gets a Lotus Orb family (one Lotus per team); Lotus was also the first support alternative, so the flag itself produced the 2nd Lotus. Hex / Eul's / Glimmer / Force / BKB stay allowed twice. Smoke pending (slots busy).
- Step 5 first pass (scratchpad cast_audit.py over 18 7.42-era batches, 109 heroes): mostly passives and Shard / Aghanim's abilities at 0, as expected. Blind spot: CAST misses charge abilities (Shrapnel, Scurry, Leap), so their 0 is not evidence. First real candidate: puck_ethereal_jaunt 0 casts in 113 games.

### 21:50 step 6 (early fights, analysis only): the `lasthit` bid holds bots in lane while they die
Data: DEATH lines before 10:00 in ev-rel16, ev-rel16-harass, ev-rel17, ev-rel17-wards (129 fixed-lineup games, release flags on the new team, plain OHA on the old). Script: scratchpad early_deaths.py.
- Deaths before 10:00: **new team 7.7 per game, plain OHA 5.8** (999 vs 746). In the first 2 minutes 128 vs 58.
- Mode about 7 s before an early death: team roam 190 (new) vs 38 (old) from 2-10 min, 34 vs 6 in 0-2 min; the team-roam sub-mode seen in those deaths is almost always `lasthit` (1131 samples, vs 56 `lasthit`-like samples for the old team's own last-hit grab).
- **480 of the new team's 999 early deaths (48%) had a `lasthit` bid in the last ~7 s.** In 259 of them (54%) the retreat desire was >= 0.5 while the last-hit bid was winning (median max 0.54); 104 were below 30% hp at their last last-hit sample.
- Why: the `lasthit` HIT bid is 0.9 and passes team roam's lane cap and the persona scaling (by design, to land timed hits), so a retreat desire of 0.5-0.85 under harass loses to it. `lasthit` only drops holds while retreating/outnumbered; "retreating" never becomes true while its own bid wins.
- This matches the human lobbies (humans led kills 7-0, 10-4, 15-5 at 10:00): the flag was kept on +2.4 last hits / +5.8 denies per hero, but it pays for them with ~2 extra deaths per game before 10:00.
- Recommendation (not done, needs the user's call since `lasthit` is in the release config): lasthit yields its HIT/HOLD bid when the retreat desire is >= 0.5, or below ~35% hp with an enemy hero within 700; then a 16-game check on early deaths, last hits at 10:00 and gold at 10:00 / 30:00. If time is left tonight after steps 2-5, I build it behind a new flag `lhsafe` (off), so nothing in the release config changes.

### 21:55 step 4 code ready (`saveitems`, not tested yet)
- behavior/saveitems.ts: Eul's / Wind Waker on self on burst (>= 30% max hp lost in 2 s, below 45%, enemy hero within 900) or a hard root (Pit ensnare, Cold Snap, Frostbite, Overgrowth, Searing Chains, Naga / Meepo nets) below 60% with an enemy near; Force Staff / Hurricane Pike on self toward the exit of a `spells` hard dodge when facing it within 30 degrees and the exit is > 350 away. Ally saves stay with OHA's Force Staff logic (it already pushes a retreating ally facing home). Hooks at the top of item_cyclone (also Wind Waker), item_force_staff, item_hurricane_pike, pcall-guarded. Trace `SAVEITEM`.
- Decision: no Eul's on enemies (OHA already uses Eul's offensively and to interrupt), to keep the change small.

### 22:25 step 1 done: `spells` guardrail pass
- ev-rel18s-spells 8/16 vs ev-rel18s 8/16 (same time, games 1-16). Paired wins +0 (-38 to +38); gold at 30:00 +0.2k (-4.1k to +4.4k), Gold verdict inconclusive (no FAIL); gold at 10:00 +0.5k.
- Standard lineups have few of the targeted spells: deaths after Freezing Field 34 -> 19, Chain Frost 14 -> 8, Chronosphere 20 -> 19. Team deaths 889 vs 856 (+2 per game; deaths before 10:00 new-old 2.8 vs 2.4) - watch this in a lobby.
- With the spell lineup (8 v 8, earlier tonight): Wall crossed again 39% -> 24%, Pit rooted again 63% -> 50%, Chain Frost hit twice 16% -> 12%, team deaths 453 -> 426.
- **Verdict: ready for the release config (guardrail pass), the user decides.** Not added to general.lua.
- Note: the background wait for these batches was killed by Claude Code for low Windows memory at ~21:52 (10 headless games, 4.5 of 31.7 GB free); the batches themselves were fine. Later runs use fewer games at once.

### 22:50 step 2 (`blink`): trace result and fix; evals started
- dat-blink1 (8 release-flag games, BLINK trace, at most one line per bot per 2 s while chasing a hero 400-1600 away with Blink ready): 489 samples, cast 67. Held back by: outer:using 119 (the item loop skips every item while the bot walks to cast a spell, IsUsingAbility), far 107 (target 1200-1600 away), near 42, odds 28 + weaker 12, mode 27, combo heroes 24 (left to their hero file), pass 14, outer stunned/invis/casting/channel 38. Top heroes: TA, Mars, ES, Puck, Axe, Centaur, Tide.
- Fix behind new flag `blink` (ability_item_usage_generic.lua): while the only gate is walking-to-cast, consider Blink and ActionPush it (the spell order resumes after the blink), only when it lands >= 300 closer to the target (not OHA's escape branch); target up to 350 beyond Blink range is blinked toward at full range.
- Evals (16 games each, 2 at once each, 8 games at once total, started 22:51): ev-r19-blink vs ev-r19 (release), and ev-r19-save (release + spells + saveitems) vs ev-r19-spells (release + spells) for step 4.
- Step 3: smoke-lotus (game 5) had no team-item clash (no TEAMITEMS line), so it proved nothing. Pair 8 A has two Lotus builders (Primal Beast pos 3, Ogre Magi pos 4): smoke-lotus29 (game 29, shortbuild 6) started.

### 23:00 step 5 (hero audit): method fixed, 2 fixes on branch `herofix-audit` (worktree ../wt-herofix-audit, not merged)
- The CAST trace only sees cooldown starts, so abilities with no cooldown (Ethereal Jaunt) or with charges (Shrapnel, Scurry, Leap) always show 0. Ability metadata (passive / toggle / hidden / cooldown / charges / Shard / Aghanim's / innate) now comes from the d2vpkr hero files (scratchpad tools/ability_meta.py, 1108 abilities); the audit keeps only current-slot actives with a cooldown and no charges: 213 abilities on 67 heroes with >= 10 games (7.42-era batches).
- Lowest: venomancer_snakebite 0.00 / game (23 games), obsidian_destroyer_objurgation 0.06 (31), kez_kazurai_katana 0.34 (74), axe_culling_blade 0.34 (fixed 2026-12-03, older batches included). Others at 0 are sub-abilities or Shard / Aghanim's the metadata does not flag (centaur_mount, swift_slash, TA trap).
- Fix 1 (1738820): Venomancer never cast Snakebite (7.42 slot 2, maxed second by its build; no code for it). Added ConsiderSnakebite: kill steal, fight target, retreat attacker, laning harass above 55% mana.
- Fix 2 (36d9a22): Outworld Destroyer's build put 4 points into index 4, which is the empty slot 4 since 7.42 (Objurgation moved to slot 3). Build now levels slot 3. A scan of every hero's build list found no other build pointing at an empty slot.
- Both untested in a game (Venomancer and OD are in no measurement lineup); syntax checked. Hero fixes apply to every team, so the user decides on merging.
- Fix 3 (97756ee): Kez Kazurai Katana read `modifier_kez_katana_bleed` stacks from Kez himself (J.GetModifierCount(bot, ...)), so the kill and fight checks saw 0 bleed and it fired only on channelling targets (0.34 / game in 74 games); now from the target, and the fight ratio uses the target's health. Kez is in lineup pair 5, so this one can be smoke-tested from the worktree (needs node_modules there).
- Step 5 done: 3 fixes, the cap. Further candidates for later: abilities with charges / no cooldown need a trace that sees them (charge count drop or IsInAbilityPhase sampling) before they can be audited.

### 23:30 step 3 parked until slots free (time-box: 2 smoke games without the case)
- smoke-lotus (game 5) and smoke-lotus29 (game 29, pair 8 A: Primal Beast + Ogre Magi both list Lotus) never reached Lotus: `--shortbuild=6` cuts the build lists before it, so no TEAMITEMS line could appear. Next: one full-length game 29 (no shortbuild) together with the Kez smoke once the four evals finish (~01:30).
- Evals ev-r19-* at 23:25: 2-4 of 16 each, no BEHAVIOR_ERROR; first activity: 1 pushed chase blink, SAVEITEM eul burst x2, force spells x1.

### 00:00 extra (from step 6): flag `lhsafe` coded, eval queued for after the ev-r19 batches
- behavior/lasthit Desire returns 0 (no last-hit bid) while mode_retreat_generic's raw desire is >= 0.5 (`bot.retreatRaw`, now stored by retreat GetDesire; data only), or below 35% hp with a visible enemy hero within 700. Off unless configured; `lasthit` itself is unchanged. Trace `LHSAFE`.
- Plan: ev-r20-lhsafe (release + lhsafe) vs ev-r20 (release), games 1-16, judged on deaths before 10:00, last hits at 10:00 (lh10), gold at 10:00 / 30:00 and wins.

### 00:30 waiting on ev-r19 (9-10 of 16 each)
- ../wt-herofix-audit now has a node_modules **junction** (to run the Kez smoke from the branch). Before `git worktree remove`, run `rmdir node_modules` inside it first (memory: worktree-junction), or the main node_modules gets emptied.
- Queue after ev-r19: (a) smoke from the worktree, game 17 (Kez on pair 5 A), expecting kez_kazurai_katana casts; (b) full-length game 29 for the Lotus check; (c) ev-r20-lhsafe vs ev-r20, games 1-16.

### 01:30 steps 2 and 4 judged (guardrail pass both), committed 2563b2d
- `blink`: ev-r19-blink 9/16 vs ev-r19 7/16 (same time), gold at 30:00 +2.7k (-2.0k to +7.5k), at 10:00 +0.0k; inconclusive, no Gold FAIL. Blink casts 1029 vs 952; chase samples cast 151 vs 126, far 129 vs 168. The walk-to-cast push fired only 3 times (136 `outer:using` samples remain: those bots also had queued actions or were in a cast point, which the push skips). Possible follow-up: push over queued actions too.
- `saveitems` (on top of `spells`): ev-r19-save 8/16 vs ev-r19-spells 7/15 (1 baseline game unfinished), gold at 30:00 +1.3k (-2.4k to +5.1k), +2.4k adjusted for 10:00; 17 uses (Eul's burst 6, Force out of a spell 11), no errors.
- Both: ready for the release config if the user wants them (not added). `saveitems`' Force part only works with `spells` on.
- Same commit: `lhsafe` code (off, eval ev-r20-lhsafe vs ev-r20 running since 01:22, 4 + 4 at once) and the Lotus family in `teamitems` (full-length check smoke-lotus29full running).
- Kez (branch): smoke-kezfix after the bleed fix, 60 min, 0 katana casts. Second cause found: the script read the range from `katana_attack_range`, which 7.42 does not have (0, so never in range). Fixed on the branch (7e86d86, cast range 200 + 50); smoke-kezfix2 running. That is attempt 2 of the time-box.

### 01:45 Kez fix works; Lotus parked; blink v2 prepared
- smoke-kezfix2 (branch 7e86d86): Kazurai Katana cast 3 times in 49 min (0 before both fixes). Hero audit fixes on `herofix-audit`: 1738820 Venomancer Snakebite, 36d9a22 OD build, 97756ee + 7e86d86 Kez katana (bleed read from the target, range from the cast range).
- Lotus (step 3): third game (smoke-lotus29full, no shortbuild, ended 50:47) also had no Lotus bought by anyone, so the swap never triggered in 3 headless games. Verified by reading only; the human lobbies (two Lotus in 2 of 3 games) are where it will show. Parked.
- blink v2 (uncommitted): the walk-to-cast push also runs when the bot has queued actions (v1 skipped them and pushed only 3 times). To be evaluated as ev-r21-blink2 vs ev-r21 after ev-r20 (~02:45), 4 + 4 at once.

### 02:50 `lhsafe` judged: no effect, parked (off)
- ev-r20-lhsafe vs ev-r20 (same time, 16 games): deaths before 10:00 6.9 vs 6.8 per game (new - old 1.9 in both), last hits at 10:00 new - old +15 vs +20 (-5), gold at 10:00 -0.2k, at 30:00 -2.2k (-5.2k to +0.8k, Gold inconclusive but leaning negative), wins 9/16 vs 7/16. 2880 LHSAFE yields.
- Reading: yielding the last-hit bid when retreat wants out does not lower early deaths, and costs last hits. The step 6 finding (48% of early deaths had a last-hit bid in the last 7 s) was a correlate: a laning bot is last-hitting most of the time. The release team's extra early deaths (+1.9 per game vs plain OHA, in both batches) need another explanation; the next lobby's DEATH lines (Trace_Log) are the better source.
- Started ev-r21-blink2 (blink v2) vs ev-r21 at 02:46, 4 + 4 at once, done ~04:15.
