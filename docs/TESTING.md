# Testing a bot change against plain OHA

How to test a behaviour change headless, judge it, and keep or drop it. The flags themselves are in [BEHAVIOR_CHANGES.md](BEHAVIOR_CHANGES.md); the headless Dota install in WSL is in [specs/learned-fight-decisions.md](specs/learned-fight-decisions.md), step 0. The log of past rounds is [specs/overnight-2026-11-16.md](specs/overnight-2026-11-16.md).

The **new team** is the flagged team, the **old team** plays plain OHA. Each game number fixes a lineup and side (`npm run match`), and games 4p-3..4p form **lineup pair** p: both lineups on both sides. A **base** is the flag set kept so far; a change is the base plus one new flag.

## Who does what

- **Orchestrator** (the main session): the only one that starts, stops or replays games, so the 10-game cap holds. Owns tooling, judging (`compare`), keep / drop / merge and the overnight log; writes no behaviour code.
- **`oha-analyst`** (`.claude/agents/oha-analyst.md`, Sonnet, read-only, fresh per task): runs `diagnose` on finished batches and reports the top 3 gold leaks in at most 40 lines.
- **`oha-implementer`** (`.claude/agents/oha-implementer.md`, one per flag, kept alive until the flag is kept or dropped): writes the flagged change in `../oha-wt/<flag>` on branch `wt/<flag>`, passes `check`, hands back the commit and the smoke regexes. The orchestrator runs that worktree's smoke and batches from inside it (`npm run batch` there plays its `bots/`; results still land in the main checkout's `datasets/runs`), merges `wt/<flag>` into `smarter-bot-behaviour` when kept, and removes the worktree either way. **Remove the worktree's `node_modules` junction first** (`cmd //c rmdir ..\oha-wt\<flag>\node_modules`), then `git worktree remove`: on Windows, `git worktree remove` follows the junction and empties the main checkout's `node_modules` (happened 2026-11-18 13:58; restore with `npm ci --legacy-peer-deps`, then `git checkout -- yarn.lock package-lock.json`).
- Agents report only to the orchestrator; shared state is this file, the state table in the overnight doc and `npm run batch -- ledger`. Two changes in flight at most (two screen batches of 5 games).

## One round

1. **Diagnose.** Run `npm run diagnose -- <latest complete batches>`. Pick a target that moves the **gold lead** or wins: a mode share, a gold-per-minute gap, a phase where the lead turns. A target that only moves deaths is not enough: `bail`, `yield` and `siegecut` each moved their own death count and gained nothing.
2. **Write it behind a flag.** Add the name to `FLAGS` in `typescript/post-process/match-setup.js` and to `FlagName` in `typescript/bots/FunLib/behavior/flags.ts`, and read it with `IsOn("name")`. Hero-level code needs a flag too: without one both teams get the change and the test cannot see it.
3. **Check.** `npm run build` (when TypeScript changed), then `npm run check`: Lua syntax, raw `require("bots.x")` paths, post-process JS, flag names. Both run in seconds; never use a game as a syntax check.
4. **Smoke.** One game, with what the log must and must not show (JavaScript regexes; `{new}` and `{old}` stand for each team's number):

   ```
   npm run batch -- smoke group,noregroup --until=25 --expect="GROUP team={new} t=\d+ (defend|push)" --forbid="GROUP team={new} t=\d+ regroup"
   npm run batch -- smokecheck <name printed by smoke>
   ```

   `smokecheck` exits 2 until the game reaches `--until` minutes, then prints PASS (exit 0) or FAIL (exit 1) and stops the game, so a wait is `until npm run -s batch -- smokecheck <name>; [ $? -ne 2 ]; do sleep 60; done`. It fails on any `BEHAVIOR_ERROR` or runtime error other than the ~20 `error in error handling` lines every game prints (plain OHA too), on a missing `--expect` and on a present `--forbid`. Commit the flag after a PASS.
5. **Eval batch.** `npm run batch -- start 1-32 <base>,<flag> --parallel=5 --name=ev-<base>-<flag>`, explore 0 (the default). Baseline: reuse the existing batches of `<base>` when the base's code has not changed since they ran (code added behind other, off flags does not count; check the `commit` column of `npm run batch -- ledger`). Otherwise start a fresh baseline at the same time with the same games.
   **Screen first** (faster): add `--screen` and every game stops at 31:00 game time, about half the real time of a full game. `compare` then gives the Gold verdict only, and a full baseline still pairs with it. Run the full eval batch only for a Gold PASS, to confirm on wins.
   **Screen length by where the change acts:** `--screen=<min>` stops every game one minute after `<min>` and `compare` reads the lead at `<min>:00` (the shortest screen among the batches compared; `--at=<min>` overrides). Laning-phase changes: `--screen=15`, about a quarter of a full game. Mid-game changes: `--screen` (30). Late-game changes (after 30:00: Roshan, siege, close-out): no screen, a full batch judged on paired wins.
   **Drafting changes:** `npm run batch -- start 1-64 <flags> --draft` (the free-draft tooling is on `smarter-bot-behaviour`, so this runs from any checkout or worktree of it): both teams pick their own heroes with plain OHA's drafting, game g plays `Customize.Draft_Seed` ceil(g/2) with the new team Radiant on odd and Dire on even games. The seed makes every random draw in `hero_selection.lua` come from streams seeded with the seed, the team and the decision (the setup, the role pools, the preselects, the pick schedule, the pick-order shuffle and each slot's pick restart their own stream), and the hero map is walked in a seeded fixed order: the game's Lua walks `pairs()` in a different order in every process, so one continuous stream (until wt/draftseed) drew 657 to 669 times in the setup and no pair of dr-gfc's 32 seeds matched. Reproducible: the role pools and preselects (the `DRAFTSETUP` line is equal in every game of a seed), each team's pick times from the start of picking, and every pick given the same own and enemy picks before it, so a baseline and a change play the same heroes in game g unless the change touches drafting or the pick order flips. Not reproducible: the order between a Radiant and a Dire pick scheduled within one frame of each other. Each team counters the enemy picks it has seen, so after a flip the later picks of that game differ. Estimated from the seeded schedules, that hits about 3% of seeds at a 0.033 s frame and 9% at 0.1 s (dr-gfc's pick times fit their schedule within 0.05 s): compare the `DRAFTPICK` lines (`seq`, `enemy`) of two games of a seed, a flip shows as different `enemy` counts. A human's pick, captains mode and 1v1 mid are not reproducible. Without `--draft` there is no seed and hero selection is as before. Judge against a `--draft` baseline over the same games (the change's flags minus the one under test); `compare` refuses to mix free-draft and fixed-lineup batches. A change to drafting itself goes behind a flag like any other.
   **Early stop:** at every check of a running batch, run `npm run batch -- early <batch> <pooled baseline> --stop`. It stops the batch when its paired gold lead is clearly worse, by an O'Brien-Fleming boundary fixed in advance (needs 8 paired games; at 16 of 32 the z must pass -2.86, at 24 -2.34), and logs the stop in the batch's status.log. It never stops for a good result. Backtest on 2026-11-17: `fight` would have stopped at 16 games, `farm` at 24, and the kept `corefarm` never. `--upto=<n>` replays the rule on a finished batch as if only its first n games were in.
6. **Judge** on complete batches only: `npm run batch -- compare ev-<base>-<flag> <baseline>[+<baseline>...]`.
   - **Gold verdict** first: the paired lead at 30:00, game by game. FAIL drops the flag.
     The baselines must have the change's flags minus the one under test: `compare` and `early` refuse otherwise (`--mismatch` overrides, e.g. for the base minus a flag). When the base changes, start a new baseline batch of it before screening on it (2026-11-17: a day of screens on `...,roshsafe` was judged against a pool without roshsafe).
     Judge against at least two pooled baselines of the base (`<screen>+<full>`): the same `group,fixes` code gave +0.1k (ev-gf) and -2.3k (sc-group-fixes) at 30:00, so one baseline can fake a +2k effect. A game counts for gold once its log passed 30:00, even if its server died later. `compare` also prints the paired lead at 10:00 (information only) for changes that act in the laning phase. For a change that acts only after 10:00 (code gated on game time), read the line "adjusted for the 10:00 lead" as its effect: before 10:00 both sides play the same code, so the 10:00 difference is draw noise that the snowball doubles by 30:00 (corefarm: +3.5k raw, +1.7k adjusted, +1.0k at 10:00 with no code acting).
   - PASS: confirm on wins. Keep on a win verdict of BETTER, or on Gold PASS with a win difference that is not negative while more games accumulate.
   - Inconclusive on both: drop it, or add games when the mechanism check showed a real effect.
7. **Close the round.** Kept: the base becomes `<base>,<flag>`. Dropped: remove its code (it is noise in the files that matter), with its result in the commit message. Log the round in the overnight doc; `npm run batch -- ledger` lists every batch.

Claim a win rate (the target is 90% against plain OHA) only from complete eval batches of 50+ games.

## Limits and timing

- **A game that died** (log stops, no MATCHREC, e.g. a server crash) leaves its batch incomplete for wins: `npm run batch -- rerun <batch> <game>` replays it into the same folder (the old log is kept as `.dead.log`). It replays the batch's own copy of `bots/` (`/opt/oha-runs/<batch>/base`). Only when that copy is gone does it use the checkout, and then it refuses when `bots/` differs from the batch's commit (FretBots excluded: not loaded headless); add `--force` only when the difference is behind flags that batch does not use, and say so in the log.
- **Merging while batches run is safe:** `batch start` copies `bots/` into the run in WSL, so games never read the checkout after launch.
- **10 games at once**, across all batches and smoke games: 11 crashed a server, 14 starved Windows. The port pool (27201-27210 in `headless/batch.sh`) enforces it; an 11th game waits for a port.
- A game takes about 20 minutes at timescale 8; 32 games at 5 at once take about 3 hours, two batches of 32 side by side about the same.
- `start` copies the bots folder: edits after it do not reach a running batch.
- What 32 games can show: a win difference of about 25 points, or a gold-lead difference of about 3k at 30:00. A 60% win rate needs about 200 games to tell apart from 50%.

## Lost games

`npm run batch -- report <name>` marks a game that ended without a result `no MATCHREC`; the batch folder's `status.log` and `/opt/oha-runs/<name>/g<n>/result.txt` say why (a port clash prints `Failed to open/bind server socket`). `status` prints `NOT RUNNING` when WSL died with games left.

Replay the same game numbers so lineup pairs stay whole: `npm run batch -- start <n,m,...> <flags> --partial --name=<name>-r`. When it ends, move `console.g<n>.log` in the original folder to `console.g<n>.crashed.log`, copy the replay's log in, and add a line to both status logs (`datasets/runs/<name>/status.log` and `/opt/oha-runs/<name>/status.log`): `g<n> replayed in <name>-r: <cause>`.

## Trace lines

With debug prints on (every batch turns them on), the console log has these lines. `diagnose` and `report` read them.

| Line | When | Fields |
|---|---|---|
| `POS` | every 2 s per hero | `team hero t x y hp mp lvl mode nw` |
| `ITEM` | inventory change | `team hero t +item -item` |
| `CAST` | ability or item cast | `team hero t ability lvl cd mp e a` (enemies, allies within 1200) |
| `DEATH` | each death | trail of the last 8 s: `-sec:hpX,mMODE,rDESIRE,reason,eN,aN,dDIST[,sSUB]`; d is the distance to the **enemy ancient** |
| `RETREAT` | once a minute per hero | retreat reasons with counts |
| `GROUP` | flag `group` | `defend|push|regroup lane=… start|gathered|update|end why=…` |
| `SIEGE`, `SIEGEGO` | flag `group` | high-ground gate and siege windows (`start … why=lead|aegis|few`, `end … dur=`) |
| `ALONE` | flag `group` | `blocked=farm|ward|defend missing=N`, at most once per 20 s per hero |
| `BUYBACK`, `BUYBACKNO` | flag `buyback` | `team hero t why=ancient|base|fight left cost gold enemies allies`; `BUYBACKNO why=no_threat|fight_far` at most once per 10 s per dead hero |
| `TEAMITEMS` | flag `teamitems` | `team hero t item to owner`: a duplicate team item swapped (`to=none`: dropped) |
| `BANK` | flag `bank`, once the build list is done | `team t hero gold action=buy\|sell\|consume item why=`: `buy why=free_slot\|sold\|upgrade\|consumable` (an item put on the purchase list, or the Shard bought), `sell why=for_<item>` (a main item sold to make room), `consume item=item_moon_shard why=self` |
| `SHORTBUILD` | `--shortbuild` test hook, every bot of both teams at load | `team hero kept=<n> of=<build length>` |
| `SMOKE` | flag `smoke` | `team t event=plan\|gather\|cast\|move\|engage\|kill\|end\|abort target squad why=`; one line per event, each plan ends with one `end` (`why=kill\|engage_done`) or `abort` (`why=lost\|low_hp\|outnumbered\|no_gather\|cast_failed\|smoke_expired\|defend\|roshan\|squad\|...`); `kill why=engage<s>` is seconds after the engage |
| `SMOKEGATHER` | flag `smoke`, every 5 s while a plan gathers | `team t target holder slot castable here=<near holder>/<present>/<squad> clear members=<hero>:m<mode>:<roamSub>:d<dist to gather point>,...` |
| `SMOKESWAP` | flag `smoke`, at most once per plan per result | `team t hero target result=ok\|fail\|moved_back from to out` (main item swapped out) `now enemies1000 tries`: the holder's backpack-to-inventory swap of the smoke |
| `SMOKESWAPORIG` | flag `smoke` (diagnosis), every swap of the flagged team that touches the smoke's slot, at most once per 3 s per slots and gate result | `team t hero a b pass` (aba_global_overrides' gate let it through; `keep` = refused because it would move the smoke out of slots 0-5) `ret` (engine call's return) `smoke` (slot before) `after` (slot right after) `src=<file>:<line>` |
| `SMOKESWAPGATE` | flag `smoke`, once per plan, at the holder's first smoke swap | `team t hero from to out gap enemies slottype`: the inputs of aba_global_overrides' swap gate before team roam clears its clock (`gap` s since the bot's last swap, `enemies` within 1000) |
| `SMOKEINV` | flag `smoke` (diagnosis), when the holder's smoke changes slot between ticks while a plan gathers or casts, up to 6 per plan | `team t hero from to cd inv=0:<item>,...,8:<item>`: `cd` is the smoke's cooldown after the move (a real backpack-to-inventory move gives about 6 s, so 0 points at a move the server never made) |
| `SMOKECASTTRY` | flag `smoke`, once per plan, the holder's first cast order | `team t hero slot` (smoke's slot before) `to` (main slot it was swapped into, -1 none) `after` (slot right after the swap) `out` (item swapped out): the holder swaps and casts in the same think |
| `ULTFIGHT` | flag `ultfight`, when the bot's ult goes into its cast phase or on cooldown within 2 s of a mark, at most once per 2 s per hero | `team t hero ability why=lastgasp\|herorule\|teamfight enemies allies hp`: `lastgasp` the generic cast of a bot about to die, `herorule` a flagged rule in the hero's script chose the ult, `teamfight` the widened `IsInTeamFight` came out true in the hero script (it may not be the branch that cast); `enemies` and `allies` (others) within 1200, `hp` the bot's health share |
| `HARASS`, `HARASSSKIP` | flag `harass`, before 10:00 | `HARASS team hero t target kind=hit why=creeps<n> hp thp d` per harass hit (`d` distance to the target); `HARASSSKIP team hero t acts aborted <reason>=<n>...` once a minute per hero: Desire calls that did not harass, by first failing rule (`mode`, `busy`, `retreat`, `lane`, `fight`, `cooldown`, `notarget`, `tower`, `hp_low`, `creeps`, `outnumbered`, `atk_cd`, `lh_soon`), cumulative |
| `FIGHTDEC`, `FIGHTOUT`, `FIGHTOUT30` | every bot | fight decision log for the learned policy |
| `SMOKEWHY` | flag `smoke`, every 60 s while no plan runs | `team t why=window\|cooldown<s>\|roll_wait<s>\|defend\|roshan\|no_holder supports=<hero>:p<pos>:slot<smoke slot>:free<0/1>,...\|no_target holder rejects=unseen<n>,notalone<n>,tower<n>,base<n>,nogather<n>,nosquad<n>\|roll_failed p n`: why no plan started at the last check |
| `HEROFIX` | every team (hero-script fixes, not flagged), at most once per 5 s per fix | `team t hero fix=kez_escape\|hoodwink_escape\|pa_escape\|axe_cull\|puck_coil\|ld_items` (`ability=` for kez and PA); `ld_items` at most once per 10 s, where the old code dropped items to the bear |
| `MATCHREC {json}` | game end | winner, duration, kills, nw10, lh10, dn10, cs10, lineup |
| `CSREC {json}` | 5:00 and 10:00 | `t near heroes hdsrc`: per hero lh, dn, `hd` (damage dealt to enemy heroes so far; `hdsrc` says how it was read, `none`: no `hd`) and the lane-creep account (section "Last hits and denies") |
| `DRAFTFLAG` | hero selection start, per team | `team seed=<n|none>` (`rng=missing` if the seeded stream could not load) |
| `DRAFTSETUP` | hero selection start, per team, seeded only | `team seed heroes pools preselect`: checksums of the role pools and preselects, equal in every game of one seed |
| `DRAFTPICK` | each bot pick, both teams | `team pos hero t seq` (the team's pick number) `enemy` (enemy picks before it) `seed why=schedule`; the hero the bot asked for, so a hero the engine refuses still appears |
| `POSFIT` | flag `posfit`, each bot pick of the flagged team | `team pos hero w` (the hero's weight for pos) `ranged=0\|1 enemymid=-\|none\|<hero>:ranged\|melee` (pos 2: the guessed enemy mid) `why=fuzz\|heropick\|random\|preset mid=na\|ok\|none` (`none`: no candidate passed the mid rule, all kept) `cands` |
| `POSFITPOOL` | flag `posfit`, hero selection start, per position | `team pos n fallback=0\|1` (`1`: under 6 heroes fit, plain OHA's pool) |
| `WARD` | every team, a new allied observer or sentry | `team hero t type=obs\|sen x y pick=<rank>/<n>\|-`: `hero` the allied hero nearest the ward (within 800, else `unknown`); `pick` the chosen spot's weight rank among the candidates (flag `wards`), `-` for OHA's own choice. CAST misses last-charge ward casts; this does not |
| `WARDSEE` | every team, every 30 s on the 30 s boundary | `team t enemyListed=<obs>/<sen> enemyListedVisible enemyInvis enemyLocOk enemyNearOurSentry ownAllied=<obs>/<sen> enemyInUnitsList sample=x,y`: does `GetUnitList(UNIT_LIST_ENEMY_WARDS)` list wards the team cannot see? Compare team A's `enemyListed` with team B's `ownAllied` at the same `t`: equal while A's `enemyNearOurSentry` is 0 means hidden wards are listed (the WardCheat works); `enemyListed` close to `enemyNearOurSentry` while B has wards means the list respects true sight |
| `WARDCHEAT` | flag `wards`, once per team | `team on\|off` (`Customize.Behavior.WardCheat`, default on) |
| `WARDPLAN` | flag `wards`, plan start and end | `team hero t kind=sen\|obs why=push\|defend\|fight\|tower\|approach x y`, end: `... end=done\|timeout\|danger\|noitem\|retreat\|hp\|enemy\|hit\|fight\|attack\|dead` |
| `DEWARD` | flag `wards`, a deward sentry ordered | `team hero t target=obs\|sen\|spot x y why=push\|defend\|fight\|tower known=cheat\|guess` (`spot`: a likely spot, no known ward) |
| `WARDKILL` | flag `wards`, an enemy ward the bot attacked in the last 3 s died | `team hero t target=obs\|sen` |

Mode numbers: 1 lane, 2 attack, 3 roam, 4 retreat, 7 rune, 8-10 push, 11-13 defend, 16 team roam, 17 farm, 19 evasive, 20 Roshan.

## Traps that cost smoke games

- `GetActiveModeDesire()` reads 0 while attack mode holds the bot (attack's desire lives in C++), and roam bids 1.0. To make retreat win, bid `BOT_MODE_DESIRE_ABSOLUTE` and hold it for a few seconds, not "active + a little".
- `GetRespawnTime()` needs the dead hero's own unit: bots cannot see enemy respawn times.
- A bot's mode scripts run only every 0.15-0.4 s (`GetDesire` about 3 times a game second, at timescale 1 and 8 alike), not every frame: anything that must happen at an exact moment (a last hit) has to be queued (`Action_Delay` + `ActionQueue_*`). And team roam caps its bids at 0.72 in the laning phase (`CapForLanePush`), with `persona` / `mood` scaling on top: count whether a bid actually wins (`LHBID` in `behavior/lasthit`) before trusting it.
- TypeScript-to-Lua: `(x as any).Method()` compiles to `x.Method()` without `self` (use typed calls; add missing methods to `ts_libs/dota/interfaces.ts`), and `array.length` used as a condition is always true in Lua (compare with `> 0`).
- `git status` right after a build lists only real changes: the build re-adds files whose only change is line endings (tstl writes LF, `core.autocrlf` checks out CRLF), which stages nothing.
- `smoke` names the batch after its flag list; with the full release set the name is too long for WSL (`Wsl/0x800700ce`). Pass `--name=smoke-<short>`.
- A wait loop on `npm run batch -- status` must match `Running:` (capital R) or `games=0`; matching `running` ends the loop at once. Foreground `sleep` is blocked in the agent shell: wait with a background loop.
- `compare` refuses a change of two flags tested together; `--mismatch` is the override for that case. `diagnose` skips screen batches (no winner): count early deaths from `DEATH` lines, with the new team found from a trace only it prints.
- Timing at timescale 8: two 16-game `--screen=15` batches side by side (5 + 5) finish in about 20 minutes.
- Analysis scripts run with `python -I` ignore `PYTHONIOENCODING`; the console is cp1252, so call `sys.stdout.reconfigure(encoding='utf-8')` before printing log text.

## Lobby FretBots

Human lobbies load `scripts/vscripts/fretbots_oha`, built from `scripts/dota2bot-OHA/bots/FretBots` (`node build-fretbots-oha.js` in `vscripts`). `bots/FretBots` in this repo is a separate copy that lobbies do not load: tune and fix FretBots in `dota2bot-OHA`, then rebuild.

## Tooling backlog (retro 2026-12-11, not built)

- **Short smoke names:** `smoke` builds a short default name itself (flag hash or count) so the WSL length limit never hits.
- **`npm run batch -- wait [<batch>...]`:** blocks until the named batches have no running games, so sessions stop hand-writing wait loops.
- **`diagnose` on screens:** report deaths before 10:00 per team and the lead at the screen minute for batches with no winner.
- **`CLAUDE.md` pointer** to the "Lobby FretBots" section above, since FretBots edits come up outside test rounds.

### Last hits and denies (`CSREC`, `--drill`, `npm run cs`)

The match recorder prints `CSREC {json}` at 5:00 and 10:00 in every game (also in screens, which stop before `MATCHREC`). Per hero it has the scoreboard's `lh` and `dn` and a lane-creep account: every lane creep that dies counts for each living hero within 1000 of it.
- **Enemy creep (`lhNear`):** the hero took it (`lhLane`), a teammate did (`lhAlly`), the enemy denied it (`lhDenied`), or a creep or tower got it (`lhMissed`).
- **Own creep (`dnNear`):** the hero denied it (`dnLane`), or an enemy last-hit it (`dnLost`).

`MATCHREC` also has `dn10` and `cs10`.

**Drill:** `npm run batch -- start 1-8 <flags> --drill=solo --screen=10 --parallel=5 --name=cs-...`. `bots/tools/cs_drill.lua` (server side, loaded by `game.sh` in every game, a no-op without `Customize.Drill`) stuns every hero in its fountain except the one at slot `pos` (default 2, mid). 
- **`solo`:** only the new team's hero plays, alone in its lane, so LH% measures pure last hitting and DN% pure denying.
- **`duel`:** both teams' heroes at that slot play (pos 2 only: mid against mid).
- **Run time:** games 1-8 at 5 at once take about 15 minutes. They play puck, templar_assassin, lina and death_prophet, each once per side.
- **Debug lines:** `CSDRILL loaded`, `CSDRILL mode= team= pos= active=`, `CSDRILL frozen=<hero>`.

**Report:** `npm run cs -- <batch> [<baseline>]` prints LH and DN at 5:00 and 10:00, LH% (`lhLane / lhNear`), DN% and the misses per hero. With a baseline it pairs by game and hero and prints the differences. `compare` and `cs` refuse to mix drill and match batches.

### Code that acts after the build (`--shortbuild`)

Headless games end with 1-5k gold per bot and rarely finish a build, so code that runs only once a bot's purchase list is done (flag `bank`) never acts in them. `npm run batch -- smoke <flags> --shortbuild=<n>` (also `start`, and `npm run match -- ... --shortbuild=<n>`) writes `Customize.DebugShortBuild = n` into the game's general.lua: `item_purchase_generic.lua` then keeps only the first n items of every bot's `sBuyList`, on both teams, and prints `SHORTBUILD team= hero= kept= of=` once per bot. Without the option the line is removed and the builds are whole. The flag still decides who acts on the finished list: the old team just stops buying. A short build changes the game for both teams, so use it for smoke games only and compare such batches only with each other (`compare` refuses a mix).

```
npm run batch -- smoke bank --game=1 --until=35 --shortbuild=4 --expect="BANK team={new} t=\d+ hero=\S+ gold=\d+ action=buy" --forbid="BANK team={old}"
```

### Tuning thresholds (`--tune`)

`npm run batch -- start <games> <flags> --tune=name=value[,name=value...]` gives the new team other values for numeric thresholds; the old team keeps today's code. Names (defaults): `core_farm_until` (1500 s), `regroup_radius` (2500), `enemy_group` (3), `core_near` (3000), `push_lead` (2), `roshan_first_time` (1200 s), `rosh_kill_time` (90 s). All of them act only when the new team has `group` on (`core_farm_until` also needs `corefarm`).
- A tune set counts as one change: compare a tuned batch against baselines with the same flags and no tune. Tune several thresholds at once as a bundle when each alone is below a screen's resolution.
- The trace line `TUNE team=<2|3> name=value ...` prints once per team at game start; smoke with `--expect="TUNE team={new} ..." --forbid="TUNE team={old}"`.
