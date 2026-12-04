// Offline tests for the ward rules (flag `wards`): npm test
//
// behavior/wards_rules.ts is pure (no game API), so the same source the game runs as Lua is transpiled here to
// JavaScript and checked: map sides, spot weights and rotation, the weighted pick, the sentry stock and the
// fight test.
const fs = require("fs");
const os = require("os");
const path = require("path");
const ts = require("typescript");

const SRC = path.join(__dirname, "..", "bots", "FunLib", "behavior", "wards_rules.ts");
const OUT = fs.mkdtempSync(path.join(os.tmpdir(), "wards-test-"));
const js = ts.transpileModule(fs.readFileSync(SRC, "utf8"), { compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2019 } }).outputText;
fs.writeFileSync(path.join(OUT, "wards_rules.js"), js);
const R = require(path.join(OUT, "wards_rules.js"));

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
function near(name, got, want, eps = 1e-6) {
    if (Math.abs(got - want) <= eps) passed++;
    else {
        failed++;
        console.log(`FAIL ${name}: got ${got}, want ${want}`);
    }
}

// --- Geometry.
near("dist", R.Dist({ x: 0, y: 0 }, { x: 3, y: 4 }), 5);
near("segment inside", R.DistToSegment({ x: 5, y: 3 }, { x: 0, y: 0 }, { x: 10, y: 0 }), 3);
near("segment past end", R.DistToSegment({ x: 13, y: 4 }, { x: 0, y: 0 }, { x: 10, y: 0 }), 5);
near("segment degenerate", R.DistToSegment({ x: 3, y: 4 }, { x: 0, y: 0 }, { x: 0, y: 0 }), 5);

// --- Sides: Radiant (2) is bottom-left, Dire (3) top-right.
eq("radiant own", R.SideOf({ x: -4000, y: -3000 }, 2), "own");
eq("radiant river", R.SideOf({ x: 500, y: -200 }, 2), "river");
eq("radiant enemy", R.SideOf({ x: 2000, y: 1000 }, 2), "enemy");
eq("radiant deep", R.SideOf({ x: 4000, y: 3000 }, 2), "deep");
eq("dire own", R.SideOf({ x: 4000, y: 3000 }, 3), "own");
eq("dire deep", R.SideOf({ x: -4000, y: -3000 }, 3), "deep");

// --- Spot value.
const ctx = (o = {}) => Object.assign({ team: 2, from: { x: 0, y: 0 }, ahead: false, plan: null, roshan: [], now: 1200 }, o);
eq("own spot base", R.SpotValue({ x: -3000, y: -1000 }, ctx()), 1);
eq("enemy half", R.SpotValue({ x: 2000, y: 1000 }, ctx()), R.ENEMY_HALF_FACTOR);
eq("deep not ahead", R.SpotValue({ x: 4000, y: 3000 }, ctx()), 0);
eq("deep ahead", R.SpotValue({ x: 4000, y: 3000 }, ctx({ ahead: true })), R.DEEP_AHEAD_FACTOR);
eq("plan bonus", R.SpotValue({ x: -3000, y: -1000 }, ctx({ plan: { x: -3500, y: -1000 } })), R.PLAN_BONUS);
eq("plan far", R.SpotValue({ x: -3000, y: -1000 }, ctx({ plan: { x: 3000, y: 1000 } })), 1);
eq("roshan bonus", R.SpotValue({ x: -2500, y: 2000 }, ctx({ roshan: [{ x: -2984, y: 2349 }] })), R.ROSHAN_BONUS);

// --- Recency: rotation.
eq("never used", R.Recency(undefined, 1000), 1);
near("just used", R.Recency(1000, 1000), R.RECENT_FACTOR);
near("half recent", R.Recency(1000, 1000 + R.RECENT_TIME / 2), (R.RECENT_FACTOR + R.USED_FACTOR) / 2);
near("used long ago", R.Recency(0, 1000), R.USED_FACTOR);
const wFresh = R.SpotWeight({ x: -3000, y: -1000 }, undefined, ctx({ from: { x: -3000, y: -1000 } }));
const wUsed = R.SpotWeight({ x: -3000, y: -1000 }, 1100, ctx({ from: { x: -3000, y: -1000 } }));
eq("used spot weighs less", wUsed < wFresh / 3, true);
const wFar = R.SpotWeight({ x: -3000, y: -1000 }, undefined, ctx({ from: { x: -6000, y: -1000 } }));
near("distance cost", wFar, wFresh / 2);

// --- Weighted pick.
eq("pick none", R.PickWeighted([0, 0], 0.5), [-1, 0]);
eq("pick first", R.PickWeighted([1, 3], 0.1), [0, 2]);
eq("pick second", R.PickWeighted([1, 3], 0.5), [1, 1]);
eq("pick skips zero", R.PickWeighted([0, 2, 0, 2], 0.99), [3, 2]);
eq("pick ties rank by order", R.PickWeighted([2, 2], 0.1), [0, 1]);
// Distribution: 10000 evenly spaced rolls follow the weights.
{
    const w = [1, 2, 3, 4];
    const n = [0, 0, 0, 0];
    for (let i = 0; i < 10000; i++) n[R.PickWeighted(w, (i + 0.5) / 10000)[0]]++;
    eq("pick distribution", n, [1000, 2000, 3000, 4000]);
}
// Rotation: with a pick recorded as used, a team spreads over its spots (8 equal spots, 19 wards in 40 min).
{
    let seed = 12345;
    const rnd = () => ((seed = (seed * 16807) % 2147483647) - 1) / 2147483646;
    const spots = [];
    for (let i = 0; i < 8; i++) spots.push({ x: -4000 + i * 300, y: -2000 });
    const usedAt = {};
    const picked = new Set();
    for (let k = 0; k < 19; k++) {
        const now = 120 * k;
        const c = ctx({ from: { x: -3000, y: -2000 }, now });
        const w = spots.map((s, i) => R.SpotWeight(s, usedAt[i], c));
        const [i] = R.PickWeighted(w, rnd());
        usedAt[i] = now;
        picked.add(i);
    }
    eq("rotation covers most spots", picked.size >= 6, true);
}

// --- Sentry stock.
const sc = (o = {}) => Object.assign({ now: 600, pos: 5, charges: 0, gold: 400, cost: 50, need: 250, stock: 5, freeSlot: true, courierBusy: false }, o);
eq("sentry buy", R.WantSentry(sc()), true);
eq("sentry core", R.WantSentry(sc({ pos: 3 })), false);
eq("sentry early", R.WantSentry(sc({ now: 400 })), false);
eq("sentry enough", R.WantSentry(sc({ charges: 2 })), false);
eq("sentry one more", R.WantSentry(sc({ charges: 1 })), true);
eq("sentry poor", R.WantSentry(sc({ gold: 240 })), false);
eq("sentry margin", R.WantSentry(sc({ gold: 250, need: 0 })), true);
eq("sentry buyback reserve", R.WantSentry(sc({ gold: 900, need: 1000 })), false);
eq("sentry no stock", R.WantSentry(sc({ stock: 0 })), false);
eq("sentry no slot", R.WantSentry(sc({ freeSlot: false })), false);
eq("sentry courier", R.WantSentry(sc({ courierBusy: true })), false);

// --- Fight likely.
const allies3 = [
    { x: 0, y: 0 },
    { x: 500, y: 0 },
    { x: 0, y: 700 },
];
eq("fight 3 allies enemy near", R.FightLikely(allies3, { x: 0, y: 0 }, [{ x: 2000, y: 0 }], 2000, 2500), true);
eq("fight 2 allies", R.FightLikely(allies3.slice(0, 2), { x: 0, y: 0 }, [{ x: 1000, y: 0 }], 2000, 2500), false);
eq("fight no enemy near", R.FightLikely(allies3, { x: 0, y: 0 }, [{ x: 6000, y: 0 }], 2000, 2500), false);
eq("fight ally far", R.FightLikely([{ x: 0, y: 0 }, { x: 500, y: 0 }, { x: 5000, y: 0 }], { x: 0, y: 0 }, [{ x: 500, y: 500 }], 2000, 2500), false);
{
    const c = R.Centroid(allies3, { x: 0, y: 0 }, 2000);
    near("centroid x", c.x, 500 / 3);
    near("centroid y", c.y, 700 / 3);
}

console.log(`wards: ${passed} passed, ${failed} failed`);
if (failed > 0) process.exit(1);
