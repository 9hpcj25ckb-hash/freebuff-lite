# Orbis Grove v1.1 "Camp Life" — Emerald Grove (Minecraft Bedrock 1.18.12)

An original, Hytale-inspired addon for **Minecraft Bedrock / MCPE 1.18.12**, built for Nirab's iPad (6th generation, 2 GB RAM). Pure-JSON behavior pack + resource pack: no JavaScript, no `@minecraft/server`, no experimental toggles, no custom blocks or items. Whole pack is about 65 KB.

- **Download (v1.1):** https://github.com/9hpcj25ckb-hash/freebuff-lite/releases/download/orbis-v1.1/OrbisGrove.mcaddon
- **Release page:** https://github.com/9hpcj25ckb-hash/freebuff-lite/releases/tag/orbis-v1.1
- **File:** `OrbisGrove.mcaddon` — **66,186 bytes**, 106 files (`OrbisGrove_BP/` + `OrbisGrove_RP/`), pack version **1.1.0**, `min_engine_version [1,18,0]`, manifests `format_version 2`
- **SHA-256:** `1ee3af951887218ea35819b0eb495f4d0192488633cc002c8949804475986323`
- **Previous release:** v1.0.0 at `orbis-v1` — https://github.com/9hpcj25ckb-hash/freebuff-lite/releases/tag/orbis-v1

The Freebuff Lite Swift wrapper, its workflow (`ios.yml`), and the `native-v3`, `native-v2`, `native-v1` and `latest` releases are not touched by this addon.

## Changelog

### v1.1 "Camp Life" (release `orbis-v1.1`)
- **Performance audit + caps.** Tick stays at **124 command lines** (70 every-tick vs 81; 54 slow-gated vs 43). Caps: 6 scouts, 3 brutes, 6 wild beasts, 4 boss adds. Core self-work uses `@s`; boss banner refreshes with the HUD. Details: section 11.
- **Living world.** 3 passive critters (**Grove Rabbit, Meadow Fowl, Sunscale Skink**), 7 placed by `/function grove/start`. Each kill pays **+1 coin** to started players and drops Emerald Coins + **Cottontail Pelt / Grove Plume / Speckled Egg**.
- **Scout hunt (repeatable).** 3 Wild Beasts → **25 coins + 3 Combat XP**; actionbar progress; turn-in at the Scout; accept sends 3 fresh beasts when ≤3 live.
- **Shop +5 goods.** Groveborn Blade (120), Grove Stew (20, heals), Swiftroot Bite (15, Speed II 30 s), Campfire Kit (25), Grove Guide (free).
- **Grove Guide item** (named `book`, starter kit) and a shorter 3-line first-join welcome with **[Begin Adventure]** + **[Field Guide]**.
- Totals: 30 functions, 48 JSON, 12 entities, 7 loot tables, 13 item textures.

### v1.0.0 (release `orbis-v1`)
- Camp hub, Elder's 5-step quest, shop, Scout, Varthen boss, Trork Scout/Brute, Kweebec Guard, Wild Beast, 3 cooldown skills, Combat/Mining levels, Ember Vein, 4 named weapons + food + token forge, first-join guide.

## 1. What is in v1.1 (Zone 1: Emerald Grove)

| Part | What you get |
| --- | --- |
| Hub + NPCs | Camp hub with campfire, Elder canopy, shop, Scout watch post, Ember Vein boulder. **Elder Kweebec** (main quest), **Trork Deserter** (shop + token forge), **Kweebec Scout** (hunt + tips); invulnerable, immovable |
| Main quest | 5 scoreboard/actionbar steps: talk to Elder → slay 5 Trork Scouts → collect 8 Ember Shards → enter Sunken Hall → defeat **Varthen, Grove Warden** (180 HP, slam AoE, Scout adds, actionbar banner) |
| Side hunt + wildlife | Repeatable Scout hunt (3 Wild Beasts → 25 coins + 3 Combat XP, turn-in). 7 passive critters (Grove Rabbit ×3, Meadow Fowl ×2, Sunscale Skink ×2) with coin + forage drops |
| Mobs + caps | Trork Scout, Trork Brute, Kweebec Guard (neutral), Wild Beast, Varthen; summoned mobs capped at 6 scouts, 3 brutes, 6 wild beasts, 4 boss adds |
| Economy + gear | Scoreboard coins/tokens; 12 shop goods (weapons, food, stew, speed bites, campfire kit, free guide); Orbis Slash, Trork Slam, Nature's Boon; Combat + Mining levels; Ember Vein; token forge |
| Guide | **Grove Guide** book + `/function grove/guide` (controls, zones, where to go, shop, commands) + `/function grove/menu` |

## 2. Import on the iPad (Nirab)

1. **Download** `OrbisGrove.mcaddon` (link above) in Safari; it lands in **Files → Downloads**. Updating from v1? Import v1.1.0 the same way — it replaces the pack (same UUIDs). In world settings make sure **1.1.0** is active for both packs.
2. In **Files**, tap `OrbisGrove.mcaddon` → **Share → Copy to Minecraft** (or tap it → Minecraft). Wait for *Successfully imported*.
3. **New world (recommended):** Game → **Activate Cheats: ON**; all **Experiments OFF**; activate **Orbis Grove - Resource Pack** and **Orbis Grove - Behavior Pack**; create.
4. In chat: `/function grove/start` or tap **[Begin Adventure]**. In an existing v1 world run `/function grove/start` once after updating: the camp is rebuilt, wildlife and new objectives are added, and your quest, coins, gear and levels are kept.

> `/function grove/start` clears `x -48..49, z -16..16, y 100..114` and builds there. It also sets `doMobSpawning false`, `keepInventory true`, `sendCommandFeedback false`, `doWeatherCycle false`, difficulty `normal`, time `day`, weather `clear`, spawn `0 101 7`. With cheats off, commands and chat buttons do nothing.

## 3. Start the quest and the first things to test

1. Run `/function grove/start` (or **[Begin Adventure]**): you stand on the plaza facing the campfire; the actionbar shows coins / Combat / Mining and your task.
   - **Starter kit (new players):** Orbis Blade (diamond sword, Unbreaking III) in main hand, stone pickaxe, 4 bread, **Grove Guide** book, 20 coins, Combat Lv 1, Mining Lv 1, **Orbis Slash** unlocked, hunt 0/0.
2. **Elder Kweebec** (green canopy, left of the fire, `-5,-5`): prompt within a few seconds → **[Talk to Elder]** → **[Accept: Slay the Trork Scouts]**.
3. **Wildlife:** kill a **Grove Rabbit** near camp (`7,7`, `-7,7`, `-12,5`) → +1 coin and drops (Emerald Coin + Cottontail Pelt). Meadow Fowl at `4,6`, `-5,4`; Sunscale Skinks at `-18,4`, `-19,-5`.
4. **Scout hunt:** white watch post (`0,101,-9`) → **[Talk to Scout]** → **[Accept: Hunt 3 Wild Beasts]**. Kill 3 Wild Beasts; the actionbar shows `Wild Beast hunt: n/3`. Return → **[Talk to Scout]** → **[Turn in hunt: 25 coins + 3 Combat XP]**. Repeat.
5. **Shop:** Trork Deserter (`5,101,-4`) → **[Shop]**: new buttons Groveborn Blade, Grove Stew, Swiftroot Bite, Campfire Kit, Grove Guide (free). `/function grove/guide` reads the guide.
6. Check on device: buttons respond; new names appear (Groveborn Blade, Grove Stew, Swiftroot Bite, Grove Guide, Grove Plume, Speckled Egg, Cottontail Pelt); critters render and wander; hunt actionbar text works; `/function grove/skills/slash` hurts a Trork Scout.

## 4. How to play

- **Prompts:** stand near an NPC (radius 3, repeats every 8 s) or enter the grove / Sunken Hall for tappable buttons plus the typed command. Everything also works by typed `/function` (section 9).
- **HUD:** actionbar every 0.5 s with coins, Combat, Mining and your task. An active hunt replaces the quest step; Varthen's banner replaces it near the boss.
- **Grove Guide:** named `book` from the starter kit (free spare at the shop); read the text with `/function grove/guide` (1.18.12 cannot write book pages from commands).
- **Survival:** `keepInventory` on; `/function grove/start` rebuilds without losing progress; `barrier` blocks above fences/bridge rails; players over 72 blocks from camp are teleported back.
- **First-join:** one short welcome with **[Begin Adventure]** + **[Field Guide]** per player (`o_seen`).

### Main quest (scoreboard `o_quest`)

| Step | HUD task | How it advances | Reward |
| --- | --- | --- | --- |
| 1 | Speak with Elder Kweebec | Talk to Elder → **[Accept: Slay the Trork Scouts]** | Quest → 2 |
| 2 | Slay all 5 Trork Scouts | All 5 grove Trork Scouts are dead | +30 coins, quest → 3 |
| 3 | Collect 8 Ember Shards | Each Trork death counts at once: Scout +1, Brute +2 | At 8+: +30 coins, +2 tokens, quest → 4 |
| 4 | Enter the Sunken Hall | Walk into hall trigger (x 21–29, z −4..4) | Seal opens, Varthen summoned, quest → 5 |
| 5 | Defeat Varthen, Grove Warden | Varthen dies | +120 coins, +3 tokens, **Warden's Edge** (netherite sword, Unbreaking III + Sharpness II), +3 Combat XP, quest → 6 |
| 6 | Grove saved | Free play | `/function grove/restock`; `/function grove/reset` + `/function grove/start` replays |

Combat XP: Scout +1, Brute +2, Boss +3, hunt +3; 5 XP = +1 level. Kills before accepting still count (tally kept; 9 shards available). `/function grove/start` on step 5 reseals the gate and removes the boss; re-enter the trigger and he returns.

### Scout hunt (repeatable; `o_hunt` active, `o_hk` kills)

1. `/function grove/npc/scout` → **[Accept: Hunt 3 Wild Beasts]** (`/function grove/npc/scout_accept`): `o_hk` = 0, `o_hunt` = 1; if `o_wb` ≤ 3, 3 fresh Wild Beasts appear at `(-36,-1) (-41,-6) (-33,5)` (cap 6).
2. Each Wild Beast death while hunting adds +1 to `o_hk` (up to 3); the actionbar shows `Wild Beast hunt: n/3`.
3. At 3/3: `/function grove/npc/scout_turnin` (button **[Turn in hunt]**) pays **+25 coins, +3 Combat XP**, clears `o_hunt`/`o_hk`; take another hunt any time.

### Wildlife

| Critter | Where (`grove/start`) | HP | Drops | Economy |
| --- | --- | --- | --- | --- |
| `orbis:grove_rabbit` Grove Rabbit | camp `(-7,7) (7,7) (-12,5)` | 4 | Cottontail Pelt ×1 (`leather`), Emerald Coin ×1–2 (`gold_nugget`) | +1 coin per kill |
| `orbis:meadow_fowl` Meadow Fowl | camp `(4,6) (-5,4)` | 4 | Grove Plume ×1–2 (`feather`), Speckled Egg ×1 (`egg`), Emerald Coin ×1 | +1 coin per kill |
| `orbis:sunscale_skink` Sunscale Skink | grove `(-18,4) (-19,-5)` | 5 | Emerald Coin ×2–3, Cottontail Pelt ×1 | +1 coin per kill |

All three are passive (`family=critter`, `animal`, `mob`): wander + look at players, no attack/target behaviour, never hit by `family=monster` skills. **Coin link:** the Grove Core counts critters each slow tick; each critter death adds +1 coin (`o_coins`) to every started player (same shared-camp rule as Trork credit) and drops physical Emerald Coins + forage. Only `grove/start` places them and it kills `family=orbis` first, so they cannot multiply; restarting resets the counter without paying coins.

## 5. Zone 1 map (floor y=100, players walk y=101)

| Area | Coordinates | Details |
| --- | --- | --- |
| Camp (hub) | x −14..14, z −14..14 | Grass floor, cobble path, stonebrick plaza, spawn `0 101 7` facing north, campfire `0 100 2`. Elder `(-5,-5)`, Trork Deserter `(5,-4)`, Scout `(0,-9)`, Ember Vein `(-10,9)`. Rabbits `(-7,7) (7,7) (-12,5)`, fowl `(4,6) (-5,4)` |
| Emerald Grove | x −46..−14, z −14..14 | Spruce trees, lights. 5 Trork Scouts `(-21,-6) (-22,5) (-29,-8) (-30,7) (-39,0)`; 2 Brutes `(-43,-3) (-35,3)`; 2 Wild Beasts `(-38,-8) (-37,8)`; 2 Kweebec Guards `(-27,-3) (-27,3)`; 2 Skinks `(-18,4) (-19,-5)` |
| Bridge | x 15..19, z −2..2 | Stonebrick walkway, fence rails + barriers at z = ±2 |
| Sunken Hall | x 20..48, z −14..14, roof y=107 | Entrance x=20, z −1..1; trigger `(25,101,0)` radius 4; sealed gate x=30, z −1..1; arena x 31..47, pillars `(34,±9) (46,±9)`; Varthen spawns `(40,101,0)` |

Prompts: NPC radius 3, grove enter radius 16 from `(-30,101,0)` / leave 18, Hall enter 19 from `(34,101,0)` / leave 21. The Ember Vein has no tick prompt any more: use `/function grove/mine` near `(-10,101,9)` (hint message if far).

## 6. Mobs, NPCs and loot

| Entity | HP | Atk | Speed | Notes | Loot |
| --- | --- | --- | --- | --- | --- |
| `orbis:elder` / `orbis:trork_deserter` / `orbis:kweebec_scout` | 100 | — | — | NPCs: quest, shop+forge, repeatable hunt+tips; invulnerable | — |
| `orbis:trork_scout` Trork Scout | 20 | 2 | 0.33 | Hostile, targets players within 14; 5 in grove + boss adds | Emerald Coin ×1–2, Ember Shard ×1 |
| `orbis:trork_brute` Trork Brute | 40 | 4 | 0.20 | Hostile, knockback resistance 0.6 | Emerald Coin ×2–4, Ember Shard ×2 |
| `orbis:wild_beast` Wild Beast | 14 | 2 | 0.35 | Hostile quadruped; 2 in grove + hunt summons | Emerald Coin ×1 |
| `orbis:kweebec_guard` Kweebec Guard | 30 | 4 | 0.28 | Neutral: never attacks first; fights back when hurt | — |
| `orbis:varthen` Varthen, Grove Warden | 180 | 4 | 0.25 | Boss: knockback immune; **Grove Quake** every 7 s (Instant Damage I in 5 blocks, warning, roar, explosion + 2 flame bursts); 2 Scout adds at `(33,101,±9)` every 14 s (max 4) | Warden's Heart ×1, Emerald Coin ×8–12, Ember Shard ×3, Golden Apple ×1 |
| `orbis:grove_rabbit` / `orbis:meadow_fowl` / `orbis:sunscale_skink` | 4 / 4 / 5 | — | 0.28 / 0.22 / 0.30 | Passive critters (see section 4) | see section 4 |
| `orbis:core` Grove Core | 100 | — | — | Invisible marker at `(0,101,5)` holding counts and boss state | — |

**Caps (v1.1, slow block, `kill @e[...,c=1]` = nearest to core):** Scouts max **6** (`o_cs=7..`), Brutes max **3** (`o_cb=4..`), Wild Beasts max **6** (`o_wb=7..`), boss adds max **4** (`o_adds`), one boss (`o_bact`). Hunt accept summons only when `o_wb` ≤ 3; `grove/restock` adds scouts only when `o_cs` ≤ 4 and a brute only when `o_cb` ≤ 2. Normal play never reaches a cap; these are the safety net. Wildlife is only placed by `grove/start` (clears `family=orbis` first), never by tick/NPCs.

Loot names: Emerald Coin = `gold_nugget`, Ember Shard = `blaze_powder`, Warden's Heart = `nether_star`, Cottontail Pelt = `leather`, Grove Plume = `feather`, Speckled Egg = `egg` (renamed in the RP). Quest/coin/XP credit is by scoreboard on death (any cause); physical drops are extras.

Boss health display: 1.18.12 has no boss bar command. While Varthen lives the actionbar shows `[BOSS] Varthen, Grove Warden - Slay the Warden to save the grove!` (refreshed with the HUD every 10 ticks); spawning shows the title `Varthen, Grove Warden - the Grove Warden awakens`.

## 7. Economy, shop and items

### Trork Deserter shop (`/function grove/npc/shop`)

| Item | Price | What you get |
| --- | --- | --- |
| Orbis Blade | 80 coins | `diamond_sword` (Unbreaking III) in main hand; Orbis Slash stays unlocked |
| **Groveborn Blade** (new, tier 2) | 120 coins | `iron_sword` (Unbreaking III + Sharpness I) in main hand |
| Trork Club | 60 coins | `iron_axe` (Unbreaking III) in main hand, unlocks **Trork Slam** |
| Kweebec Charm | 80 coins | `golden_sword` (Unbreaking III) in main hand, unlocks **Nature's Boon** |
| Golden Apple | 15 coins | 1× golden apple |
| Cooked Beef ×4 | 8 coins | 4× cooked beef |
| **Grove Stew** (new) | 20 coins | `mushroom_stew` ×1 + **Instant Health II + Regeneration 4 s** at purchase |
| **Swiftroot Bite** (new) | 15 coins | `cookie` ×2 + **Speed II 30 s** at purchase |
| **Campfire Kit** (new) | 25 coins | `campfire` ×1 + `cooked_beef` ×2 |
| **Grove Guide** (new) | free | spare `book` ×1 |
| Temper Orbis Blade | 2 tokens | `diamond_sword` + Unbreaking III + Sharpness II in main hand |
| Forge Warden's Edge | 4 tokens | `netherite_sword` + Unbreaking III + Sharpness II in main hand |

Weapons replace the main-hand item. No inventory detection on 1.18.12 (section 10): weapons go straight to the main hand, consumables give the item plus the effect at once. Prices vs earnings: a hunt pays 25 coins; one playthrough pays 20 + 30 + 30 + 120 = 200 coins, +7 wildlife coins, +2 per Ember Vein strike, 5 tokens (one temper or one forge).

### Where coins and tokens come from

- Start **20**; quest 2→3 **+30**; 3→4 **+30 coins, +2 tokens**; boss **+120 coins, +3 tokens**.
- Ember Vein (`/function grove/mine` at `-10,101,9`): **+2 coins, +1 Mining XP**, 1.5 s cooldown.
- **Wildlife:** +1 coin per critter killed (up to +7 per `grove/start`). **Scout hunt:** +25 coins per turn-in (repeatable).
- 5 tokens per playthrough → one temper or one forge, not both. Coins/tokens/levels are scoreboard values; Emerald Coin drops are extra items.

### Named items (vanilla items renamed + retextured in the RP)

| Name | Vanilla | Texture override | Notes |
| --- | --- | --- | --- |
| Orbis Blade | `diamond_sword` | `diamond_sword.png` (cyan sword) | Starter, Unbreaking III, Orbis Slash |
| Groveborn Blade | `iron_sword` | `iron_sword.png` (green-steel sword) | Tier 2, Unbreaking III + Sharpness I |
| Trork Club | `iron_axe` | `iron_axe.png` (brown club) | Unbreaking III, Trork Slam |
| Kweebec Charm | `golden_sword` | `gold_sword.png` (green leaf) | Unbreaking III, Nature's Boon |
| Warden's Edge | `netherite_sword` | `netherite_sword.png` (teal-black blade) | Boss reward / forge |
| Grove Guide / Grove Stew / Swiftroot Bite | `book` / `mushroom_stew` / `cookie` | `book.png` / `mushroom_stew.png` / `cookie.png` | Guide / heal / speed snack |
| Emerald Coin / Ember Shard / Warden's Heart | `gold_nugget` / `blaze_powder` / `nether_star` | `gold_nugget.png` / `blaze_powder.png` / vanilla | Coin / shard / boss drops |
| Cottontail Pelt / Grove Plume / Speckled Egg | `leather` / `feather` / `egg` | `leather.png` / `feather.png` / `egg.png` | Critter drops |

(All under `textures/items/` in the RP; Campfire Kit and Golden Apple use vanilla looks.)

### Skills (buttons or commands; each checks unlock tag + cooldown)

| Skill | Command | Unlocked by | Effect | Cooldown |
| --- | --- | --- | --- | --- |
| Orbis Slash | `/function grove/skills/slash` | Starter | Instant Damage II to `family=monster` within 6 blocks, crit particle, bite sound | 7 s (140 ticks) |
| Trork Slam | `/function grove/skills/slam` | Trork Club | Instant Damage III in 5 blocks, Resistance I 4 s, explosion, roar | 12 s (240 ticks) |
| Nature's Boon | `/function grove/skills/boon` | Kweebec Charm | Instant Health II, Regeneration II 6 s, Absorption II 12 s, heart particle | 20 s (400 ticks) |

Only `family=monster` is hit: Trork, Wild Beasts, Varthen. Kweebec Guards, NPCs and critters are never hurt by skills.

### Levels

| Level | Starts | XP source | Advance |
| --- | --- | --- | --- |
| Combat (`o_combat`, XP `o_cxp`) | Lv 1 | Scout +1, Brute +2, Varthen +3, hunt turn-in +3 | 5 XP → +1 level |
| Mining (`o_mining`, XP `o_mxp`) | Lv 1 | Ember Vein +1 (with +2 coins) | 4 XP → +1 level |

## 8. World settings / side effects of `/function grove/start`

- `sendCommandFeedback false`, `doMobSpawning false`, `keepInventory true`, `doWeatherCycle false`; `difficulty normal`, `time set day`, `weather clear`, `setworldspawn 0 101 7`.
- **37 dummy objectives:** `o_on o_quest o_coins o_tokens o_shards o_combat o_cxp o_mining o_mxp o_cdslash o_cdslam o_cdboon o_cdmine o_hud o_prompt o_seen o_cs o_cb o_cboss o_ps o_pb o_ds o_db o_breq o_bact o_adds o_addcd o_slow o_aoecd o_hk o_hunt o_wb o_pw o_dw o_cc o_pc o_dc`.
- Clears/rebuilds `x -48..49, z -16..16, y 100..114` with 4 `/fill` commands (≤ 12,375 blocks each, under the 32,768 limit).
- Kills all `family=orbis` entities, then summons 1 Grove Core, 3 NPCs, 5 Scouts, 2 Brutes, 2 Beasts, 2 Guards, 7 critters; sets core scores (incl. `o_wb/o_pw 2`, `o_cc/o_pc 7`).
- `tick.json` runs `grove/tick` every tick (124 command lines, section 11).

## 9. Full command list (30 functions, all under `/function`)

| Command | Who | What it does |
| --- | --- | --- |
| `grove/start` | player | Builds camp + grove + bridge + Hall, gamerules/spawn, clears `family=orbis`, summons core/NPCs/mobs/wildlife; new players get the kit (Orbis Blade, pickaxe, bread, Grove Guide, 20 coins, levels 1/1, Slash, hunt 0/0); teleports to camp. Progress kept |
| `grove/tick` | `tick.json` | Welcome, timers, rescue, slow clock (counts, caps, shard/XP credit, hunt progress, critter coins, boss adds/defeat), quest 3→6, boss trigger/AoE, level-ups, HUD + hunt line + boss banner, prompts, zone tags |
| `grove/menu` | player | Stats + buttons: Skills, Field Guide, Return to Camp, Elder, Shop; **[Begin Adventure]** if not started |
| `grove/guide` | player | Field guide: story, quest chain, controls, where to go, Grove Guide, camp life, shop prices, skills, commands |
| `grove/camp` | player | Teleports to camp `(0,101,7)` |
| `grove/skills` | player | Skills menu with 3 skill buttons |
| `grove/skills/slash` / `slam` / `boon` | player | Orbis Slash (140-tick cd) / Trork Slam (240) / Nature's Boon (400); each needs its tag + `o_on=1` |
| `grove/mine` | player near `(-10,101,9)` | Ember Vein: +2 coins, +1 Mining XP, 30-tick cooldown; hint if far |
| `grove/npc/elder` | player | Elder dialogue by quest step; **[Accept: Slay the Trork Scouts]** at step 1 |
| `grove/npc/elder_accept` | player | Accepts the quest (1 → 2), ensures Slash tag |
| `grove/npc/shop` | player | Shop menu: 12 buttons, coins + tokens |
| `grove/npc/scout` | player | Scout dialogue: **[Accept: Hunt 3 Wild Beasts]**, progress while hunting, **[Turn in hunt]** at 3/3, quest tips |
| `grove/npc/scout_accept` | player | Starts a hunt (`o_hunt 1`, `o_hk 0`); if `o_wb` ≤ 3 summons 3 Wild Beasts at `(-36,-1) (-41,-6) (-33,5)` |
| `grove/npc/scout_turnin` | player, 3 kills | +25 coins, +3 Combat XP; clears `o_hunt`, `o_hk` |
| `grove/shop/buy_blade` | 80 coins | Orbis Blade (`diamond_sword`, Unbreaking III) to main hand |
| `grove/shop/buy_groveblade` | 120 coins | Groveborn Blade (`iron_sword`, Unbreaking III + Sharpness I) to main hand |
| `grove/shop/buy_club` | 60 coins | Trork Club (`iron_axe`, Unbreaking III), unlocks Trork Slam |
| `grove/shop/buy_charm` | 80 coins | Kweebec Charm (`golden_sword`, Unbreaking III), unlocks Nature's Boon |
| `grove/shop/buy_apple` | 15 coins | Golden Apple ×1 |
| `grove/shop/buy_beef` | 8 coins | Cooked Beef ×4 |
| `grove/shop/buy_stew` | 20 coins | Grove Stew ×1 + Instant Health II + Regeneration 4 s |
| `grove/shop/buy_swiftroot` | 15 coins | Swiftroot Bite ×2 + Speed II 30 s |
| `grove/shop/buy_campfire` | 25 coins | Campfire ×1 + Cooked Beef ×2 |
| `grove/shop/buy_guide` | free | Spare Grove Guide (`book`) |
| `grove/shop/temper_blade` | 2 tokens | Diamond sword, Unbreaking III + Sharpness II, main hand |
| `grove/shop/forge_edge` | 4 tokens | Warden's Edge (`netherite_sword`, Unbreaking III + Sharpness II), main hand |
| `grove/restock` | player | Scouts at `(-21,-6) (-30,7)` only if `o_cs` ≤ 4; Brute at `(-43,-3)` only if `o_cb` ≤ 2 |
| `grove/reset` | player | Clears your scores (incl. `o_hunt`, `o_hk`) + tags; run `grove/start` again |

## 10. 1.18.12 compatibility notes

- **No `hasitem`** (1.18.30+): no inventory/held-item detection. Skills and shop goods use chat buttons/commands; weapons go to the main hand; consumables give the item and apply the effect at purchase; forage drops are trophies while the **coins** feed the shop.
- **No boss bar** (`/bossbar` is Java only): actionbar banner while Varthen lives + spawn title.
- **Only `dummy` objectives:** the invisible `orbis:core` counts live scouts, brutes, wild beasts, critters and Varthen every 4 ticks and turns decreases into shards, Combat XP, hunt progress, critter coins and boss-defeat detection.
- **Old execute only** (new syntax is 1.19.50+); **no custom items/blocks** (need experiments or 1.20+) → vanilla items renamed in `en_US.lang` + RP texture overrides + enchant glint + function effects.
- **Buttons** use `tellraw` `clickEvent` `run_command` + the typed command in gray. **No book pages** from commands → Grove Guide = named book + `/function grove/guide`.
- **Order rule:** every line re-checks its selector, so state changes (`o_hunt 1`, `o_hk 0`, `o_quest 2`, cooldowns) are written last in each function (caught by the simulator in v1.1).
- **Era JSON:** entities `format_version 1.16.0`, empty `component_groups`/`events`, no NBT in `/summon`.

## 11. Performance audit and validation

### Performance audit (v1.1 vs v1)

`tick.json` runs one function, `grove/tick`, every game tick. Counts are from the built `grove/tick.mcfunction`.

| Measure | v1 | v1.1 |
| --- | --- | --- |
| Command lines in `grove/tick` | 124 | **124** (same) |
| Lines acting every tick (not slow-gated) | 81 | **70** |
| Slow-block lines (Grove Core `o_slow=4`, act 1 of 4 ticks) | 43 | 54 |
| Lines containing `@e[` | 68 | 75 (54 slow, 21 every tick) |
| Lines containing `@a` | 86 | 75 (21 slow, 54 every tick) |
| `@e[type=orbis:core]` selector uses | 107 | 72 (core self-work uses `@s`: 97 uses) |
| Boss banner sends while boss lives | every tick | every 10 ticks per player (with HUD) |

- **Heaviest function:** `grove/tick` (only scheduled function; `grove/start` is longer at 256 lines but runs on demand). Heaviest lines: the slow-block counts, e.g. `execute @e[type=orbis:core,scores={o_slow=4}] ~ ~ ~ execute @e[type=orbis:trork_scout] ~ ~ ~ scoreboard players add @e[type=orbis:core] o_cs 1` — 1 of 4 ticks, bounded to 6 scouts; each scans only its own type, nothing scans all entities.
- **Every-tick selectors:** 21 `@e[` lines, all `type=`-filtered (Grove Core = 1 entity, Varthen = 0–1); zero unfiltered `@e`. 54 `@a` lines, all score/tag/position filtered (`o_on=1`, `o_hud=..0`, ...); zero unfiltered `@a`.
- **Lighter vs v1:** 11 fewer every-tick lines; boss banner throttled; core self-work uses `@s`; Ember Vein prompt and zone sounds removed; 4 fewer particles; fewer prompt lines. **Added (bounded, mostly slow-gated):** 4 count lines, 3 cap kills (`c=1`), 6 hunt-delta lines, 4 critter-coin lines, 1 hunt HUD line. Validator enforces the budget (`TICK_LINE_BUDGET = 124`).
- **2 GB iPad:** same tick line count as v1; 7 tiny critters (random_stroll + look_at_player only); slow block 5×/s on capped sets. In-game performance is unmeasured (section 12).

### Static validation

`python3 mcpe-hytale/tools/build_orbis.py` → **VALIDATION PASSED**:

- **48 JSON files** parse; manifests `format_version 2`, `min_engine_version [1,18,0]`, version `[1,1,0]`, modules only `data`/`resources`, 4 unique UUIDs, BP depends on RP; no `experimental_`, `hasitem`, `bossbar`, `@minecraft/server`; every BP entity `is_experimental false`, `is_spawnable false`, `is_summonable true`.
- **30 functions / 612 command lines** checked: old-style `execute` only; 22-command whitelist; selectors (37 objectives, ranges); 1.18.11 block ids + data; fill ≤ 32,768; sound/particle/effect/enchant/item/slot whitelists; rawtext JSON; clickEvent targets; `tick.json` → `grove/tick`; **tick budget 124 enforced**.
- **BP ↔ RP:** 12 BP entities (whitelisted components; critters have no attack/target/melee, a loot table and `family=critter`), 12 client entities, 12 geometries (UV boxes fit; animation bones checked per entity), 2 animations, 1 render controller, 7 loot tables, 12 entity textures (11× 64×64 + core 16×16), 13 item textures (16×16), 2 icons (128×128), lang keys for every entity and all 14 renamed items.
- **Zip:** `dist/OrbisGrove.mcaddon` — 106 entries, 66,186 bytes, CRC passes, SHA-256 `1ee3af951887218ea35819b0eb495f4d0192488633cc002c8949804475986323`.

### Headless logic simulation

`python3 mcpe-hytale/tools/sim_orbis.py` → **SIMULATION PASSED**, **7 simulated worlds, 0 failed checks** (Python model of the command subset, **not** Minecraft):

- **v1:** full quest chain, boss AoE/add timing and cap, re-arm, two players sharing rewards, reset, pre-start world, shop prices/refusals, token forge, skill cooldowns/damage, mining, restock.
- **Camp life:** wildlife placed (3/2/2) + Grove Guide; critter loot and passivity; +1 coin per critter kill, no shards; restart does not mint coins. **Hunt:** accept (3 beasts sent) → 2 kills → HUD `2/3` → early turn-in refused → 3rd kill → turn-in (+25 coins, +3 XP, state cleared) → repeat → 6 XP → Combat 2 (1 XP left). **Caps** cull extra scouts/brutes/beasts to 6/3/6; **restock gate** works at 5 scouts and when empty. **Shop:** every new button, Groveborn Blade (Unbreaking III + Sharpness I), stew effects, Swiftroot (cookie ×2 + Speed II), Campfire Kit, free guide, low-coin refusals, guide text sections.

## 12. What is NOT validated (cannot run MCPE here)

**Nothing here has been run inside Minecraft** (no Bedrock runtime here). Untested: importing v1.1.0 and updating a v1 world; critter models/textures/animations and AI (wander/look, fences, platform edges), loot drops; new item textures and `en_US.lang` names on 1.18.12; whether `mushroom_stew`, `cookie`, `book`, `campfire`, `feather`, `egg`, `leather` ids/texture paths match; `effect speed 30 1` / `effect instant_health` from the shop; critter coin credit and hunt progress feel; `kill @e[type=...,c=1]` caps and core gate timing; chat buttons; HUD/hunt/boss-banner overlap; sounds/particles; performance on the 2 GB iPad (tick = 124 short lines as in v1 plus 7 tiny entities — unmeasured).

Check first on device: (1) import shows 1.1.0 and `/function grove/start` runs cleanly on a v1 world, (2) new item names + three critters look right, (3) Scout accept → actionbar progress → turn-in pays 25 coins + 3 Combat XP, (4) a rabbit kill adds +1 coin and drops coins/pelt.

## 13. Repo layout, rebuild and release

```
mcpe-hytale/
  README.md, RELEASE_NOTES.md    docs + GitHub release body
  assets/ (13 item PNGs + icon), dist/OrbisGrove.mcaddon   build outputs, not committed
  tools/  orbis_art.py (PNG, item art, cube painting/UVs) · orbis_models.py (entity boxes + paint)
          orbis_defs.py (manifests, UUIDs, objectives, entities, loot, lang, animations)
          orbis_funcs.py (helpers + tick) · orbis_funcs_world.py (start/menu/guide/camp/skills/mine)
          orbis_funcs_b.py (NPCs, hunt, 12 shop goods, reset, restock) · build_orbis.py (build + validate)
          validate_orbis.py + validate_orbis_b.py (validator) · sim_core.py, sim_orbis.py,
          sim_scenarios.py, sim_camp.py (dev-only simulator, 7 worlds)
.github/workflows/orbis-grove.yml   workflow_dispatch only (inputs: tag, title): build, validate,
                                    simulate, create/update that release (--latest=false), upload asset
```

- **Rebuild locally:** `python3 mcpe-hytale/tools/build_orbis.py` (Python 3 stdlib only), then `python3 mcpe-hytale/tools/sim_orbis.py`. Repo holds source only; the workflow builds the asset.
- **Release each round:** commit `mcpe-hytale/` to `main`, then run workflow **"Orbis Grove addon release"** with `tag` (e.g. `orbis-v1.1`) and `title`: it builds, validates, simulates, creates/updates that release (`--latest=false`, notes from `RELEASE_NOTES.md`) and uploads `OrbisGrove.mcaddon` with `--clobber`. The Swift wrapper, `ios.yml` and all other releases are untouched; commits use `[skip ci]` so `ios.yml` never runs on them.
- **Art note:** all art is original code-generated pixel art (`orbis_art.py` + `orbis_models.py`); v1.1 adds 7 item icons and 3 critter models/textures. No ripped or copyrighted assets.
