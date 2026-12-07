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
