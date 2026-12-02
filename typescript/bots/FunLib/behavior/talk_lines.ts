/**
 * The chat line bank for behavior/talk (flag `smartchat`). Pure data: compiles to Lua and to JavaScript.
 *
 * Built from how human Dota players trash talk in all chat (Lim et al. 2024, Southeast Asian /all chat logs;
 * Halonen 2024, a 3-million-word Dota chat corpus): taunts right after small wins, a bare "?" after an enemy
 * mistake, provocations even while losing, minimising the enemy's success ("lucky"), quoting scores,
 * challenges, throwing a player's own trash talk back after killing them, flaming one's own team in all
 * chat, and short lowercase messages full of lol / gg / ez / wp / u.
 *
 * Harsh lines mix in Southeast Asian pub swearing the way SEA players type it: Indonesian (anjing, bangsat,
 * goblok, tolol, bego, kontol, cupu, bacot, mampus, kampret), Javanese (asu, jancok, cok, ndasmu) and
 * Filipino (tangina / putangina, gago, bobo, tanga, ulol, tarantado, yawa, "pa more", "daw").
 *
 * Placeholders: {t} target hero nickname, {tk} target kills-deaths, {d} target deaths, {me} speaker
 * nickname, {mk} speaker kills-deaths, {ally} a teammate's nickname, {q} the target's own earlier words,
 * {score} team kills "ours-theirs", {n} how many times (kill_again, death_again). A line with a placeholder that cannot be filled is skipped.
 * "|" splits a line into a burst of separate messages.
 *
 * Tiers: `mild` lines are used at every trash-talk level; `harsh` lines (swearing, mom jokes, touch-grass
 * roasts) only at Trash_Talk_Level 3. Persona lines are added to the pool twice, so a persona's voice shows.
 * Rule for every line: it has to be funny. No slurs, nothing about self-harm (tests/talk.test.js checks).
 */
import type { PersonaName } from "./persona";

export interface LineSet {
    mild: string[];
    harsh?: string[];
    persona?: Partial<Record<PersonaName, string[]>>;
}

export type Kind =
    | "kill"
    | "revenge"
    | "throwback"
    | "streak"
    | "first_blood"
    | "death_tilt"
    | "death_calm"
    | "flame_team"
    | "fight_won"
    | "fight_lost"
    | "cocky"
    | "desperate"
    | "our_ancient_low"
    | "their_ancient_low"
    | "game_start"
    | "pile_on"
    | "reply_qmark"
    | "reply_report"
    | "reply_bot"
    | "reply_mom"
    | "reply_ez"
    | "reply_insult"
    | "reply_challenge"
    | "reply_excuse"
    | "reply_chill"
    | "reply_end_ahead"
    | "reply_end_behind"
    | "reply_gg_ahead"
    | "reply_gg_behind"
    | "reply_compliment"
    | "reply_laugh"
    | "reply_greet"
    | "reply_question"
    | "reply_unknown"
    // Memory within the game.
    | "kill_again"
    | "same_spot"
    | "remember_fb"
    | "death_again"
    | "death_smurf"
    // Human moments.
    | "wrong_chat"
    | "afk_excuse"
    | "muted"
    | "muted_same"
    // A burst of short laughs / question marks, about half a second apart.
    | "spam"
    // More banter.
    | "died_to_creeps"
    | "feeder"
    | "banter_back"
    | "banter_pile"
    | "hero_taunt"
    | "hero_self"
    // Game sense (2026-11-21): lines about what is happening in the game.
    | "multi_kill"
    | "shutdown"
    | "kill_underdog"
    | "kill_behind"
    | "fight_won_behind"
    | "comeback"
    | "throw"
    | "tower_taken"
    | "tower_lost"
    | "aegis"
    | "laning_brag";

export const LINES: Record<Kind, LineSet> = {
    kill: {
        mild: [
            "?",
            "??",
            "ez",
            "ez xDDDD",
            "xd",
            "xD",
            "sit the fuck up",
            "sit down dumbass {t}",
            "next",
            "{tk} lol",
            "free",
            "putang ina mo",
            "thx for the gold {t}",
            "bitch nice try",
            "sleep tight {t}",
            "KONTOOLLLLLL",
            "lmao",
            "too slow bitch",
            "bro walked straight into me LMAO",
            "go farm jungle {t}, its safer",
            "didnt even need ult",
            "deleted",
            "{t} more like free gold",
            "was that the plan?",
            "where u going {t}",
            "that tp was a mistake huh",
            "{t} the walking bounty rune",
            "u ok {t}?",
            "this shit is free mmr",
            "outplayed|lol",
        ],
        harsh: [
            "sit the fuck down {t}",
            "holy shit {t} ur so bad, uninstall man",
            "what the fuck was that {t}",
            "{tk} jesus christ thats a braindead move",
            "who taught u this game, ur mom?",
            "bro go back to turbo {t}",
            "touch grass {t}, the grass misses u xDD",
            "even my courier dodges better than u",
            "is ur monitor on xd {t}",
            "delete dota, jsut apply a job xDD",
            "were u even holding the mouse",
            "ur mom plays {t} better and shes afk",
            "{tk}. uninstall. today.",
            "get fucked {t} lmao",
            "bro is a walking ATM LMAO",
            "LMAO ur parents should've abort you, fucking worthless {t}",
            "that was so bad i almost felt sorry|almost",
            "tolol bgt {t} anjing",
            "goblok, {tk} masih berani main {t}?",
            "ez lang gago",
            "bobo amp {t}",
            "tangina {t} ang bobo mo",
            "MAMPUS",
            "mampus lu {t} xD",
            "bangsat {t} {tk} lmao",
            "kontol, gampang bgt",
            "ulol {t}, uwi ka na",
            "gago ka {t}, {tk} pa more",
            "cupu bgt {t}, balik ke turbo sana",
            "putangina {t} ur a bounty rune with legs",
            "{t} plays like his wifi runs on tai ayam",
            "kampret, i farm u faster than creeps",
            "yawa {t}, unsa man na",
            "asu tenan, {t} feeds like its his part time job",
            "tarantado {t} ang tanga mo",
            "cok, gampang tenan",
            "holy fuck {t}, even the courier has more kills",
            "{t} so bad the creeps are flaming him",
        ],
        persona: {
            bully: ["get tf off my LANEEE {t}", "u dont want this lane {t}", "again?", "ur afraid of me now right", "lane gw ini anjing, minggir"],
            playmaker: ["found u {t}", "smoke diff", "i'll be back {t}", "ward ur jungle lol"],
            greedy: ["thx for coming to my jungle", "farming u is faster than creeps", "salamat sa gold gago"],
            hothead: ["SIT", "EZZZZ", "GET REKT {t}", "MAMPUS ANJING", "TANGINA EZ"],
            guardian: ["sorry {t}", "oops"],
        },
    },
    revenge: {
        mild: [
            "remember me bitch {t}?",
            "told u im coming {t}",
            "WHO said EZZZZ???!!!",
            "who's laughing now",
            "u had ur fun, now sit the fuck down",
            "i was waiting for this all game {t}",
            "payback",
            "1-1 {t}",
            "karma {t}",
        ],
        harsh: [
            "payback bitch",
            "remember me now {t}? fuck off",
            "thats for earlier u little shit",
            "mampus lu {t}, karma anjing",
            "balik ka ulit {t}, gago",
            "inget gw ga {t}? bangsat",
            "tangina, payback {t}",
            "lunas ya anjing",
        ],
        persona: { hothead: ["REVENGE", "HOW DOES IT FEEL {t}", "BALAS DENDAM ANJING"] },
    },
    throwback: {
        mild: [
            '"{q}" lmao',
            "{q}? ok buddy",
            "still {q} {t}?",
            "typing {q} then dying, classic",
            "remember when u said {q}",
            "{q}|lol",
        ],
        harsh: [
            '"{q}" he said|then died',
            "{q} my ass {t}",
            "type {q} again, i dare u",
            "bacot doang lu {t}",
            '"{q}" katanya|terus mati anjing',
            '"{q}" daw|tapos patay lol gago',
            "{q}? bobo amp",
            "{q} ndasmu",
        ],
    },
    streak: {
        mild: [
            "{mk} btw",
            "{mk} whos carrying who",
            "im the problem? {mk}",
            "{mk}, somebody stop me pls",
            "ward ur jungle lol {mk}",
            "{mk} and its not even close",
        ],
        harsh: [
            "{mk} u guys are fucking free",
            "{mk}, are u all on ur phones?",
            "{mk} kalian semua cupu anjing",
            "{mk} ang bobo nyo lahat",
            "{mk}, fucking free farm, makasih",
            "{mk} holy shit is ur whole team afk",
        ],
    },
    first_blood: {
        mild: [
            "first blood ez NOOBBBBB",
            "fb lol!!!",
            "gg already",
            "1-0",
            "glhf... well not for u {t}",
            "that was fast, like playing with a fucking kid",
        ],
        harsh: [
            "first blood, first of many {t}",
            "{t} fb, what a fucking start",
            "fb anjing, cupu",
            "first blood, tangina ang bilis",
            "{t} fb, gg ez noob",
            "fb, {t} u fucking donation box",
        ],
    },
    death_tilt: {
        mild: [
            "lucky",
            "xDDD",
            "LOL",
            "LMAO",
            "lucky {t}",
            "nice ult spam",
            "ok {t} u got one, congrats",
            "lag",
            "wtf",
            "this hero is broken",
            "enjoy it while it lasts {t}",
            "u wont get another one",
            "i was afk",
            "report {t} maphack",
            "my team watching like its a movie",
            "ok that was bs",
            "how",
            "imagine needing 3 heroes for me lol",
        ],
        harsh: [
            "fucking lag",
            "WTF",
            "lucky piece of shit",
            "ok {t} enjoy it, its ur only kill all game",
            "this game is fucking rigged",
            "anjing lag",
            "bangsat lucky",
            "tangina, lucky ka lang",
            "putangina ng lag na to",
            "kontol, ga adil",
            "WTF ANJING",
            "lucky as fuck {t}",
            "fuck this hero, fuck this game",
            "jancok, hoki doang",
        ],
        persona: {
            hothead: ["WTF", "LUCKY", "HOW IS THAT FAIR", "ANJING ANJING ANJING", "PUTANGINA"],
            greedy: ["my farm|my precious farm", "i was 2 hits from my item", "farm gw anjing"],
            bully: ["u needed help for that lol", "1v1 me without ur team {t}", "sini 1v1 kalo berani {t}"],
        },
    },
    death_calm: {
        mild: ["wp", "my bad", "nice one", "ok that was clean", "fair", "wp {t}", "well played"],
        harsh: ["wp anjir", "ok fair, gago ka", "wp, bangsat"],
        persona: { guardian: ["sorry team", "i'll ward better", "my fault guys"] },
    },
    flame_team: {
        mild: [
            "{ally} where were u",
            "{ally} are u farming or sightseeing",
            "nice tp {ally}, 10 seconds late",
            "5v1 lmao my team",
            "{ally} buy wards or uninstall",
            "thanks for the help team",
            "{ally} report",
            "im playing 1v5 here",
            "{ally} still farming that jungle huh",
            "ok team, i'll do it alone again",
        ],
        harsh: [
            "{ally} where the fuck were u",
            "{ally} ur useless",
            "my team is a fucking charity",
            "{ally} even a creep would have helped",
            "who picked {ally} lmao",
            "{ally} goblok, where the fuck were u",
            "{ally} tolol, buy wards",
            "{ally} bobo amp",
            "{ally} ang tanga mo talaga",
            "my team is full of fucking goblok",
            "{ally} afk farming like a kampret",
            "{ally} gago, tp na!",
            "{ally} anjing lu ngapain aja",
        ],
        persona: {
            hothead: ["THIS TEAM", "{ally} WAKE UP", "{ally} GOBLOK", "TANGINA NG TEAM KO"],
            greedy: ["supports no wards again", "{ally} stack a camp for once"],
        },
    },
    fight_won: {
        mild: ["?", "ez game", "where u going lol", "next", "gg go next", "team diff", "all of u sit", "lol", "ff?", "teamfight diff"],
        harsh: [
            "get fucked lmao",
            "that was embarrassing to watch",
            "holy shit u guys are bad",
            "5 man and still lost lmao",
            "ez anjing",
            "mampus semua",
            "patay kayong lahat gago",
            "{score} lmao fucking free",
            "putangina ang dali",
            "gg ez bangsat",
        ],
        persona: { hothead: ["EZZZZ", "????", "MAMPUS"], playmaker: ["perfect", "too easy"], bully: ["who's next", "come back for more"] },
    },
    fight_lost: {
        mild: ["END", "gg", "report my team", "this team lol", "who initiated that, my grandma?", "{ally} nice bkb", "lucky fight", "u needed all 5 for that lol"],
        harsh: [
            "what the fuck was that team",
            "{ally} ur fucking blind",
            "unbelievable shit",
            "my team is a war crime",
            "tim gw goblok semua",
            "tangina ng team ko",
            "who the fuck initiated",
            "anjing kalah lagi",
            "{ally} gago ka",
        ],
        persona: { hothead: ["I QUIT", "WHY DID WE FIGHT", "BANGSAT"], guardian: ["we needed to wait", "regroup pls"] },
    },
    cocky: {
        mild: ["end?", "ff at 20", "gg next", "want us to wait for u to farm?", "{score} lol", "this is like playing vs bots", "are u guys bots?", "can we end, i have dinner"],
        harsh: [
            "ur team is fucking hopeless",
            "{score}, just alt f4",
            "i've seen better teams in turbo",
            "{score}, cupu anjing",
            "end na lang kayo, mga bobo",
            "ur team is a fucking daycare",
            "{score} lmao kalian main pake kaki?",
        ],
    },
    desperate: {
        mild: ["gg", "end", "ok ok u win", "this game is cursed", "{ally} carry us pls", "comeback team", "high ground defence inc", "one fight and we're back"],
        harsh: ["my team is fucking trash", "who drafted this shit", "tangina, sino nag draft nito", "tim gw kontol semua", "this team is fucking cursed"],
    },
    our_ancient_low: {
        mild: ["gg", "gg wp", "report {ally}", "end it", "we'll get u next time"],
        harsh: ["gg my team is shit", "ok whatever, gg", "gg anjing, tim tolol", "gg tangina"],
    },
    their_ancient_low: {
        mild: ["gg ez", "gg no re", "gg go next", "commend me", "ez mmr", "gg wp|well, gg"],
        harsh: ["gg ez, uninstall", "gg ez noobs", "gg ez cupu", "gg ez mga bobo", "gg, go uninstall gago"],
    },
    game_start: {
        mild: ["glhf", "gl", "gl hf", "lets go", "plz no report", "mid or feed", "gl, u'll need it", "gas", "gl hf mga lods"],
        persona: { bully: ["ez"], guardian: ["gl hf all"] },
    },
    pile_on: {
        mild: ["lol", "+1", "this guy", "{t} typing more than farming", "lmao", "^"],
        harsh: ["{t} shut up and play", "someone mute this clown", "{t} bacot", "{t} tahimik ka na lang gago", "+1 tolol", "someone mute this kampret"],
    },
    reply_qmark: {
        mild: ["?", "??", "what", "???", "use words", "question mark guy", "keyboard broken?"],
        harsh: ["? ur mom", "? apa lu anjing", "? ano gago"],
    },
    reply_report: {
        mild: ["report urself", "reported for being bad", "go ahead, valve doesnt care", "report for what, being better?", "ok i reported u back", "report noob lol"],
        harsh: ["report deez", "cry to valve {t}", "report aja bangsat, gw ga peduli", "report mo mukha mo", "report deez nuts {t}"],
    },
    reply_bot: {
        mild: [
            "bot? im {mk} vs u",
            "if im a bot what does that make u lol",
            "bot with better kda than u",
            "no ur a bot",
            "imagine losing to a bot",
            "nah im just good",
            "beep boop sit down",
            "my reaction time is just better than urs",
        ],
        harsh: ["the bot is shitting on u {t}", "a bot with a job and a better kda", "bot ndasmu", "bot ka diyan, bobo", "this bot is fucking ur whole lane {t}"],
    },
    reply_mom: {
        mild: ["ur mom plays better", "at least my mom doesnt watch me feed", "mom joke, very original", "ur mom told me to go easy on u"],
        harsh: ["ur mom carried harder last night", "ur mom is in my party, she says ur adopted", "mamamu titip salam", "nanay mo nag-text, uwi ka na daw"],
    },
    reply_ez: {
        mild: ["ez? {tk}", "ez for who lol", "says the guy with {d} deaths", "ok mr ez", "ez until it isnt", "talk when u carry", "{tk} and typing ez lol"],
        harsh: [
            "ez my ass {tk}",
            "shut the fuck up {t}, u got carried",
            "ez? u literally died {d} times",
            "ez apanya goblok, {tk}",
            "ez daw, {tk} naman gago",
            "ez my fucking ass {tk}",
        ],
    },
    reply_insult: {
        mild: [
            "{tk} calling me noob lol",
            "ok {t}",
            "k",
            "cry more",
            "mad?",
            "u type better than u play",
            "noob? kill me then",
            "the scoreboard disagrees",
            "talk is cheap, ur gold is cheaper",
            "ok buddy",
            "{t} is mad lol",
        ],
        harsh: [
            "shut up and farm {t}",
            "fuck off {t}",
            "ur mom says hi",
            "cope harder {t}",
            "bitch im {mk}",
            "u talk a lot of shit for a {tk}",
            "lu yang noob anjing",
            "ikaw ang bobo {t}",
            "bacot, {tk}",
            "tangina mo din",
            "anjing teriak anjing",
            "ulol, check the scoreboard",
        ],
        persona: { bully: ["say that in lane", "sini lu ke lane gw"], hothead: ["SAY IT AGAIN", "COME HERE THEN", "SINI LU ANJING"], guardian: ["ok", "sure"] },
    },
    reply_challenge: {
        mild: ["1v1 mid, loser uninstalls", "come then", "im right here", "bet", "u wont", "kill me then", "ok, mid, no runes"],
        harsh: ["come here and get fucked", "i'll be waiting, bring ur team, u need them", "sini lu kalo berani", "tara 1v1 gago", "come here bitch"],
    },
    reply_excuse: {
        mild: ["sure, lag", "ya the lag killed u {d} times", "door again?", "unplug ur router, same result", "afk or just bad?"],
        harsh: ["lag my ass", "ur ping is fine, ur brain isnt", "lag ndasmu", "lag daw, bobo lang talaga"],
    },
    reply_chill: {
        mild: ["cry more", "chill its a game, also ur bad", "ok ok", "u started it", "toxic? its called honesty", "relax bro"],
        harsh: ["no u chill, {tk}", "awww is someone sad", "chill ndasmu", "iyak pa more", "nangis ya dek?"],
    },
    reply_end_ahead: {
        mild: ["ok ok, let me farm first", "no, suffer", "ending soon, relax", "patience", "after i get my rapier"],
        harsh: ["no, i want to watch u suffer {t}", "sabar anjing, gw lagi farming"],
    },
    reply_end_behind: {
        mild: ["end what lol", "u end, we wait", "not that easy", "come try"],
        harsh: ["end deez, come high ground", "end apanya, sini high ground goblok"],
    },
    reply_gg_ahead: {
        mild: ["gg? we're not done", "gg wp", "already? i wanted more", "gg, but not yet"],
        harsh: ["gg? not yet, suffer", "gg apaan, menderita dulu lu"],
    },
    reply_gg_behind: {
        mild: ["gg wp", "not yet", "its not over", "gg my team"],
        harsh: ["gg my team is shit", "gg tim gw tolol"],
    },
    reply_compliment: {
        mild: ["wp", "ty", "u too", "thx", "ya that was clean", "wp, still gonna kill u tho", "ty ty"],
        persona: { guardian: ["thanks!", "wp u too"] },
    },
    reply_laugh: { mild: ["xd", "lol", "lmao", "haha", "XD", "wkwkwk", "wkwk"] },
    reply_greet: { mild: ["gl hf", "hi", "glhf", "gl, u'll need it", "hf"] },
    reply_question: {
        mild: ["skill issue", "cuz ur bad", "ask ur team", "idk ask valve", "practice", "watch the replay", "git gud"],
        harsh: ["because ur fucking bad {t}", "kasi bobo ka", "karena lu goblok"],
    },
    reply_unknown: {
        mild: ["?", "ok", "k", "cool story", "what", "lol", "and?", "who asked", "typing wont save u"],
        harsh: ["nobody asked {t}", "bacot", "walang nagtanong", "ga ada yang nanya anjing"],
    },
    kill_again: {
        mild: [
            "{n} times now {t}",
            "u again {t}?",
            "{t} is my farm",
            "{t} my personal atm",
            "{t} stop visiting me",
            "{n} kills on u, should i pay rent {t}",
            "{t} again lol",
            "back for more {t}?",
        ],
        harsh: [
            "{n} times {t}, are u fucking lost",
            "{t} ur my fucking jungle camp",
            "lu lagi {t}? udah {n} kali anjing",
            "{t} lagi wkwk, atm gw",
            "ikaw na naman {t}? {n} times na gago",
            "{t} ang kulit mo, {n} na",
        ],
    },
    same_spot: {
        mild: ["same spot {t} lol", "u died here before {t}", "{t} likes this spot", "again here? cmon {t}", "{t} ur grave is right here", "that spot again {t}"],
        harsh: ["same fucking spot {t}", "tempat yg sama lagi {t} wkwk", "dito ka na naman namatay {t}"],
    },
    remember_fb: {
        mild: ["remember first blood {t}?", "fb was u too {t}", "{t} been feeding since fb", "{t} fb then this lol"],
        harsh: ["masih inget fb {t}?", "naalala mo fb {t}? haha"],
    },
    death_again: {
        mild: [
            "ok {t} again",
            "{t} stop following me",
            "{n} times {t}, ok i get it",
            "why always me {t}",
            "{t} what did i do to u",
            "{t} u like me huh",
        ],
        harsh: ["{t} get a life, stop camping me", "anjing {t} lagi", "{t} lu suka sama gw ya?", "tangina {t} na naman", "{t} fuck off, go farm someone else"],
    },
    death_smurf: {
        mild: ["ok {t} is smurfing", "report {t} smurf", "who is this {t} guy", "{t} ur not legit", "{t} boosted acc for sure", "{t} ok respect"],
        harsh: ["joki ya {t}?", "{t} beli akun ya", "smurf yan si {t}", "{t} wtf, smurfing in a pub, get a life"],
    },
    wrong_chat: {
        mild: [
            "smoke?|oops wrong chat",
            "rosh after this?|wrong chat lol",
            "can someone buy wards|ffs wrong chat",
            "my ult is on cd dont fight|...wrong chat",
            "pull top, {t} is alone|oops",
            "{t} has no bkb, go|wrong chat lmao",
            "rosh yuk|eh salah chat wkwk",
            "rosh tayo|ay mali chat haha",
        ],
    },
    afk_excuse: {
        mild: [
            "brb",
            "sorry mom called",
            "my cat on keyboard",
            "wait im eating",
            "phone call sorry",
            "lag spike wtf",
            "bentar makan",
            "maaf dipanggil emak",
            "wait kain lang",
            "sorry tinawag ng nanay ko",
        ],
    },
    muted: {
        mild: ["muted", "muted all, bye", "ok muted", "/mute all lol", "mute ah, bacot", "mute na kita, ingay mo"],
    },
    muted_same: { mild: ["same", "+1 muted", "muted too", "same lol"] },
    spam: {
        mild: [
            "xd|XDD|LMAO",
            "XDDDD|xd|xd",
            "LMAO|LMAOOO|xD",
            "?|??|???",
            "??|?|????",
            "LOL|LOL|LOL",
            "xd|xd|xd|XDDDDD",
            "ez|ez|ez",
            "EZ|EZZZ|EZZZZZZ",
            "HAHAHAHA|lmao|LMAO",
            "XD|XD|XD",
            "lmao|xd|?",
            "wkwkwk|WKWKWK|wkwkwkwk",
            "wkwk|xd|wkwkwk",
            "HAHAHAHA|ang bobo HAHAHA",
            "HAHAHA|amp HAHAHAHA",
        ],
        harsh: ["LMAO|LMAOOO|holy shit xd", "XDDD|fucking free|XDDDDD", "anjing xd|wkwkwk|WKWKWK", "HAHAHA|tangina HAHAHAHA"],
    },
    died_to_creeps: {
        mild: [
            "{t} died to creeps lol",
            "creeps 1 {t} 0",
            "?",
            "even the creeps farm {t}",
            "tower diff",
            "{t} fed the jungle",
            "neutrals have more kills than {t}",
            "{t} got denied by life",
            "{t} lost a 1v1 to a creep wave",
        ],
        harsh: ["{t} died to fucking creeps lmao", "{t} mati sama creep wkwk", "{t} namatay sa creeps, bobo"],
    },
    feeder: {
        mild: [
            "{t} {tk}, is this ur first game?",
            "{t} speedrunning deaths",
            "{t} ur respawn timer is ur best stat",
            "{d} deaths, {t} going for the record",
            "someone check on {t}",
            "{t} ur gray screen time is higher than ur apm",
            "{t} should we wait for u?",
            "{t} donating gold like a charity",
            "{t} ur basically our 6th hero",
            "{t} is the real mvp, for us",
        ],
        harsh: [
            "{t} {tk}, uninstall and go outside",
            "{t} {d} deaths holy shit",
            "{t} ur a fucking ATM with legs",
            "{t} pasti joki ini, {d} kali mati",
            "{t} {d} deaths, tangina mo",
        ],
    },
    banter_back: {
        mild: [
            "relax {t}",
            "says {t} with {tk}",
            "{t} ur {tk} btw",
            "i was farming, chill",
            "maybe buy wards {t}",
            "ok mr {tk}",
            "cry more {t}",
            "{t} focus on ur own game",
            "{t} u were dead too lol",
            "ok coach {t}",
            "{t} talk when u carry",
        ],
        harsh: ["shut the fuck up {t}, ur {tk}", "{t} bacot, {tk} doang", "{t} ikaw nga {tk}, gago", "{t} who asked lmao"],
    },
    banter_pile: {
        mild: ["lol", "both of u are trash", "fight harder pls", "my team is a reality show", "can u two flame later", "lmao this team", "mute both", "focus pls"],
        harsh: ["holy shit shut up both", "wkwk ribut terus", "away kayo dalawa haha"],
    },
    hero_taunt: {
        mild: ["{t} players are all the same lol", "{t} pick, enough said", "who let {t} pick this hero"],
    },
    hero_self: {
        mild: ["hero diff", "my hero > ur hero", "skill diff"],
    },

    // --- Game sense. {n}: kills in the multi-kill, the streak shut down, or the tower tier.
    multi_kill: {
        mild: [
            "{n} in a row, who's next",
            "{n} kills in one go lol",
            "line up, one at a time pls",
            "thats {n}. anyone else?",
            "rampage soon?",
            "{n} down, where's the rest of ur team",
            "{n}, {ally} u can have the next one",
        ],
        harsh: ["{n} free kills, ur team is a buffet", "{n} sekaligus, ada lagi?", "{n} na, sino pa?"],
        persona: { hothead: ["{n}!!! WHO ELSE"], bully: ["{n} for me, keep queuing up"] },
    },
    shutdown: {
        mild: [
            "streak over {t}",
            "{n} kill streak ended lol",
            "thanks for the shutdown gold {t}",
            "{t} the {n} streak was fun while it lasted",
            "and that's the end of ur streak {t}",
            "shutdown. who carries u now {t}",
            "streak lu udah habis {t}",
            "tapos na streak mo {t}",
        ],
        harsh: ["{t} {n} kills and still died to me, sad", "bye bye streak {t}, back to feeding"],
    },
    kill_underdog: {
        mild: [
            "lvl {lvl} vs lvl {tlvl}, still won",
            "{t} ur {tlvl} and lost to a {lvl}, explain",
            "level diff? skill diff",
            "underleveled and still killed u {t}",
            "{t} all those levels for nothing",
            "level lu {tlvl} masih kalah {t}",
        ],
    },
    kill_behind: {
        mild: [
            "not over yet",
            "still in this",
            "{score}, but we're coming",
            "one at a time",
            "comeback starts now",
            "ur team is ahead and u still die {t}",
            "down {down} kills and still killing u",
            "{down} kills behind, still got u {t}",
            "masih bisa, ga ada yang aman",
            "hindi pa tapos",
        ],
        persona: { hothead: ["WE'RE NOT DONE"], guardian: ["one fight at a time, we're fine"], playmaker: ["thats the one we needed, group up"] },
    },
    fight_won_behind: {
        mild: [
            "thats how we come back",
            "they're not that good, keep going",
            "see? we can win fights",
            "the comeback is ON",
            "group up, we got this",
            "{score} and closing",
            "masih bisa kok, gas",
            "kaya pa natin to",
        ],
    },
    comeback: {
        mild: [
            "remember when u were winning?",
            "where did ur lead go",
            "comeback complete",
            "u had it and threw it lol",
            "{score} now, how does it feel",
            "and just like that, we're ahead",
            "who's winning now?",
            "tadi menang ya? sekarang? wkwk",
            "sino panalo ngayon?",
        ],
        harsh: ["u threw so hard ur team should report u"],
    },
    throw: {
        mild: [
            "how did we throw this",
            "we were winning wtf",
            "this is why we cant have nice things",
            "stop fighting without the team",
            "we had it. we HAD it",
            "who keeps diving alone",
            "ok we group now, no more solo",
            "kok bisa kalah gini, kalian ngapain",
            "ano ba naman yan team",
        ],
        harsh: ["we threw a won game, unbelievable", "{ally} u threw this"],
        persona: { hothead: ["WHO THREW THIS", "UNREAL THROW"], guardian: ["its fine, we just need one good fight"] },
    },
    tower_taken: {
        mild: [
            "{lane} tower down",
            "thanks for the {lane} tower",
            "{lane} t{n} is ours",
            "free tower lol",
            "another tower, keep crying",
            "{lane} gone, next",
            "u guys defending or not?",
            "tower {lane} makasih ya",
            "salamat sa tower",
        ],
        persona: { bully: ["defend ur base maybe?"], playmaker: ["push next lane, they cant defend"] },
    },
    tower_lost: {
        mild: [
            "{lane} tower gone, who was there",
            "we lost {lane} t{n}",
            "can someone defend {lane} pls",
            "enjoy the tower, we'll take ur base",
            "rip {lane} tower",
            "u can have that one",
            "tower {lane} jatuh, ga ada yang defend?",
            "walang nag defend sa {lane}",
        ],
        harsh: ["{lane} t{n} lost cause nobody tps, gj team"],
        persona: { hothead: ["why is nobody defending {lane}!!"] },
    },
    aegis: {
        mild: [
            "aegis on me, come try",
            "2 lives, who wants first",
            "rosh down, aegis mine",
            "aegis secured, push?",
            "cheese next time",
            "aegis di gw, sini maju",
            "nasa akin aegis, tara",
        ],
        persona: { bully: ["aegis + me = u dead"], greedy: ["aegis on me, now let me farm"] },
    },
    // {lh} / {dn} are set only when the speaker's last hits are good (talk.ts BRAG_PER_MIN).
    laning_brag: {
        mild: [
            "{lh} cs at {min}, how's ur farm",
            "{lh}/{dn} at 10, not bad",
            "{lh} last hits, laning done",
            "{dn} denies, ur lane was a donation",
            "{lh} cs, u guys even lasthit?",
            "{lh} cs at 10 min, bots cant farm huh",
            "{lh} cs di menit {min}, lu berapa?",
            "{lh} cs na ako, ikaw?",
        ],
    },
};

/**
 * Lines that are only true in some games, added to existing kinds: {up} / {down} are set only while our
 * team is that many kills ahead / behind, {lh} only with good last hits, so Choose skips them otherwise.
 */
const TRUE_ONLY: Partial<Record<Kind, { mild?: string[]; harsh?: string[] }>> = {
    kill: { mild: ["{up} kills up btw", "{up} kills ahead, still fighting us?"] },
    reply_ez: { mild: ["ok ur {down} up, chill", "{up} kills down and typing ez lol"] },
    reply_bot: { mild: ["a bot with {lh} cs, and u?", "{up} kills down to bots, think about it"] },
    reply_insult: { mild: ["{up} kills down and still talking"] },
    reply_report: { mild: ["report us for being {up} kills up? ok"] },
    death_calm: { mild: ["np, still {up} up", "fine, we're {up} kills up anyway"] },
    reply_end_ahead: { mild: ["{up} kills up, ending soon dont worry"] },
    reply_gg_behind: { mild: ["{down} down, its not over"] },
    feeder: { mild: ["{min} min and {d} deaths {t}, nice pace"] },
};

/** More lines per kind, merged into LINES below (kept apart so the additions are easy to find). */
const MORE: Partial<Record<Kind, { mild?: string[]; harsh?: string[] }>> = {
    kill: {
        mild: [
            "imagine dying to a pub player",
            "{t} buy wards next time",
            "{t} where was ur bkb",
            "tp scroll? never heard of it",
            "{t} no tp lol",
            "{t} herald gameplay",
            "{t} check ur mmr",
            "{t} 322?",
            "{t} unranked energy",
            "{t} ur lane partner left u lol",
            "{t} that was a free kill for my grandma",
            "{t} u ok? blink twice",
            "commend me",
            "{t} uninstall dota, install common sense",
            "ggwp {t}, see u in 60s",
            "{t} that was cinema",
            "{t} next time bring friends",
            "{t} the fog was not ur friend",
            "{t} u walked like it was ur fountain",
            "{t} nice positioning, crusader?",
        ],
        harsh: [
            "{t} herald 1 in disguise",
            "{t} low prio is calling u",
            "{t} account buyer for sure",
            "{t} sold ur mmr for skins?",
            "{t} ur ancient is crying",
            "{t} that was fucking cinema",
            "{t} ur mouse is a potato",
            "{t} goblok, beli ward makanya",
            "{t} bobo, wala kang ward",
        ],
    },
    throwback: {
        mild: ['"{q}"|then died lol', "{t} typed {q}, then got deleted", "{q}? say it again louder", "{t} {q} energy, {tk} results"],
    },
    first_blood: { mild: ["fb, gg go next", "{t} donated first blood, thx", "first blood, first L {t}"] },
    death_tilt: {
        mild: ["lag spike", "my mouse died", "{t} enjoy ur 1 kill", "ok that one was free", "ur team carried that {t}", "{t} cant 1v1, needs friends", "report {t} wall hack", "pure luck"],
        harsh: ["{t} luck diff, nothing else", "anjir hoki banget", "swerte lang yan"],
    },
    death_calm: { mild: ["nice one {t}", "ok u got me", "wp, next one is mine"] },
    flame_team: {
        mild: [
            "{ally} buy a tp",
            "{ally} ur farming the wrong lane",
            "{ally} pls stop feeding",
            "{ally} are u playing with ur feet",
            "{ally} where's ur bkb",
            "{ally} ward pls, its cheap",
            "{ally} u had 1 job",
        ],
        harsh: ["{ally} herald behaviour", "{ally} pake otak dong", "{ally} gamitin mo utak mo"],
    },
    fight_won: {
        mild: ["teamwork makes the dream work", "they're all dead lol", "ez clap", "too easy, next", "ggwp go next", "that fight was free", "wipe lol", "ur team is grey screen gang"],
        harsh: ["wkwk mampus semua", "patay lahat haha"],
    },
    fight_lost: { mild: ["nice teamfight team", "who fights 4v5", "ok who's buying smoke", "{ally} where were u", "this is fine"], harsh: ["unbelievable, what the fuck team"] },
    cocky: {
        mild: ["{score}, should we go easy?", "{score} lol, do u want a handicap?", "is this unranked?", "{score} and they still typing", "end or we farm u more?", "gg ff?"],
    },
    desperate: { mild: ["its not over", "we just need one good fight", "farm farm farm", "late game team", "ok we comeback now"] },
    reply_ez: {
        mild: ["ez? ur {tk}", "ez for ur team maybe", "type less, farm more", "ez is a strong word for {tk}", "ez said the herald", "{t} the only ez thing is ur kda"],
    },
    reply_insult: {
        mild: [
            "ok herald",
            "i'll remember that next kill {t}",
            "noted, {t}. ur next",
            "that hurt my feelings, jk",
            "{t} type faster, die slower",
            "{t} ur keyboard works better than ur hands",
            "imagine typing this with {tk}",
        ],
    },
    reply_bot: { mild: ["bot or not, ur still {tk}", "bot? ok, then lose to a bot", "beep boop ur {tk}", "turing test failed for u"] },
    reply_report: { mild: ["report? sure, include ur kda", "reported for what, winning?", "valve will laugh at that report"] },
    reply_question: { mild: ["ask ur support", "because dota", "cuz ur positioning is herald", "good question, ask ur team"] },
    reply_unknown: { mild: ["sure buddy", "typing is not farming", "didnt read lol", "cool, anyway"] },
    reply_challenge: { mild: ["1v1? u cant even 1v1 a creep", "sure, after i finish farming u"] },
    reply_excuse: { mild: ["lag? ur ping is fine, ur hands arent", "sure, blame the wifi", "always lag when u die huh"] },
    reply_chill: { mild: ["im chill, ur the one dying", "relax, its just ur mmr"] },
    reply_greet: { mild: ["yo", "gl", "sup"] },
    reply_compliment: { mild: ["thx, u too... kinda", "ty, still gonna win tho"] },
    pile_on: { mild: ["{t} still typing lol", "someone give {t} a hug", "{t} put the keyboard down"] },
    their_ancient_low: { mild: ["gg, nice try", "gg wp, go next", "gg, add me for coaching"] },
    our_ancient_low: { mild: ["gg, my team", "gg, rematch?", "unlucky team"] },
    game_start: { mild: ["glhf noobs", "lets have fun", "gl, dont feed", "gogo"] },
    kill_again: { mild: ["{t} again? u like me", "{t} ur basically my creep wave", "{n} times, should i stop {t}?"] },
    same_spot: { mild: ["{t} this spot is cursed for u"] },
};

for (const extra of [MORE, TRUE_ONLY]) for (const k in extra) {
    const kind = k as Kind;
    const more = extra[kind];
    if (more === undefined) continue;
    const set = LINES[kind];
    if (more.mild !== undefined) for (const l of more.mild) set.mild.push(l);
    if (more.harsh !== undefined) {
        if (set.harsh === undefined) set.harsh = [];
        for (const l of more.harsh) set.harsh.push(l);
    }
}

/** Roasts of the target's hero (keys: hero names without npc_dota_hero_). */
export const HERO_TARGET: Record<string, string[]> = {
    pudge: ["{t} hook accuracy: creep", "0 hooks landed, classic {t}", "{t} the creeps fear ur hooks, not us", "fresh meat? more like free meat", "{t} hooks with his eyes closed"],
    techies: ["techies player, that explains everything", "{t} ur mines did more for us than u", "{t} go plant mines in ur garden"],
    invoker: ["{t} 10 spells and still 0 impact", "invoker with 2 buttons lol", "{t} ur sunstrike misses more than ur tornado", "invoker player, alt tab gaming"],
    riki: ["riki player, no wonder", "{t} invisible and still found", "{t} ur invis but ur gold isnt"],
    phantom_assassin: ["{t} no crit diff", "pa with 0 crits, tragic", "{t} ur blur cant hide that kda"],
    sniper: ["{t} ur range is long, ur brain isnt", "sniper player, standing still since 2013", "{t} assassinated urself"],
    axe: ["{t} called and nobody answered", "axe with no blink lol", "{t} culled by reality"],
    crystal_maiden: ["{t} walking ward", "{t} the slowest snack in dota", "{t} frostbite ur own feet"],
    lion: ["{t} finger diff", "lion with no blink, free", "{t} ur hex couldnt save u"],
    antimage: ["{t} 0 impact, 100% farm", "am farming simulator lol", "{t} blinked into us, nice"],
    juggernaut: ["{t} spin to win? spin to lose", "{t} ur omni had no answer", "{t} spinning in circles like his mmr"],
    earthshaker: ["{t} echo slam on 1 creep, legend", "{t} the fissure blocked ur escape lol"],
    zuus: ["{t} ult for 200 dmg, worth", "zeus player, press R and pray"],
    drow_ranger: ["{t} frost arrows cant slow ur feeding", "{t} drow with no aghs, sad"],
    legion_commander: ["{t} 0 duel damage lol", "{t} duel lost, dignity lost"],
    spectre: ["{t} haunt failed", "{t} late game? the game is late for u"],
    faceless_void: ["{t} chrono on ur own team again?", "{t} chrono'd nothing"],
    slark: ["{t} no stacks, no hope", "{t} pounced into 3 of us lol"],
    storm_spirit: ["{t} out of mana again?", "{t} zipped into death"],
    templar_assassin: ["{t} the refraction didnt refract", "{t} trap urself next time"],
    nevermore: ["{t} 3 razes, 0 hits", "{t} the souls left u too"],
    meepo: ["{t} 4 meepos, 0 brains", "{t} died 4 times at once"],
    broodmother: ["{t} spiders feeding too", "{t} brood player, enough said"],
    ogre_magi: ["{t} multicast on ur deaths", "{t} 2 heads, 0 brains"],
    bristleback: ["{t} turned ur back and still died", "{t} quills cant save u"],
    tinker: ["{t} rearm ur dignity", "{t} fountain hooking again?"],
    windrunner: ["{t} shackled urself", "{t} windrun into death lol"],
    mirana: ["{t} that arrow went to the next game", "{t} arrows 0, deaths many"],
    morphling: ["{t} morph into a better player", "{t} waved into us lol"],
    furion: ["{t} tp'd in just to die", "{t} sprouted ur own coffin"],
    sven: ["{t} god strength, mortal brain", "{t} storm hammer missed the game"],
    skeleton_king: ["{t} reincarnation wont save ur kda", "{t} died twice, nice value"],
    viper: ["{t} the poison is ur gameplay", "{t} viper player, ofc"],
    bloodseeker: ["{t} rupture ur ego", "{t} thirsty for feeding"],
    life_stealer: ["{t} infest a better player", "{t} rage and still lost"],
    huskar: ["{t} low hp on purpose? bold", "{t} burning spears, burning mmr"],
    earth_spirit: ["{t} rolled into 5 of us", "{t} too many buttons huh"],
    monkey_king: ["{t} tree dance into the grave", "{t} hiding in a tree wont fix that"],
    arc_warden: ["{t} 2 heroes, 0 kills", "{t} ur clone plays better"],
    witch_doctor: ["{t} maledict ur own team", "{t} death ward on creeps again"],
    kez: ["{t} 4 skills, 0 brain cells", "kez player detected"],
    hoodwink: ["{t} the squirrel cant hide from us", "{t} acorn shot ur own foot"],
    muerta: ["{t} dead gunslinger lol", "{t} ur pierce missed the game"],
    ringmaster: ["{t} the circus is in ur team", "{t} clown hero for a clown player"],
    dawnbreaker: ["{t} landed in the wrong fight", "{t} solar guardian, solar feeder"],
};

/** The speaking bot's own hero catchphrases after a kill. */
export const HERO_SELF: Record<string, string[]> = {
    pudge: ["fresh meat", "get over here lol", "hook hook hook"],
    axe: ["culled", "axe is axe", "CULLED lol"],
    lion: ["finger of DEATH", "finger diff"],
    zuus: ["thunder diff", "zeus says hi"],
    earthshaker: ["echo slama jama", "fissure diff"],
    legion_commander: ["duel won, +1 dmg", "moment of courage lol"],
    juggernaut: ["spin to win", "omni diff"],
    phantom_assassin: ["crit happens", "big crit lol"],
    sniper: ["headshot", "pew pew"],
    invoker: ["sunstrike diff", "quas wex exort ez"],
    techies: ["boom", "mines everywhere lol"],
    riki: ["didnt see me huh", "smoke diff"],
    mirana: ["arrow from the moon", "6 second arrow lol"],
    crystal_maiden: ["frozen lol", "chill out"],
    sven: ["god strength", "hammer time"],
    skeleton_king: ["the king never dies", "bow to the king"],
    slark: ["stack stealer", "shadow dance diff"],
    storm_spirit: ["ball lightning lol", "zip zap"],
    faceless_void: ["chrono diff", "time stopped, u stopped"],
    bristleback: ["quills go brr", "nice try"],
    templar_assassin: ["meld diff"],
    antimage: ["blink diff", "mana break lol"],
    drow_ranger: ["arrow diff"],
    windrunner: ["focus fire lol"],
    tinker: ["rearm rearm rearm"],
    ogre_magi: ["multicast x4 lol"],
    kez: ["switch discipline diff"],
    muerta: ["pierce the veil lol"],
};
