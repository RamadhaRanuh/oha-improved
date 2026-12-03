// Offline tests for the laning harass rules (flag `harass`): npm test
//
// behavior/harass_rules.ts is pure (no game API), so the same source the game runs as Lua is transpiled here to
// JavaScript and checked: melee / reach, target choice, the safety gate and the last-hit look-ahead.
const fs = require("fs");
const os = require("os");
const path = require("path");
const ts = require("typescript");

const SRC = path.join(__dirname, "..", "bots", "FunLib", "behavior", "harass_rules.ts");
const OUT = fs.mkdtempSync(path.join(os.tmpdir(), "harass-test-"));
const js = ts.transpileModule(fs.readFileSync(SRC, "utf8"), { compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2019 } }).outputText;
fs.writeFileSync(path.join(OUT, "harass_rules.js"), js);
const R = require(path.join(OUT, "harass_rules.js"));

let failed = 0;
let passed = 0;
function eq(name, got, want) {
    const ok = JSON.stringify(got) === JSON.stringify(want);
    if (ok) passed++;
    else {
        failed++;
        console.log(`FAIL ${name}: got ${JSON.stringify(got)}, want ${JSON.stringify(want)}`);
    }
}

// --- Melee and reach.
eq("melee 150", R.IsMelee(150), true);
eq("melee 300", R.IsMelee(300), true);
eq("ranged 550", R.IsMelee(550), false);
eq("reach ranged", R.Reach(600), 750);
eq("reach melee", R.Reach(150), 200);

// --- Target choice.
const c = (dist, hp, underTower = false) => ({ dist, hp, underTower });
eq("no candidates", R.PickTarget([], 700), [-1, "notarget"]);
eq("out of reach", R.PickTarget([c(800, 0.5)], 700), [-1, "notarget"]);
eq("one in reach", R.PickTarget([c(800, 0.2), c(650, 0.9)], 700), [1, ""]);
eq("lower hp first", R.PickTarget([c(500, 0.8), c(690, 0.4)], 700), [1, ""]);
eq("same hp: closer", R.PickTarget([c(600, 0.5), c(400, 0.5)], 700), [1, ""]);
eq("under tower skipped", R.PickTarget([c(400, 0.1, true), c(600, 0.9)], 700), [1, ""]);
eq("only under tower", R.PickTarget([c(400, 0.1, true)], 700), [-1, "tower"]);
eq("under tower but out of reach", R.PickTarget([c(900, 0.1, true)], 700), [-1, "notarget"]);

// --- Safety.
const s = (o) => Object.assign({ hp: 0.9, melee: false, creepsNear: 0, enemiesNear: 1, alliesNear: 1, atTower: false }, o);
eq("safe", R.SafetySkip(s({})), "");
eq("ranged hp 0.55 ok", R.SafetySkip(s({ hp: 0.55 })), "");
eq("ranged hp 0.5 low", R.SafetySkip(s({ hp: 0.5 })), "hp_low");
eq("melee hp 0.55 low", R.SafetySkip(s({ hp: 0.55, melee: true })), "hp_low");
eq("melee hp 0.65 ok", R.SafetySkip(s({ hp: 0.65, melee: true })), "");
eq("tower", R.SafetySkip(s({ atTower: true })), "tower");
eq("2 creeps ok", R.SafetySkip(s({ creepsNear: 2 })), "");
eq("3 creeps", R.SafetySkip(s({ creepsNear: 3 })), "creeps");
eq("1v1 ok", R.SafetySkip(s({ enemiesNear: 1, alliesNear: 1 })), "");
eq("2v1 outnumbered", R.SafetySkip(s({ enemiesNear: 2, alliesNear: 1 })), "outnumbered");
eq("2v2 ok", R.SafetySkip(s({ enemiesNear: 2, alliesNear: 2 })), "");
eq("hp first", R.SafetySkip(s({ hp: 0.3, atTower: true, creepsNear: 5, enemiesNear: 3 })), "hp_low");

// --- Last-hit look-ahead: one attack period, within 1.2..2.0 s.
eq("ahead short", R.LhAhead(0.8), 1.2);
eq("ahead mid", R.LhAhead(1.5), 1.6);
eq("ahead long", R.LhAhead(2.5), 2.0);

console.log(`harass rules: ${passed} passed, ${failed} failed`);
process.exit(failed ? 1 : 0);
