// Offline tests for the drafting helpers of flag `posfit` (behavior/posfit.ts, used by bots/hero_selection.lua): npm test
//
// posfit.ts is pure, so the same source the game runs as Lua is transpiled here to JavaScript. Besides the helpers,
// a model of the flagged team's draft (pool rule, role conditions, fit score, top-5 fuzz, as in hero_selection.lua)
// runs over the real hero weights and roles to check pool sizes and variety: with no enemy pick to counter (the pick
// where fit alone decides), no hero may take more than 25% of a position.
const fs = require("fs");
const os = require("os");
const path = require("path");
const ts = require("typescript");

const ROOT = path.join(__dirname, "..", "..");
const OUT = fs.mkdtempSync(path.join(os.tmpdir(), "posfit-test-"));
{
    const src = fs.readFileSync(path.join(ROOT, "typescript/bots/FunLib/behavior/posfit.ts"), "utf8");
    const js = ts.transpileModule(src, { compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2019 } }).outputText;
    fs.writeFileSync(path.join(OUT, "posfit.js"), js);
}
const P = require(path.join(OUT, "posfit.js"));

let failed = 0;
let passed = 0;
function check(name, ok, detail) {
    if (ok) passed++;
    else {
        failed++;
        console.log(`FAIL ${name}${detail !== undefined ? ": " + detail : ""}`);
    }
}
function eq(name, got, want) {
    check(name, got === want, `got ${JSON.stringify(got)}, want ${JSON.stringify(want)}`);
}

// --- Hero data from the TypeScript sources the game's Lua is built from.
const enumText = fs.readFileSync(path.join(ROOT, "typescript/bots/ts_libs/dota/heroes.ts"), "utf8");
const unit = {};
for (const m of enumText.matchAll(/^\s*(\w+) = "(npc_dota_hero_\w+)"/gm)) unit[m[1]] = m[2];
const W = {};
for (const m of fs.readFileSync(path.join(ROOT, "typescript/bots/FunLib/aba_hero_pos_weights.ts"), "utf8").matchAll(/\[HeroName\.(\w+)\]: \[([\d,\s]+)\]/g))
    W[unit[m[1]]] = m[2].split(",").map(Number);
const R = {};
for (const m of fs.readFileSync(path.join(ROOT, "typescript/bots/FunLib/aba_hero_roles_map.ts"), "utf8").matchAll(/\[HeroName\.(\w+)\]: \{([^}]*)\}/g)) {
    const roles = {};
    for (const r of m[2].matchAll(/(\w+): (\d+)/g)) roles[r[1]] = Number(r[2]) > 0;
    R[unit[m[1]]] = roles;
}
const has = (h, role) => !!(R[h] && R[h][role]);
const sel = fs.readFileSync(path.join(ROOT, "bots/hero_selection.lua"), "utf8");
const weakBlock = (sel.match(/local WeakHeroes = \{([\s\S]*?)\n\}/) || [, ""])[1];
const WEAK = new Set([...weakBlock.matchAll(/'(npc_dota_hero_\w+)'/g)].map(m => m[1]));
check("hero data parsed", Object.keys(W).length > 120 && Object.keys(R).length > 120 && WEAK.size > 10, `${Object.keys(W).length} weights, ${Object.keys(R).length} roles, ${WEAK.size} weak`);

const H = name => `npc_dota_hero_${name}`;

// --- FitBonus / FitScore
eq("fit 50", P.FitBonus(50), 0);
eq("fit 100", P.FitBonus(100), 2);
eq("fit 75", P.FitBonus(75), 1);
eq("fit score adds roll * jitter", P.FitScore(75, 0.5), 1 + 0.5 * P.FIT_JITTER);

// --- MidMinWeight: ranged free, melee 60, melee against a ranged mid 75.
eq("ranged mid", P.MidMinWeight(true, true), 0);
eq("melee mid, enemy unknown", P.MidMinWeight(false, undefined), 60);
eq("melee mid, enemy melee", P.MidMinWeight(false, false), 60);
eq("melee mid, enemy ranged", P.MidMinWeight(false, true), 75);
// The user's examples: Kunkka (melee, 85) passes against a ranged mid, Kez (melee, 40) does not.
eq("kunkka weight", W[H("kunkka")][1], 85);
check("kunkka mid vs ranged", W[H("kunkka")][1] >= P.MidMinWeight(has(H("kunkka"), "ranged"), true));
check("kez not a mid", W[H("kez")][1] < P.MidMinWeight(has(H("kez"), "ranged"), undefined));
check("kez not in the mid pool", !P.PoolKeeps(W[H("kez")][1], 2, has(H("kez"), "ranged")));

// --- PoolKeeps
eq("pool 49", P.PoolKeeps(49, 1, false), false);
eq("pool 50", P.PoolKeeps(50, 1, false), true);
eq("pool melee mid 55", P.PoolKeeps(55, 2, false), false);
eq("pool ranged mid 55", P.PoolKeeps(55, 2, true), true);
eq("pool melee mid 60", P.PoolKeeps(60, 2, false), true);
eq("pool melee offlane 55", P.PoolKeeps(55, 3, false), true);

// --- GuessEnemyMid
eq("guess none", P.GuessEnemyMid([], W), undefined);
eq("guess sf", P.GuessEnemyMid([H("crystal_maiden"), H("nevermore"), H("axe")], W), H("nevermore"));
eq("guess skips a carry whose best is pos 1", P.GuessEnemyMid([H("antimage")], W), undefined);
eq("guess unknown hero", P.GuessEnemyMid(["npc_dota_hero_nobody"], W), undefined);
eq("guess highest mid weight", P.GuessEnemyMid([H("lina"), H("obsidian_destroyer")], W), W[H("lina")][1] > W[H("obsidian_destroyer")][1] ? H("lina") : H("obsidian_destroyer"));
{
    const w = { a: [70, 70, 0, 0, 0], b: [80, 65, 0, 0, 0], c: [0, 59, 0, 0, 0] };
    eq("guess tie with pos 1 counts", P.GuessEnemyMid(["b", "a"], w), "a");
    eq("guess below 60", P.GuessEnemyMid(["c"], w), undefined);
}

// --- Model of the flagged team's draft (hero_selection.lua, posfit on).
function rng(seed) {
    let s = seed % 2147483647 || 1;
    return () => {
        s = (s * 48271) % 2147483647;
        return (s - 1) / 2147483646;
    };
}
const HEROES = Object.keys(W).sort();
// GetPositionedPoolFit: weight rule, weak heroes 3 in 10, sorted by weight, plain OHA's role conditions, top 35.
function pool(pos, rand) {
    const order = HEROES.slice();
    for (let n = order.length - 1; n > 0; n--) {
        const j = Math.floor(rand() * (n + 1));
        [order[n], order[j]] = [order[j], order[n]];
    }
    const list = [];
    for (const h of order) {
        const w = W[h][pos - 1];
        if (P.PoolKeeps(w, pos, has(h, "ranged")) && (!WEAK.has(h) || Math.floor(rand() * 10) + 1 > 7)) list.push({ h, w });
    }
    list.sort((a, b) => b.w - a.w);
    const out = [];
    let count = 0;
    for (const { h, w } of list) {
        const dur = lim => count <= lim && has(h, "durable");
        const ok =
            ((pos === 1 || pos === 2) && (dur(6) || has(h, "disabler") || has(h, "nuker"))) ||
            (pos === 3 && (!has(h, "ranged") || w > 50) && (dur(6) || has(h, "initiator") || (has(h, "disabler") && has(h, "durable")))) ||
            (pos === 4 && has(h, "support") && (dur(4) || has(h, "disabler") || has(h, "healer") || has(h, "initiator"))) ||
            (pos === 5 && has(h, "support") && (has(h, "ranged") || w >= 60) && (has(h, "disabler") || has(h, "healer") || has(h, "initiator")));
        if (ok) {
            out.push(h);
            count++;
            if (out.length >= 35) break;
        }
    }
    return out;
}
// The pick with nothing to counter: fit score with its random term, best first, then the top-5 fuzz.
function pick(pos, cands, rand) {
    const scored = cands.map(h => ({ h, s: P.FitScore(W[h][pos - 1], rand()) })).sort((a, b) => b.s - a.s).slice(0, 5);
    const roll = Math.floor(rand() * 100) + 1;
    let cum = 0;
    for (const [i, w] of [35, 25, 20, 12, 8].entries()) {
        cum += w;
        if (roll <= cum && scored[i]) return scored[i].h;
    }
    return scored[0].h;
}
const SEEDS = 4000;
for (let pos = 1; pos <= 5; pos++) {
    const rand = rng(1000 + pos);
    const counts = {};
    let minPool = Infinity;
    let misfit = 0;
    for (let s = 0; s < SEEDS; s++) {
        const p = pool(pos, rand);
        minPool = Math.min(minPool, p.length);
        const h = pick(pos, p, rand);
        counts[h] = (counts[h] || 0) + 1;
        if (W[h][pos - 1] < 50) misfit++;
    }
    const top = Object.entries(counts).sort((a, b) => b[1] - a[1]);
    const share = top[0][1] / SEEDS;
    console.log(
        `pos ${pos}: pool >= ${minPool}, ${top.length} heroes picked, top ${top
            .slice(0, 4)
            .map(([h, n]) => `${h.replace("npc_dota_hero_", "")} ${((100 * n) / SEEDS).toFixed(0)}%`)
            .join(", ")}`
    );
    check(`pos ${pos} pool size`, minPool >= P.POOL_MIN_SIZE, `smallest pool ${minPool}`);
    check(`pos ${pos} variety`, share <= 0.25, `${top[0][0]} takes ${(100 * share).toFixed(0)}%`);
    check(`pos ${pos} at least 8 heroes`, top.length >= 8, `${top.length}`);
    eq(`pos ${pos} misfits`, misfit, 0);
}

console.log(`${passed} passed, ${failed} failed`);
process.exit(failed ? 1 : 0);
