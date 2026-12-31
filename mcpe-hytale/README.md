# Orbis Grove v1.4 "Deepworks" — Emerald Grove + Howling Sands + Borea + mine, workbench, perks, achievements (Minecraft Bedrock 1.18.12)

Original, Hytale-inspired addon for **Minecraft Bedrock / MCPE 1.18.12** (Nirab's iPad, 6th gen, 2 GB RAM). Pure-JSON BP + RP: no JavaScript, no `@minecraft/server`, no experiments, no custom blocks or items, old `execute` only, no `hasitem`, no `/bossbar`.

- **Download (v1.4):** https://github.com/9hpcj25ckb-hash/freebuff-lite/releases/download/orbis-v1.4/OrbisGrove.mcaddon
- **Release page:** https://github.com/9hpcj25ckb-hash/freebuff-lite/releases/tag/orbis-v1.4
- **File:** `OrbisGrove.mcaddon` — **160,891 bytes**, 229 files (`OrbisGrove_BP/` + `OrbisGrove_RP/`), pack version **1.4.0**, `min_engine_version [1,18,0]`, manifests `format_version 2`
- **SHA-256:** `57a156859a449daf71e36f4dc557a9f87f2b1cc935ad867ef8ac71e48c9c9655`
- **Earlier releases** (`https://github.com/9hpcj25ckb-hash/freebuff-lite/releases/tag/<tag>`): `orbis-v1.3` "Frostvault" · `orbis-v1.2` "Howling Sands" · `orbis-v1.1` "Camp Life" · `orbis-v1` v1.0.0
- **Detailed references:** [docs/DEEPWORKS.md](docs/DEEPWORKS.md) (v1.4) · [docs/FROSTVAULT.md](docs/FROSTVAULT.md) (v1.3 zone 3 + dungeon) · [docs/HOWLING_SANDS.md](docs/HOWLING_SANDS.md) (zone 2, camp life, Hakim)

The Freebuff Lite Swift wrapper, its workflow (`ios.yml`), and the `native-v3`, `native-v2`, `native-v1` and `latest` releases are not touched by this addon.

## Changelog

### v1.4 "Deepworks" (release `orbis-v1.4`)
- **Mine:** command-built mine under the Grove, stair at **(10,101,10..12)**, 3 lit halls at floors **y 86 / y 78 / y 70**; **6 veins = 12 ore nodes** (cap 12). Old-style `detect … air 0` with a marker (`o_orn`) pays and restores the ore. **Deeper is better:** Duskiron Ore +3 coins/+1 Mining XP, Gildstone Ore +6/+2, Starstone +12/+3 (`raw_iron` / `raw_gold` / `diamond`); 4-slow-tick cooldown (`o_orncd`). Section 2.
- **Workbench (`grove/craft`, station 12,101,8):** 6 recipes, each checks materials + coins and refuses with a message when short: tier blades 2/3/4 (**Groveborn Blade** 2 Duskiron + 40; **Sandreaver** 2 Duskiron + 2 Gildstone + 120; **Rimecleaver** 2 Gildstone + 3 Starstone + 180 + Frost Rend), **Deepforge Cuirass** (4 Duskiron + 2 Gildstone + 100), **Deepcore Pickaxe** (2 Duskiron + 1 Starstone + 80), one-time **Deepglow Lantern Kit** upgrade (2 Gildstone + 1 Starstone + 90, needs `o_lightkit=1`). `o_crf` scratch flag: no spam/restart farming.
- **Skill perks (2 per skill, 8 total):** unlock at 3 uses / 6 uses (`o_sl o_sm o_bn o_rd` → `o_pk1..o_pk8`): Slash Wide (r 6→8) / Keen (dmg II→III); Slam Earthshaker (r 5→7) / Quick Slam (cd 240→160); Boon Deep Boon (regen 6→10, absorb 12→18 s) / Quick Boon (cd 400→280); Rend Wide Rend (r 6→9) / Bitter Rend (dmg II→III, cd 200→150). `+`/`-` state in `/function grove/skills` and the guide; survives `grove/start`.
- **Achievements:** 10 one-time flags `o_a1..o_a10` + `o_acnt`, menu `/function grove/achievements`: First Blood, Boss Breaker, Three Zones, Hall Cleared, Good Customer, Tier-4 Weapon, Deep Delver, Pick to Stone, Frostsmith, Deepworks Smith; reward **1 Deepworks Seal** (`gold_ingot`); totals in guide + menu; slow-gated only.
- **Lag + wiring:** `grove/tick` **86 lines** = **51 every-tick** (same as v1.3) + **35 slow-gated**; all three sleep gates unchanged (`grove/gates` 22 lines); deep tick 217 lines from ONE slow-gated core line; `sands/tick` 40, `borea/tick` 22, `dungeon/tick` 146. Welcome, Grove Guide, menu and both new menus wired; README + [docs/DEEPWORKS.md](docs/DEEPWORKS.md). Totals: **78 functions, 89 JSON, 2,267 command lines, 24 entities, 12 loot tables, 35 item textures, 79 lang keys, 123 objectives**.

### Earlier releases
- **v1.3 "Frostvault" (`orbis-v1.3`):** zone 3 Borea (Yrsa → Frost Key, Skadi 5 goods, Frost Leaper / shielded Ice Warden / neutral Snow Strider), Sunken Hall 5-room dungeon (key-locked arena door, 3 waves, Varthen, final chest), gates `o_z2/o_zp` `o_z3/o_z3p` `o_dg/o_dgp`. 69 functions, 85 objectives, tick 85 = 51 + 34, 142,950 bytes.
- **v1.2 "Howling Sands" (`orbis-v1.2`):** zone 2 (Wayfinder, Nara chain, Hakim 5 goods, Dune Wyrm), mobs Skitter/Brute/Nomad, gate `o_z2`/`o_zp`, tick 123 = 66 + 57, `sands/tick` 38, 106,230 bytes.
- **v1.1 "Camp Life" (`orbis-v1.1`):** tick 124 (70 every, 54 slow), caps 6/3/6/4, 3 critters, repeatable Scout hunt, shop +5 goods, Grove Guide book.
- **v1.0.0 (`orbis-v1`):** camp hub, Elder quest, shop, Scout, Varthen, Trork Scout/Brute, Kweebec Guard, Wild Beast, 3 skills, Combat/Mining levels, Ember Vein, named weapons, token forge.

## 1. Import, start, playing

1. **Download** `OrbisGrove.mcaddon` in Safari, then **Files** → tap it → **Share → Copy to Minecraft**. From v1/v1.1/v1.2/v1.3: import 1.4.0 the same way (same UUIDs, replaces the pack); make sure **1.4.0** is active for both packs. Progress is kept.
2. **New world (recommended):** Cheats **ON**, all Experiments **OFF**, activate RP and BP. Chat: `/function grove/start` or **[Begin Adventure]**. Existing world: run `/function grove/start` once — camp/mine rebuilt, new content and objectives added, progress kept.
3. `/function grove/start` clears/rebuilds zone 1 (`x -48..49, z -16..16, y 100..114`), zone 2 (`x 52..126, z -18..18, y 100..114`), Borea (`x -24..24, z -74..-32, y 100..110`) and the mine below y 100. Sets `doMobSpawning false`, `keepInventory true`, `sendCommandFeedback false`, `doWeatherCycle false`, difficulty `normal`, time `day`, weather `clear`, spawn `0 101 7`. With cheats off, commands do nothing.
4. **Starter kit (new players):** Orbis Blade (`diamond_sword`, Unbreaking III), stone pickaxe, 4 bread, **Grove Guide** book, 20 coins, levels 1/1, **Orbis Slash**, blade tier 1.
5. **First route:** Elder `(-5,-5)` → accept → **Deepworks** stair `(10,101,10..12)`, workbench `(12,101,8)` → `/function grove/craft`, `/function grove/achievements` → Scout `(0,101,-9)` → gate `(-12,101,-3)` → zone 2 / zone 3 → Sunken Hall `(25,101,0)`.
6. **Prompts:** near an NPC or station (radius 3, repeats every 8 s) or in the grove / Sunken Hall you get buttons + typed command; everything also works as `/function` (section 5).
7. **HUD:** coins, Combat, Mining, task. Zone 1 actionbar every 10 ticks (skipped for `o_z2=1,o_z3=1,o_dg=1`). Zone-2/3/dungeon ticks write their own line only for players inside; dungeon line carries `[Wave n/3]`. Hunt line wins; Varthen banner skips `o_z3=1,o_dg=1`.
8. **Guide / survival:** named `book` (free spare at shop); read with `/function grove/guide`. `keepInventory` on; `barrier` above fences/rails; lost zone-1 players (over 72 blocks from camp) teleport back (`o_z2`/`o_z3` exempt); the mine is inside that radius.

### Main quest (`o_quest`)

| Step | HUD task | Advances when | Reward |
| --- | --- | --- | --- |
| 1 | Speak with Elder Kweebec | talk → **[Accept]** | quest 2 |
| 2 | Slay all 5 Trork Scouts | 5 grove scouts dead | +30 coins, quest 3 |
| 3 | Collect 8 Ember Shards | Scout +1, Brute +2 per kill | at 8+: +30 coins, +2 tokens, quest 4 |
| 4 | Enter the Sunken Hall | trigger `(25,101,0)` r4 | dungeon hint, quest 5 |
| 5 | Key room → arena door with Frost Key → 3 waves → Varthen | Varthen dies (dungeon tick) | +120 coins, +3 tokens, **Warden's Edge** (`netherite_sword`, U3 + Sharpness II), +3 Combat XP, +1 Warden's Heart, quest 6, final chest |
| 6 | Grove saved | — | `grove/restock`; `grove/reset` + `grove/start` replays |

Combat XP: Scout +1, Brute +2, Varthen +3, hunt +3; 5 XP per level. `grove/start` reseals the dungeon door and removes live dungeon mobs; key/chest flags stay.

## 2. Deepworks (v1.4)

**Mine and ore (`grove/deep/tick`, slow-gated).** Covered stair **(10,101,10..12)** → hall 1 `x -26..-4, z 0..12, floor y 86` → 9 steps `(-22,86,5..7)` → hall 2 `x -42..-30, floor y 78` → 9 steps `(-34,78,5..7)` → hall 3 `x -54..-42, floor y 70`. All enclosed and lit.

| Ore node | Layer | Block | Position | Pays |
| --- | --- | --- | --- | --- |
| 1–4 (veins A, B) | 1 shallow y 86 | `iron_ore` | `(-26,88..89,2)` · `(-12,88..89,12)` | **Duskiron Ore**: +3 coins, +1 Mining XP, `raw_iron` |
| 5–8 (veins C, D) | 2 mid y 78 | `gold_ore` | `(-42,80..81,3)` · `(-36,80..81,0)` | **Gildstone Ore**: +6 coins, +2 Mining XP, `raw_gold` |
| 9–12 (veins E, F) | 3 deep y 70 | `diamond_ore` | `(-54,72..73,3)` · `(-44,72..73,12)` | **Starstone**: +12 coins, +3 Mining XP, `diamond` |

Break an ore block within 4 blocks of the player: on the next slow tick (≤0.2 s) the position check sets `o_orn=N`, `detect … air 0` pays and announces (`You mine …`), `o_orncd 4` starts the 0.8 s payout cooldown, and the ore block is restored. **Max 12 markers** (`ORE_MARKER_CAP`), cleared every pass. Nobody near → no payout and the ore stays open for the next miner.

**Workbench (`/function grove/craft`, station 12,101,8).**

| Recipe | Needs | Coins | Result |
| --- | --- | --- | --- |
| **Groveborn Blade** (`grove/craft/tier2`) | 2 Duskiron | 40 | `iron_sword` U3 + Sharp I, main hand, tier 2 |
| **Sandreaver** (`grove/craft/tier3`) | 2 Duskiron + 2 Gildstone | 120 | `diamond_axe` U3 + Sharp II, tier 3 |
| **Rimecleaver** (`grove/craft/tier4`) | 2 Gildstone + 3 Starstone | 180 | `netherite_axe` U3 + Sharp III, unlocks **Frost Rend**, tier 4 |
| **Deepforge Cuirass** (`grove/craft/cuirass`) | 4 Duskiron + 2 Gildstone | 100 | `diamond_chestplate` in `slot.armor.chest` |
| **Deepcore Pickaxe** (`grove/craft/pickaxe`) | 2 Duskiron + 1 Starstone | 80 | `diamond_pickaxe` U3 + Efficiency III, main hand |
| **Deepglow Lantern Kit** (`grove/craft/deepglow`) | 2 Gildstone + 1 Starstone + Skadi's kit (`o_lightkit=1`) | 90 | +8 `lantern`, +32 `torch`, Night Vision 120 s — one-time (`o_deepglow=1`) |

Short of materials/coins → `Not enough …` message, nothing deducted; Deepglow adds "already yours" (one-time) and "do not own a Frostlight Lantern Kit". Spam-click and restart cannot farm any recipe (`o_crf` scratch flag; `grove/start` keeps ore, craft count, tier, kit and Deepglow flags). Crafting counts a trade (`o_trades`).

**Skill perks (use counters, `/function grove/skills`).**

| Skill (counter) | Perk 1 (3 uses) | Perk 2 (6 uses) |
| --- | --- | --- |
| **Orbis Slash** (`o_sl`) | **Wide Slash** (`o_pk1`): radius 6 → 8 | **Keen Slash** (`o_pk2`): Instant Damage II → III |
| **Trork Slam** (`o_sm`) | **Earthshaker** (`o_pk3`): radius 5 → 7 | **Quick Slam** (`o_pk4`): cooldown 240 → 160 ticks |
| **Nature's Boon** (`o_bn`) | **Deep Boon** (`o_pk5`): regeneration 6 → 10 s, absorption 12 → 18 s | **Quick Boon** (`o_pk6`): cooldown 400 → 280 ticks |
| **Frost Rend** (`o_rd`) | **Wide Rend** (`o_pk7`): radius 6 → 9 | **Bitter Rend** (`o_pk8`): damage II → III, cooldown 200 → 150 ticks |

Unlocked perks show `§a+`, locked `§8-` with the uses needed, in `/function grove/skills` and `/function grove/guide`; unlock message + sound at the moment. Flags and counters survive `grove/start`.

**Achievements (`/function grove/achievements`, 10 one-time).** First Blood (`o_kills≥1`) · Boss Breaker (Varthen `o_quest=6` or Dune Wyrm `o_zws=2`) · Three Zones (`o_vz2=1,o_vz3=1`) · Hall Cleared (`o_dfc=1`) · Good Customer (any trader purchase or craft, `o_trades≥1`) · Tier-4 Weapon (`o_tier=4`) · Deep Delver (Starstone mined, `o_star≥1`) · Pick to Stone (any ore mined, `o_mined≥1`) · Frostsmith (`o_fkey=1`) · Deepworks Smith (any craft, `o_craft≥1`). Each pays **1 Deepworks Seal** (`gold_ingot`) once, adds 1 to `o_acnt`, shows `Total: n/10`. Guide total line: `Achievements: <o_acnt>/10 unlocked`; menu shows `Achievements unlocked: <o_acnt>/10`.

## 3. Map, mobs and economy (summary)

- **Zone 1 (floor y=100, walk y=101):** camp hub `x −14..14, z −14..14` (spawn `0 101 7`, campfire `0 100 2`, Elder `(-5,-5)`, Deserter `(5,-4)`, Scout `(0,-9)`, Ember Vein `(-10,9)`, **Workbench `(12,101,8)`**, **mine stair `(10,101,10..12)`**, rabbits `(-7,7) (7,7) (-12,5)`, fowl `(4,6) (-5,4)`); Emerald Grove `x −46..−14` (5 Scouts `(-21,-6) (-22,5) (-29,-8) (-30,7) (-39,0)`, 2 Brutes `(-43,-3) (-35,3)`, 2 Beasts `(-38,-8) (-37,8)`, 2 Guards `(-27,-3) (-27,3)`, 2 Skinks `(-18,4) (-19,-5)`); Deepworks mine `x −54..10, z 0..12, y 70..104`; bridge `x 15..19, z −2..2`; Sunken Hall `x 20..48, z −14..14` (entrance `x 20..25`, side chests `(22,±11)`, key room `x 27..29`, arena door `x=30`, arena `x 31..47`, Varthen `(40,101,0)`, final chest `(44,101,0)`). Prompts: NPC/station r3; grove enter r16 / leave r18; Hall enter r19 / leave r21. Ember Vein: `/function grove/mine` near `(-10,101,9)`. **Borea (zone 3):** `x −24..24, z −74..−32`; Yrsa `(-4,101,-40)`, Skadi `(4,101,-40)`; travel lands `(0,101,-36)`.
- **Entities (`orbis:<name>`, hostile target within 14):** `trork_scout` 20 hp, `trork_brute` 40, `wild_beast` 14, `kweebec_guard` 30 neutral, `varthen` 180 boss (quake 7 s, 2 adds / 14 s max 4), critters `grove_rabbit` 4 / `meadow_fowl` 4 / `sunscale_skink` 5. Zone 2: `sands_wayfinder`, `sandsage_nara`, `dune_trader`, `sand_skitter` 12 ranged, `dune_brute` 60, `dune_nomad` 40 neutral, `sand_wyrm` 240 boss. Zone 3: `frostsage_yrsa`, `frost_trader`, `frost_leaper` 24, `ice_warden` 70 (shield until Frost Rend), `snow_strider` 45 neutral. `core` invisible marker `(0,101,5)`. Caps: Scouts 6, Brutes 3, Beasts 6, adds 4; zone 2/3 caps 6/4/4; dungeon arena 4 leapers + 3 wardens, hall 10 + 6, one Varthen, scout adds 4. One over-cap mob killed per slow tick. No boss bar: `[BOSS]` actionbar banner + titles. Loot tables: [HOWLING_SANDS](docs/HOWLING_SANDS.md) · [FROSTVAULT](docs/FROSTVAULT.md).
- **Trork Deserter** (`/function grove/npc/shop`): Orbis Blade 80, Groveborn Blade 120, Trork Club 60 (Trork Slam), Kweebec Charm 80 (Nature's Boon), Golden Apple 15, Cooked Beef ×4 8, Grove Stew 20, Swiftroot Bite 15, Campfire Kit 25, Grove Guide free; tokens: Temper Orbis Blade 2, Forge Warden's Edge 4.
- **Hakim** (zone 2): Sandreaver 240, Sunstring Bow 150 + 32 arrows, Dunehide Chestguard 140, Duneberry Tonic 35, Wyrmfang 3 Wyrm Scales + 100 coins. **Skadi** (zone 3, `/function grove/borea/npc/skadi`): Rimecleaver 320 (`netherite_axe` U3 + Sharp III, tier 4, Frost Rend), Frostguard Leggings 180 (`iron_leggings`, `slot.armor.legs`), Frostberry Tonic 45 (Regen II 8 s, Resistance 30 s), Frostlight Lantern Kit 60 (`lantern` ×4 + `torch` ×16, unlocks Deepglow, `o_lightkit 1`), Heartstone 2 Warden's Hearts + 150 coins (`emerald`, `o_wkc`).
- **Coins:** start 20; quest +30 (2→3), +30 +2 tokens (3→4); Varthen +120, +3 tokens; Ember Vein +2 (+1 Mining XP, 1.5 s cd); wildlife +1/kill; Scout hunt +25; **Deepworks ore +3/+6/+12** (y 86/78/70). Zone 2: Nara +40/+60, Wyrm first kill +150 +3 tokens, repeat +60, Nomad barter +25. Zone 3: Yrsa +45/+70, side chests +25, final chest +100 +2 tokens first / +35 repeat, Strider barter +40. Scoreboards drive everything; drops are bonus items. **Levels:** Combat (Scout +1, Brute +2, Varthen +3, hunt +3, Nara +3/+4, Wyrm +5/+2, Yrsa +3/+4, chests +1/+2/+1; 5 XP/level); Mining (Ember Vein +1, **ore +1/+2/+3**; 4 XP/level). **Skills:** Orbis Slash (starter, cd 140), Trork Slam (club, cd 240), Nature's Boon (charm, cd 400), Frost Rend (Rimecleaver, cd 200) — 8 perks improve them; only `family=monster` is hit.

## 4. `/function grove/start` side effects

- `sendCommandFeedback false`, `doMobSpawning false`, `keepInventory true`, `doWeatherCycle false`; `difficulty normal`, `time set day`, `weather clear`, `setworldspawn 0 101 7`.
- **123 dummy objectives:** all 85 v1.3 names unchanged + **38 v1.4**: `o_dusk o_gild o_star o_mined o_orn o_orncd o_crf o_craft o_tier o_trades o_lightkit o_deepglow o_sl o_sm o_bn o_rd o_pk1..o_pk8 o_kills o_vz2 o_vz3 o_acnt o_a1..o_a10`. None renamed or removed, no resets.
- Clears/rebuilds zone 1, zone 2 and Borea, kills `family=orbis`, summons 1 core, 8 NPCs, zone populations (24 mobs + 7 critters), builds the **mine + workbench**, sets core scores.
- **Existing worlds:** all scores kept; missing v1.4 scores created as 0 for started players (`add … 0`); `o_tier` backfilled (quest 6 → 4, otherwise 0 → 1); new players get the kit (started players are not overwritten). Entities rebuild; reseals the Sun Gate and the arena door. `tick.json` lists only `grove/tick`.

## 5. Commands and 1.18.12 compatibility

- **78 functions**, all under `/function`. New in v1.4: `grove/deep/tick` · `grove/craft` · `grove/craft/tier2|tier3|tier4|cuirass|pickaxe|deepglow` · `grove/achievements`. Full tables: [DEEPWORKS](docs/DEEPWORKS.md) section 7 and [FROSTVAULT](docs/FROSTVAULT.md) section 6. Every command is also in `/function grove/guide`.
- **No `hasitem`** (1.18.30+): no inventory detection. Weapons go to main hand; consumables give item + effect at purchase; drops are extras while coins drive the shop. **No boss bar**: actionbar banner + spawn title for both bosses. **Only `dummy` objectives**; invisible `orbis:core` counts live mobs every 4 ticks.
- **Old execute only**, incl. **`detect`** (`execute <sel> <x> <y> <z> detect <bx> <by> <bz> <block> <data> <cmd>`). **No custom items/blocks** → vanilla renames in `en_US.lang` + RP texture overrides + enchant glint + function effects.
- **Nested `/function`:** `grove/tick` → `grove/gates` (slow-gated) → `grove/sands/tick` (`o_zp`) / `grove/borea/tick` (`o_z3p`) / `grove/dungeon/tick` (`o_dgp`); `grove/tick` → `grove/deep/tick` (slow-gated, no flags); `grove/sands/tick` → `grove/sands/gate`; `grove/deep/tick` may only call `grove/deep/*`. Validator rejects all other nested calls.
- **Order rule:** state changes written last; every line re-checks its selector. **v1.4 blocks/items:** `iron_ore`, `gold_ore`, `diamond_ore`, `crafting_table`; `raw_iron`, `raw_gold`, `diamond`, `diamond_chestplate`, `diamond_pickaxe`, `gold_ingot`; enchant `efficiency`; scratch flag `o_crf`. **Era JSON:** entities `format_version 1.16.0`, no NBT in `/summon`.

## 6. Performance audit and validation

`tick.json` runs one function, `grove/tick`, every game tick.

| Measure | v1 | v1.1 | v1.2 | v1.3 | v1.4 |
| --- | --- | --- | --- | --- | --- |
| Command lines in `grove/tick` (budget 124) | 124 | 124 | 123 | 85 | **86** |
| Every-tick lines (budget 51 = v1.3) | 81 | 70 | 66 | 51 | **51** |
| Slow-block lines (`o_slow=4`, act 1 of 4 ticks) | 43 | 54 | 57 | 34 | **35** |
| Zone work per tick with nobody in a zone | — | — | 0 zone-2 | 0 zone-2/3/dungeon | **0** (deep tick is core-gated, 1 of 4 ticks) |
| Gated ticks (1 of 4 ticks, own flag = 1) | — | — | `sands/tick` 38 | `gates` 22 · `sands` 38 · `borea` 20 · `dungeon` 146 | **`gates` 22 · `deep/tick` 217 · `sands` 40 · `borea` 22 · `dungeon` 146** |

- **Sleep gates (unchanged):** one slow-gated line calls `grove/gates` (22 lines): `o_z2`/`o_zp` (r38 around `86,101,0`), `o_z3`/`o_z3p` (r34 around `0,101,-52`), `o_dg`/`o_dgp` (r22 around `34,101,0`); each zone tick runs only when its own flag is 1. **New:** one more slow-gated line calls `grove/deep/tick` (ore mining, perk unlocks, achievements, workbench prompt) — 1 of 4 ticks for everyone, never every tick; it never contains `o_slow` or wakes a zone.
- **Validator budgets:** `TICK_LINE_BUDGET = 124`, `TICK_EVERY_TICK_BUDGET = 51`, `tick.json == ["grove/tick"]`, one `grove/gates` call, one `grove/deep/tick` call, `grove/tick` free of `detect`/`o_orn`/`o_a1`/`o_a2`/`o_acnt`/`o_pk1`/`o_dusk`/`o_gild`/`o_star`, exact gate lines, nested `function` only in the allowed six functions.
- **Static validation (`python3 mcpe-hytale/tools/build_orbis.py` → VALIDATION PASSED):** **89 JSON** (manifests `format_version 2`, `min_engine_version [1,18,0]`, version `[1,4,0]`, 4 UUIDs, BP → RP dependency; no `experimental_`, `hasitem`, `bossbar`, `@minecraft/server`, scripts or custom blocks/items); **78 functions / 2,267 command lines** (old-style `execute` only incl. `detect`; 123 objectives; Deepworks invariants: ore cap 12, marker + detect + restore per node, increasing curve, 8 perk unlocks at 3/6 uses, 10 achievement flags + rewards + `o_acnt`, recipe refusals/deductions/`o_crf`, start creates new scores with `add … 0` and builds mine/workbench, guide/menu/achievements wiring, 6 new lang keys); **BP ↔ RP**: 24 BP + 24 client entities, 24 geometries, 12 loot tables, 24 entity + **35 item textures** (6 new original icons in `orbis_art_deep.py`), 2 icons, **79 lang keys**; **zip**: 229 entries, **160,891 bytes**, CRC passes, SHA-256 `57a156859a449daf71e36f4dc557a9f87f2b1cc935ad867ef8ac71e48c9c9655`.
- **Headless simulation (`python3 mcpe-hytale/tools/sim_orbis.py` → SIMULATION PASSED):** **27 simulated worlds, 0 failed checks** (Python model, not Minecraft). v1.4 adds `sim_deep.py` / `sim_deep_b.py` (5 worlds: mine depth/cooldown/restore, all 6 recipes success + refusal + spam/restart + one-time Deepglow, all 8 perks + effects + menus + start, all 10 achievements + one-time + menu/guide totals, v1.3-world `grove/start` survival + tier backfill + reset); the simulator now tracks placed blocks (`fill`/`setblock`/`block_at`), old-style `execute … detect` and effect durations. Full check list: [docs/DEEPWORKS.md](docs/DEEPWORKS.md) section 8.

## 7. What is NOT validated (cannot run MCPE here)

**Nothing here has been run inside Minecraft** (no Bedrock runtime here). Untested in game: importing v1.4.0 over a v1.3 world; mine fills and stair tunnels on real terrain; block-break timing for `detect … air` payout + `setblock` restore (no double-pay); workbench station model and prompt radius; `replaceitem`/enchant results (Sharpness on axes, Efficiency on the pickaxe, chest slot) and Night Vision 120 s; real achievement firing; perk damage/radius/cooldown feel and chat layout of the guide/skills text; sounds, particles and FPS on the 2 GB iPad with the extra slow-tick lines.

Check first on device: (1) import shows 1.4.0 and `/function grove/start` keeps a v1.3 world's progress; (2) stair at `(10,101,10..12)` shows the three layers + ore; (3) break iron ore → +3 coins, Duskiron Ore, ore restored, immediate re-break gives nothing; (4) craft tier 2 at `(12,101,8)` + refusal text when short; (5) 3 slashes → `+ Wide Slash` in `/function grove/skills`; (6) first kill → First Blood seal + `/function grove/achievements` count.

## 8. Repo layout, rebuild and release

```
mcpe-hytale/
  README.md, RELEASE_NOTES.md                  docs + GitHub release body
  docs/DEEPWORKS.md · docs/FROSTVAULT.md · docs/HOWLING_SANDS.md   detailed v1.4 / v1.3 / v1.2 reference
  assets/ (35 item PNGs + icon), dist/OrbisGrove.mcaddon   build outputs, not committed
  tools/  orbis_art.py · orbis_art_deep.py · orbis_models.py · orbis_defs.py (+ _a/_b) · build_orbis.py
          orbis_funcs.py · orbis_funcs_world.py (+ _start) · orbis_funcs_skills.py · orbis_funcs_deep.py
          orbis_funcs_b.py · orbis_funcs_sands.py · orbis_funcs_frost.py (+ _a/_b)
          validate_orbis.py + _b + _c (validator, budgets, Deepworks checks)
          sim_core.py · sim_orbis.py · sim_scenarios.py · sim_camp.py · sim_sands.py · sim_frost.py · sim_deep.py / sim_deep_b.py (27 worlds)
.github/workflows/orbis-grove.yml   workflow_dispatch only (tag, title): build, validate, simulate, release
```

- **Rebuild:** `python3 mcpe-hytale/tools/build_orbis.py`, then `python3 mcpe-hytale/tools/sim_orbis.py` (stdlib only). Release: commit `mcpe-hytale/` to `main`, run workflow **"Orbis Grove addon release"** with `tag` + `title` (builds, validates, simulates, creates/updates that release with `--latest=false` and `RELEASE_NOTES.md`; commits use `[skip ci]`). Swift wrapper, `ios.yml` and other releases stay untouched.
- **Art:** all original code-generated pixel art (`orbis_art.py` + `orbis_art_deep.py` + `orbis_models.py`); v1.4 adds 6 item icons (Duskiron Ore, Gildstone Ore, Starstone, Deepforge Cuirass, Deepcore Pickaxe, Deepworks Seal). No ripped or copyrighted assets.
