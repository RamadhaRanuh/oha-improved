// Sets up one measurement game (docs/specs/smarter-bot-behaviour.md section 13).
//
//   npm run match -- <game> <flag>[,<flag>...]   e.g.  npm run match -- 3 arbiter
//   npm run match -- play <flag>[,<flag>...]     human-vs-bot feel game: flags on BOTH teams, heroes untouched
//   npm run match -- play none                   same, every flag off (baseline OHA with debug prints)
//   npm run match -- reset                       put general.lua and utils.lua back as they were
//   ... --explore=0.03                           data game: bots sometimes force a random fight / run
//   ... --out=<dir>                              write general.lua and utils.lua under <dir> (Customize/, FunLib/)
//                                                instead of editing the repo; no backups (used by npm run batch)
//   ... --draft                                  free draft: both teams pick their own heroes (all 'Random'), and
//                                                Customize.Draft_Seed = ceil(game/2) makes both drafts reproducible.
//                                                The new team is Radiant on odd games and Dire on even games, so each
//                                                seed is played once from each side. <game> is 1..999 here.
//   ... --tune=name=value[,name=value...]        numeric thresholds for the new team only (play: both teams):
//                                                Customize.Behavior.<team>.tune = { name = value, ... }, read by
//                                                Tune() in flags.ts. Names must be in TUNES. The first summary line
//                                                ends with " tune=name=value,..." (absent without --tune).
//   ... --drill=solo|duel[:<pos>]                last-hit drill (bots/tools/cs_drill.lua, server side): every hero
//                                                except the one at slot <pos> (default 2, mid) is stunned in its
//                                                fountain. solo: only the new team's hero plays; duel: both teams'.
//                                                Writes Customize.Drill; the first summary line ends with
//                                                " drill=<mode>:<pos>". Fixed lineups only.
//   ... --shortbuild=<n>                         test hook (both teams): Customize.DebugShortBuild = n, so
//                                                item_purchase_generic.lua keeps only the first n items of each bot's
//                                                build and the after-the-build path (flag `bank`) runs in a headless
//                                                game. Removed without the option. The first summary line has
//                                                " shortbuild=<n>" (before tune= and drill=).
//
// Every setup also turns on the fight decision log (Customize.DecisionLog; FIGHTDEC / FIGHTOUT lines,
// docs/specs/learned-fight-decisions.md), with explore 0 unless --explore is given.
//
// <game> is 1..32: game n plays lineup pair ceil(n/4) in rotation ((n-1) % 4) + 1, so a
// screen is games 1-8 (pairs 1 and 2) and a confirm run is games 1-32.
// Lineups come from docs/specs/measurement-lineups.md. Rotations:
//   1: Radiant A, Dire B, flags on Radiant    2: Radiant B, Dire A, flags on Dire
//   3: Radiant B, Dire A, flags on Radiant    4: Radiant A, Dire B, flags on Dire
//
// It writes Customize.Radiant_Heros / Dire_Heros and Customize.Behavior in
// bots/Customize/general.lua, and turns Utils.DebugMode on in bots/FunLib/utils.lua so the
// thrash counter prints. The first run keeps backups (*.matchbak). `reset` restores them.
// `npm run build` regenerates utils.lua with DebugMode off, so run this again after building.
const fs = require("fs");
const path = require("path");

const root = path.join(__dirname, "../..");
const generalPath = path.join(root, "bots/Customize/general.lua");
const utilsPath = path.join(root, "bots/FunLib/utils.lua");
const lineupsPath = path.join(root, "docs/specs/measurement-lineups.md");
const FLAGS = ["arbiter", "group", "learned", "fixes", "corefarm", "roshsafe", "heropick", "persona", "mood", "smartchat", "lasthit", "buyback", "teamitems", "smoke", "bank", "ultfight", "harass", "posfit", "wards", "spells", "saveitems", "blink", "lhsafe", "hornsafe", "lanesafe"];
// Tune() names (TuneName in typescript/bots/FunLib/behavior/flags.ts; npm run check keeps them equal).
const TUNES = ["core_farm_until", "regroup_radius", "enemy_group", "core_near", "push_lead", "roshan_first_time", "rosh_kill_time"];
const backup = p => p + ".matchbak";

function fail(msg) {
    console.error(msg);
    process.exit(1);
}

const rawArgs = process.argv.slice(2);
let explore = 0;
let outDir = null;
let freeDraft = false;
let tuneArg = null;
let drillArg = null;
let shortBuild = null;
const args = rawArgs.filter(a => {
    const t = a.match(/^--tune=(.*)$/);
    if (t) {
        tuneArg = t[1];
        return false;
    }
    const sb = a.match(/^--shortbuild=(.*)$/);
    if (sb) {
        shortBuild = sb[1];
        return false;
    }
    const dr = a.match(/^--drill=(.*)$/);
    if (dr) {
        drillArg = dr[1];
        return false;
    }
    const m = a.match(/^--explore=([0-9.]+)$/);
    if (m) explore = Number(m[1]);
    const o = a.match(/^--out=(.+)$/);
    if (o) outDir = path.resolve(o[1]);
    const d = a === "--draft";
    if (d) freeDraft = true;
    return !m && !o && !d;
});
// With --out: read the clean file (the backup, if a setup is active in the repo) and write under outDir.
const readCfg = p => fs.readFileSync(outDir && fs.existsSync(backup(p)) ? backup(p) : p, "utf8");
const writeCfg = (p, text) => {
    const dst = outDir ? path.join(outDir, path.relative(path.join(root, "bots"), p)) : p;
    fs.mkdirSync(path.dirname(dst), { recursive: true });
    fs.writeFileSync(dst, text);
};
const keepBackups = () => {
    if (outDir) return;
    for (const p of [generalPath, utilsPath]) if (!fs.existsSync(backup(p))) fs.copyFileSync(p, backup(p));
};
if (!(explore >= 0 && explore <= 1)) fail("--explore must be between 0 and 1");
if (shortBuild !== null) {
    if (!/^[1-9][0-9]?$/.test(shortBuild)) fail(`--shortbuild takes a whole number of items, 1 to 99 (got "${shortBuild}")`);
    shortBuild = Number(shortBuild);
}
const shortBuildText = shortBuild !== null ? ` shortbuild=${shortBuild}` : "";
// Customize.DebugShortBuild: set for --shortbuild, removed otherwise (test hook, docs/TESTING.md).
const withShortBuild = text => {
    const nl = text.includes("\r\n") ? "\r\n" : "\n";
    text = text.replace(/\r?\nCustomize\.DebugShortBuild = [^\r\n]*/g, "");
    if (shortBuild === null) return text;
    return text.replace(/\r?\nreturn Customize/, `${nl}Customize.DebugShortBuild = ${shortBuild}${nl}return Customize`);
};
// --tune=name=value[,...]: [[name, value]] in the given order, every name in TUNES, every value a finite number.
const tunes = [];
if (tuneArg !== null) {
    const known = `Known: ${TUNES.length ? TUNES.join(", ") : "(none yet)"}`;
    for (const part of tuneArg.split(",").map(s => s.trim()).filter(Boolean)) {
        const m = part.match(/^([a-z0-9_]+)=(.+)$/);
        if (!m) fail(`--tune: "${part}" is not name=value`);
        if (!TUNES.includes(m[1])) fail(`--tune: unknown name "${m[1]}". ${known}`);
        if (tunes.some(([n]) => n === m[1])) fail(`--tune: "${m[1]}" given twice`);
        const v = Number(m[2]);
        if (m[2].trim() === "" || !Number.isFinite(v)) fail(`--tune: "${m[1]}" needs a finite number, got "${m[2]}"`);
        tunes.push([m[1], v]);
    }
    if (!tunes.length) fail(`--tune needs at least one name=value. ${known}`);
}
// --drill=solo|duel[:pos]
let drill = null;
if (drillArg !== null) {
    const m = drillArg.match(/^(solo|duel)(?::([1-5]))?$/);
    if (!m) fail(`--drill takes solo or duel, optionally :<pos 1-5>, e.g. --drill=solo:2 (got "${drillArg}")`);
    drill = { mode: m[1], pos: Number(m[2] || 2) };
    if (freeDraft) fail("--drill needs fixed lineups (the slot is the position); drop --draft");
}
const drillText = drill ? ` drill=${drill.mode}:${drill.pos}` : "";
// Lua for the tune table inside a team's Behavior row, and the summary text.
const tuneLua = tunes.length ? `, tune = { ${tunes.map(([n, v]) => `${n} = ${String(v)}`).join(", ")} }` : "";
const tuneText = tunes.length ? ` tune=${tunes.map(([n, v]) => `${n}=${String(v)}`).join(",")}` : "";
// Customize.DecisionLog: logging on for every match setup.
const withDecisionLog = text => {
    const re = /Customize\.DecisionLog = \{[^}]*\}/;
    const line = `Customize.DecisionLog = { enabled = true, explore = ${explore} }`;
    if (re.test(text)) return text.replace(re, line);
    const nl = text.includes("\r\n") ? "\r\n" : "\n";
    return text.replace(/\r?\nreturn Customize/, nl + line + nl + "return Customize");
};
if (args[0] === "reset") {
    for (const p of [generalPath, utilsPath]) {
        if (fs.existsSync(backup(p))) {
            fs.copyFileSync(backup(p), p);
            fs.unlinkSync(backup(p));
            console.log(`Restored ${path.relative(root, p)}`);
        } else {
            console.log(`No backup for ${path.relative(root, p)}, left as it is`);
        }
    }
    process.exit(0);
}

const parseFlags = arg => {
    if (arg === "none") return []; // "play none": every flag off (baseline OHA), debug prints on
    const on = (arg || "").split(",").map(s => s.trim()).filter(Boolean);
    if (!on.length) fail(`Name the flags, e.g. "arbiter". Known: ${FLAGS.join(", ")}`);
    for (const f of on) if (!FLAGS.includes(f)) fail(`Unknown flag "${f}". Known: ${FLAGS.join(", ")}`);
    return on;
};
const setDebugMode = () => {
    const utils = readCfg(utilsPath);
    if (!/____exports\.DebugMode = (true|false)/.test(utils)) fail("Could not find DebugMode in bots/FunLib/utils.lua");
    writeCfg(utilsPath, utils.replace(/____exports\.DebugMode = (true|false)/, "____exports.DebugMode = true"));
};

if (args[0] === "play") {
    if (drill) fail("--drill is for measurement games (npm run match -- <game> ...), not play");
    const on = parseFlags(args[1]);
    keepBackups();
    let text = readCfg(generalPath);
    const nl = text.includes("\r\n") ? "\r\n" : "\n";
    const row = FLAGS.map(f => `${f} = ${on.includes(f)}`).join(", ") + tuneLua;
    const re = /Customize\.Behavior = \{[\s\S]*?\n\}/;
    if (!re.test(text)) fail("Could not find Customize.Behavior in general.lua");
    text = text.replace(re, `Customize.Behavior = {${nl}    Radiant = { ${row} },${nl}    Dire    = { ${row} },${nl}}`);
    writeCfg(generalPath, withShortBuild(withDecisionLog(text)));
    setDebugMode();
    console.log(`Play setup: flags on both teams (${on.length ? on.join(", ") : "none: baseline OHA"}); heroes as in general.lua. Debug prints on.${shortBuildText}${tuneText}`);
    console.log("When done: npm run match -- reset");
    process.exit(0);
}

const game = Number(args[0]);
// 1-32: screens and confirm runs (pairs 1-8). 33-36: the spell lineup (pair 9), 37-40: the new-hero check lineup (pair 10, measurement-lineups.md).
const maxGame = freeDraft ? 999 : 40;
if (!Number.isInteger(game) || game < 1 || game > maxGame) fail(`Usage: npm run match -- <game 1-${maxGame}> <flag>[,<flag>...] [--draft]   or   npm run match -- reset`);
// "none": every flag off on both teams (plain OHA against plain OHA: the A/A noise check, npm run batch)
const flagsOn = args[1] === "none" ? [] : (args[1] || "").split(",").map(s => s.trim()).filter(Boolean);
if (!flagsOn.length && args[1] !== "none") fail(`Name the flags for the new team, e.g. "arbiter". Known: ${FLAGS.join(", ")}`);
for (const f of flagsOn) if (!FLAGS.includes(f)) fail(`Unknown flag "${f}". Known: ${FLAGS.join(", ")}`);

// Lineups: rows like "| 1 | A | juggernaut | puck | axe | earthshaker | crystal_maiden |"
const lineups = {};
for (const line of fs.readFileSync(lineupsPath, "utf8").split(/\r?\n/)) {
    const m = line.match(/^\|\s*(\d+)\s*\|\s*([AB])\s*\|(.+)\|\s*$/);
    if (!m) continue;
    const heroes = m[3].split("|").map(s => s.trim()).filter(Boolean);
    if (heroes.length === 5) (lineups[m[1]] = lineups[m[1]] || {})[m[2]] = heroes;
}

// Free draft (--draft): every slot 'Random', so hero_selection drafts for both teams; seed ceil(game/2),
// new team Radiant on odd games, Dire on even games.
const FREE = ["Random", "Random", "Random", "Random", "Random"];
const draftSeed = freeDraft ? Math.ceil(game / 2) : null;
const pair = Math.ceil(game / 4);
const rotation = ((game - 1) % 4) + 1;
const lineup = freeDraft ? { A: FREE, B: FREE } : lineups[pair];
if (!lineup || !lineup.A || !lineup.B) fail(`Pair ${pair} is missing from ${path.relative(root, lineupsPath)}`);
const radiantSide = rotation === 1 || rotation === 4 ? "A" : "B";
const direSide = radiantSide === "A" ? "B" : "A";
const newTeam = freeDraft ? (game % 2 === 1 ? "Radiant" : "Dire") : rotation === 1 || rotation === 3 ? "Radiant" : "Dire";

keepBackups();

// general.lua
const eol = s => (s.includes("\r\n") ? "\r\n" : "\n");
let general = readCfg(generalPath);
const nl = eol(general);
const heroTable = (name, heroes) =>
    `Customize.${name} = {${nl}${heroes.map(h => (h === "Random" ? `    'Random',` : `    'npc_dota_hero_${h}',`)).join(nl)}${nl}}`;
const replaceTable = (text, name, value) => {
    const re = new RegExp(`Customize\\.${name} = \\{[\\s\\S]*?\\n\\}`);
    if (!re.test(text)) fail(`Could not find Customize.${name} in general.lua`);
    return text.replace(re, value);
};
// The tune table goes in the new team's row only: the old team plays today's constants.
const flagRow = on => FLAGS.map(f => `${f} = ${on && flagsOn.includes(f)}`).join(", ") + (on ? tuneLua : "");
general = replaceTable(general, "Radiant_Heros", heroTable("Radiant_Heros", lineup[radiantSide]));
general = replaceTable(general, "Dire_Heros", heroTable("Dire_Heros", lineup[direSide]));
general = replaceTable(
    general,
    "Behavior",
    `Customize.Behavior = {${nl}    Radiant = { ${flagRow(newTeam === "Radiant")} },${nl}    Dire    = { ${flagRow(newTeam === "Dire")} },${nl}}`
);
// Customize.Weak_Hero_Cap: 5 for fixed lineups, so hero_selection never swaps a listed "weak" hero
// (at cap 1 it replaced the team's second weak hero in 39% of games); 1, the game default, for free drafts.
if (!/\r?\nCustomize\.Weak_Hero_Cap = [^\r\n]*/.test(general)) fail("Could not find Customize.Weak_Hero_Cap in general.lua");
general = general.replace(/(\r?\n)Customize\.Weak_Hero_Cap = [^\r\n]*/, `$1Customize.Weak_Hero_Cap = ${freeDraft ? 1 : 5}`);
// Customize.Draft_Seed: set for --draft, removed otherwise (no seed: drafts as before).
general = general.replace(/\r?\nCustomize\.Draft_Seed = [^\r\n]*/g, "");
if (draftSeed !== null) general = general.replace(/\r?\nreturn Customize/, `${nl}Customize.Draft_Seed = ${draftSeed}${nl}return Customize`);
// Customize.Drill: set for --drill, removed otherwise. Read only by bots/tools/cs_drill.lua (server side).
general = general.replace(/\r?\nCustomize\.Drill = [^\r\n]*/g, "");
if (drill)
    general = general.replace(
        /\r?\nreturn Customize/,
        `${nl}Customize.Drill = { mode = '${drill.mode}', team = '${newTeam}', pos = ${drill.pos} }${nl}return Customize`
    );
writeCfg(generalPath, withShortBuild(withDecisionLog(general)));

// utils.lua: DebugMode on, for the thrash counter
setDebugMode();

if (freeDraft) {
    console.log(`Game ${game}: free draft, Draft_Seed ${draftSeed}, new team ${newTeam} (team ${newTeam === "Radiant" ? 2 : 3})${shortBuildText}${tuneText}`);
    console.log(`  Radiant: free draft${newTeam === "Radiant" ? `   <- NEW (${flagsOn.join(", ")})` : "   (old)"}`);
    console.log(`  Dire:    free draft${newTeam === "Dire" ? `   <- NEW (${flagsOn.join(", ")})` : "   (old)"}`);
} else {
    console.log(`Game ${game}: pair ${pair}, rotation ${rotation}${shortBuildText}${tuneText}${drillText}`);
    console.log(`  Radiant: lineup ${radiantSide}  ${lineup[radiantSide].join(", ")}${newTeam === "Radiant" ? `   <- NEW (${flagsOn.join(", ")})` : ""}`);
    console.log(`  Dire:    lineup ${direSide}  ${lineup[direSide].join(", ")}${newTeam === "Dire" ? `   <- NEW (${flagsOn.join(", ")})` : ""}`);
}
console.log(`  Debug prints on (thrash counter). Decision log on, explore ${explore}. ${freeDraft ? "The DRAFTFLAG / DRAFTPICK lines show the draft." : "Check the picks match at the start of the game."}`);
