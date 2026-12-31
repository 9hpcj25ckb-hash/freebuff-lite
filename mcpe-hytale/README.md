# Orbis Grove v1.3 "Frostvault" — Emerald Grove + Howling Sands + Borea + Sunken Hall dungeon (Minecraft Bedrock 1.18.12)

An original, Hytale-inspired addon for **Minecraft Bedrock / MCPE 1.18.12**, built for Nirab's iPad (6th gen, 2 GB RAM). Pure-JSON BP + RP: no JavaScript, no `@minecraft/server`, no experiments, no custom blocks or items.

- **Download (v1.3):** https://github.com/9hpcj25ckb-hash/freebuff-lite/releases/download/orbis-v1.3/OrbisGrove.mcaddon
- **Release page:** https://github.com/9hpcj25ckb-hash/freebuff-lite/releases/tag/orbis-v1.3
- **File:** `OrbisGrove.mcaddon` — **142,950 bytes**, 214 files (`OrbisGrove_BP/` + `OrbisGrove_RP/`), pack version **1.3.0**, `min_engine_version [1,18,0]`, manifests `format_version 2`
- **SHA-256:** `ec70e3291d2817280387d393c84a784fdec7672be15cca95dc69f57c46e5bccd`
- **Previous releases:** `orbis-v1.2` "Howling Sands" (https://github.com/9hpcj25ckb-hash/freebuff-lite/releases/tag/orbis-v1.2) · `orbis-v1.1` "Camp Life" (https://github.com/9hpcj25ckb-hash/freebuff-lite/releases/tag/orbis-v1.1) · `orbis-v1` v1.0.0 (https://github.com/9hpcj25ckb-hash/freebuff-lite/releases/tag/orbis-v1)
- **Detailed references:** [docs/FROSTVAULT.md](docs/FROSTVAULT.md) (v1.3 zone 3 + dungeon) · [docs/HOWLING_SANDS.md](docs/HOWLING_SANDS.md) (zone 2, camp life, Hakim)

The Freebuff Lite Swift wrapper, its workflow (`ios.yml`), and the `native-v3`, `native-v2`, `native-v1` and `latest` releases are not touched by this addon.

## Changelog

### v1.3 "Frostvault" (release `orbis-v1.3`)
- **Zone 3: Borea** — command-built cold highland north of the Grove (snow, `snow_layer`, packed ice, ice, stone, spruce), own camp. Travel: Wayfinder **[Travel: Borea]**, `/function grove/travel/borea` (lands `(0,101,-36)`), `/function grove/travel/camp`; `[Travel: Howling Sands]` unchanged.
- **3 zone-3 mobs (original art, capped + culled):** **Frost Leaper** (fast, speed 0.46, cap 6), **Ice Warden** (shielded brute: 70 HP, Resistance III shield until shattered by Frost Rend, knockback resistance 0.9, cap 4), **Snow Strider** (neutral; barter 3 Frost Motes → 40 coins, cap 4).
- **2 camp NPCs:** **Frostsage Yrsa** (one-time chain: 5 Frost Leapers → 8 Frost Motes → Frost Key) and **Frost Trader Skadi** (Rimecleaver 320 tier-4 blade unlocking Frost Rend, Frostguard Leggings 180, Frostberry Tonic 45, Frostlight Lantern Kit 60, Heartstone 2 Warden's Hearts + 150 coins — all above zone-2 prices).
- **Sunken Hall 5-room dungeon:** entrance, 2 side rooms (pack + chest each), key room (Frost Key drop), arena door (refuses without the key; `/function grove/dungeon/door`), arena with **3 waves** and a `[Wave n/3]` HUD line that never overlaps the quest step, then Varthen. Boss defeat opens the **final chest**: one-time first clear (+100 coins, +2 tokens, +2 Combat XP, Heart, Golden Apple, 2 Frost Motes) and smaller repeat (+35 coins, +1 Combat XP, 1 Frost Mote). Leaving/dying clears all dungeon mobs and re-arms; key/chest flags stay.
- **Sleep gates:** `grove/tick` **85 lines** = **51 every-tick** (v1.2: 66) + **34 slow-gated**; one slow-gated line calls 22-line `grove/gates`, which sets `o_z2`/`o_zp`, `o_z3`/`o_z3p`, `o_dg`/`o_dgp` separately and calls `sands/tick` (38), `borea/tick` (20) or `dungeon/tick` (146) only for an occupied region.
- **Wiring:** Grove Guide, welcome, menu and wayfinder cover Borea and the dungeon; the quest-4 trigger at `(25,101,0)` now points into the dungeon (progress and boss reward values kept). Totals: **69 functions, 89 JSON, 24 entities, 12 loot tables, 29 item textures, 73 lang keys, 85 objectives**, 1,462 command lines.

### v1.2 "Howling Sands" (release `orbis-v1.2`)
- Zone 2 Howling Sands (desert camp, Sands Wayfinder, Nara chain, Hakim 5 goods, Dune Wyrm boss); 3 mobs (Skitter/Brute/Nomad, caps 6/4/4); zone-2 sleep gate `o_z2`/`o_zp`, `grove/tick` 123 = 66 every-tick + 57 slow-gated, `sands/tick` 38 lines; 50 functions, 72 JSON, 19 entities, 10 loot tables, 22 item textures, 53 lang keys, 53 objectives, 106,230 bytes. Full reference: [docs/HOWLING_SANDS.md](docs/HOWLING_SANDS.md).

### v1.1 "Camp Life" (release `orbis-v1.1`)
- Tick 124 lines (70 every-tick, 54 slow-gated); caps 6 scouts, 3 brutes, 6 wild beasts, 4 adds; 3 passive critters with coin + forage drops; repeatable Scout hunt; shop +5 goods; Grove Guide book.

### v1.0.0 (release `orbis-v1`)
- Camp hub, Elder quest, shop, Scout, Varthen boss, Trork Scout/Brute, Kweebec Guard, Wild Beast, 3 skills, Combat/Mining levels, Ember Vein, named weapons, token forge.

## 1. What is in v1.3

Zone 1 Emerald Grove (camp, Elder quest, Varthen, shop, Scout hunt, 7 critters, 3 skills, Ember Vein, Grove Guide) · **zone 2 Howling Sands** (Wayfinder, Nara chain, Hakim, Dune Wyrm) · **zone 3 Borea** (snow/packed-ice highland camp, Yrsa 3-step chain → Frost Key, Skadi 5 goods, Frost Leaper / Ice Warden / Snow Strider, Frost Rend) · **Sunken Hall 5-room dungeon rework** (2 side chests, key room, key-locked arena door, 3 waves, Varthen, final chest first-clear + repeat, cleared on leave/death). References: [docs/HOWLING_SANDS.md](docs/HOWLING_SANDS.md) · [docs/FROSTVAULT.md](docs/FROSTVAULT.md).

## 2. Import on the iPad (Nirab)

1. **Download** `OrbisGrove.mcaddon` in Safari (lands in **Files → Downloads**). Updating from v1/v1.1/v1.2? Import v1.3.0 the same way (same UUIDs, replaces the pack); make sure **1.3.0** is active for both packs. Progress is kept.
2. **Files** → tap `OrbisGrove.mcaddon` → **Share → Copy to Minecraft** (or tap → Minecraft). Wait for *Successfully imported*.
3. **New world (recommended):** Cheats **ON**; all Experiments **OFF**; activate the RP and BP; create.
4. Chat: `/function grove/start` or **[Begin Adventure]**. Existing world: run `/function grove/start` once — camp rebuilt, new content and objectives added, progress kept.

> `/function grove/start` clears `x -48..49, z -16..16, y 100..114` (zone 1) and `x 52..126, z -18..18, y 100..114` (zone 2), then builds (v1.3 also clears/rebuilds Borea `x -24..24, z -74..-32, y 100..110` and the 5 hall rooms). It sets `doMobSpawning false`, `keepInventory true`, `sendCommandFeedback false`, `doWeatherCycle false`, difficulty `normal`, time `day`, weather `clear`, spawn `0 101 7`. With cheats off, commands and buttons do nothing.

## 3. Start the quest and first checks

1. `/function grove/start` / **[Begin Adventure]**: you stand on the plaza facing the campfire; actionbar shows coins / Combat / Mining and your task. **Starter kit (new players):** Orbis Blade (diamond sword, Unbreaking III), stone pickaxe, 4 bread, **Grove Guide** book, 20 coins, levels 1/1, **Orbis Slash**, hunt 0/0.
2. **Elder** `(-5,-5)` → **[Talk to Elder]** → **[Accept: Slay the Trork Scouts]**.
3. **Wildlife:** Grove Rabbits `(7,7) (-7,7) (-12,5)` → +1 coin + drops; Fowl `(4,6) (-5,4)`; Skinks `(-18,4) (-19,-5)`.
4. **Scout hunt:** `(0,101,-9)` → **[Talk to Scout]** → **[Accept: Hunt 3 Wild Beasts]** → kill 3 → **[Turn in hunt: 25 coins + 3 Combat XP]**.
5. **Zone 2:** grove gate `(-12,101,-3)` → **Sands Wayfinder** → **[Travel: Howling Sands]**, or `/function grove/travel/sands`.
6. **Zone 3:** Wayfinder → **[Travel: Borea]** or `/function grove/travel/borea`; Yrsa `(-4,-40)` → **[Accept: Clear the Frost Highlands]**; Skadi `(4,-40)` → shop.
7. **Dungeon:** Sunken Hall `(25,101,0)` → room packs; kill the key-room guardians for the **Frost Key**; `/function grove/dungeon/door`; 3 waves → Varthen → final chest.
8. On device: buttons respond; new names show; mobs render; hunt and zone HUDs work; `grove/skills/slash` hurts a Trork Scout.

## 4. How to play

- **Prompts:** near an NPC (radius 3, every 8 s) or in the grove / Sunken Hall you get buttons + typed command. Everything also works as `/function` (section 9).
- **HUD:** coins, Combat, Mining, task. Zone 1: actionbar every 10 ticks (skipped for `o_z2=1,o_z3=1,o_dg=1`). Zone 2 `grove/sands/tick`, zone 3 `grove/borea/tick` and the dungeon `grove/dungeon/tick` write their own line only for players inside (`o_z2=1` / `o_z3=1` / `o_dg=1`) with `o_hunt=0`; the dungeon line carries `[Wave n/3]` while a wave is active. Hunt line wins while `o_hunt=1`; the Varthen banner skips `o_z3=1,o_dg=1`; lines never overlap.
- **Grove Guide:** named `book` (free spare at shop); read with `/function grove/guide` (no book pages from commands on 1.18.12).
- **Survival:** `keepInventory` on; `barrier` above fences/rails; lost zone-1 players (over 72 blocks from camp) teleport back (`o_z2=1` and `o_z3=1` players are exempt).

### Main quest (`o_quest`)

| Step | HUD task | Advances when | Reward |
| --- | --- | --- | --- |
| 1 | Speak with Elder Kweebec | talk → **[Accept]** | quest 2 |
| 2 | Slay all 5 Trork Scouts | 5 grove scouts dead | +30 coins, quest 3 |
| 3 | Collect 8 Ember Shards | Scout +1, Brute +2 per kill | at 8+: +30 coins, +2 tokens, quest 4 |
| 4 | Enter the Sunken Hall | trigger `(25,101,0)` r4 | dungeon hint, quest 5 |
| 5 | Clear the side rooms and key room, open the arena door with the Frost Key, beat 3 waves, defeat Varthen | Varthen dies (dungeon tick) | +120 coins, +3 tokens, **Warden's Edge** (netherite sword, Unbreaking III + Sharpness II), +3 Combat XP, +1 Warden's Heart, quest 6, final chest |
| 6 | Grove saved | — | `grove/restock`; `grove/reset` + `grove/start` replays |

Combat XP: Scout +1, Brute +2, Varthen +3, hunt +3; 5 XP = +1 level. Early kills count. `grove/start` reseals the dungeon door and removes live dungeon mobs; key/chest flags are kept, so a keyed player can re-open the door and the waves restart.

### Scout hunt and wildlife (zone 1)

Scout hunt: `(0,101,-9)` → **[Accept: Hunt 3 Wild Beasts]** → 3 kills → turn in for +25 coins +3 Combat XP (repeatable). Wildlife: 3 Grove Rabbits, 2 Meadow Fowl, 2 Sunscale Skinks (passive, +1 coin per kill and drops). Full text: [docs/HOWLING_SANDS.md](docs/HOWLING_SANDS.md).

### Zone 2 - Howling Sands (v1.2)

**Sands Wayfinder** at the grove gate `(-12,101,-3)` → **[Travel: Howling Sands]** (`/function grove/travel/sands`, lands `(66,101,0)`); return with `/function grove/travel/camp`. Desert camp `x 58..76, z −10..10` with **Sandsage Nara** (3-step chain: 5 Sand Skitters → 8 Sun Shards → Sun Key) and **Dune Trader Hakim** (5 goods, prices above zone 1); wastes and Sun Gate / Dune Wyrm arena `x 108..124`. Zone 2 sleeps unless a player is inside it. **Full zone-2 reference (map, chain table, Wyrm boss, Hakim table, sleep gate): [docs/HOWLING_SANDS.md](docs/HOWLING_SANDS.md).**

## 5. Zone 1 map (floor y=100, walk y=101)

| Area | Coordinates | Details |
| --- | --- | --- |
| Camp hub | x −14..14, z −14..14 | Grass, cobble path, plaza, spawn `0 101 7`, campfire `0 100 2`. Elder `(-5,-5)`, Deserter `(5,-4)`, Scout `(0,-9)`, Ember Vein `(-10,9)`; rabbits `(-7,7) (7,7) (-12,5)`, fowl `(4,6) (-5,4)` |
| Emerald Grove | x −46..−14, z −14..14 | Spruce trees, lights. 5 Scouts `(-21,-6) (-22,5) (-29,-8) (-30,7) (-39,0)`; 2 Brutes `(-43,-3) (-35,3)`; 2 Beasts `(-38,-8) (-37,8)`; 2 Guards `(-27,-3) (-27,3)`; 2 Skinks `(-18,4) (-19,-5)` |
| Bridge | x 15..19, z −2..2 | Stonebrick walkway, fence rails + barriers at z = ±2 |
| Sunken Hall | x 20..48, z −14..14, roof y=107 | **5 rooms**: entrance `x 20..25, z −3..3`; side rooms `z −13..−5` / `5..13` (chest `(22,±11)`); key room `x 27..29`; arena door wall `x=30`; arena `x 31..47`, pillars `(34,±9) (46,±9)`, Varthen `(40,101,0)`, final chest `(44,101,0)` |

Prompts: NPC r3; grove enter r16 from `(-30,101,0)` / leave r18; Hall enter r19 from `(34,101,0)` / leave r21. Ember Vein: `/function grove/mine` near `(-10,101,9)`.

**Borea (v1.3, zone 3):** `x −24..24, z −74..−32, y 100..110`; packed-ice road `x −1..1`; camp plaza `x −8..8, z −42..−34`; Yrsa `(-4,101,-40)`, Skadi `(4,101,-40)`; travel lands `(0,101,-36)`. Full map: [docs/FROSTVAULT.md](docs/FROSTVAULT.md).

## 6. Mobs, NPCs and loot

All ids are `orbis:<name>`. Speeds are movement values; hostile mobs target players within 14.

| Entity | HP | Atk | Speed | Notes | Loot |
| --- | --- | --- | --- | --- | --- |
| `elder` / `trork_deserter` / `kweebec_scout` | 100 | — | — | NPCs: quest, shop+forge, hunt; invulnerable | — |
| `trork_scout` / `trork_brute` | 20 / 40 | 2 / 4 | 0.33 / 0.20 | Hostile; brute has knockback resistance 0.6 | Coin 1–2 / 2–4, Shard 1 / 2 |
| `wild_beast` / `kweebec_guard` | 14 / 30 | 2 / 4 | 0.35 / 0.28 | Beast hostile; Guard neutral (fights back only) | Coin 1 / — |
| `varthen` Varthen, Grove Warden | 180 | 4 | 0.25 | Boss: quake every 7 s (Instant Damage I in 5 blocks, warning); 2 Scout adds every 14 s (max 4) | Warden's Heart 1, Coin 8–12, Shard 3, Golden Apple 1 |
| `grove_rabbit` / `meadow_fowl` / `sunscale_skink` | 4/4/5 | — | 0.28/0.22/0.30 | Passive critters (section 4) | section 4 |
| `sands_wayfinder` / `sandsage_nara` / `dune_trader` | 100 | — | — | New zone-2 NPCs: guide, quest giver, trader; invulnerable | — |
| `sand_skitter` (new) | 12 | 2 (arrow) | 0.42 | **Fast ranged**: `shooter` (`minecraft:arrow`) + `ranged_attack` (r 12, min 3, 2 s); cap 6 | Sun Shard 1–2, Coin 1–2 |
| `dune_brute` (new) | 60 | 5 | 0.18 | **Heavy armored**, knockback resistance 0.8; cap 4 | Sun Shard 2, Coin 2–4 |
| `dune_nomad` (new) | 40 | 4 | 0.26 | **Neutral**: no target behaviour, fights back; barter; cap 4 | — |
| `sand_wyrm` Dune Wyrm (new) | 240 | 5 | 0.22 | **Boss** (`boss,monster`): knockback resistance 1.0; ground slam every 28 slow ticks (Instant Damage I in 5 blocks, warning); 2 Skitter adds; banner + titles | Wyrm Scale 2–3, Sun Shard 4–6, Coin 10–16, Golden Apple 1 |
| `frostsage_yrsa` / `frost_trader` (new) | 100 | — | — | Zone-3 NPCs: quest giver, trader; invulnerable | — |
| `frost_leaper` (new) | 24 | 3 | 0.46 | **Fast leaping frost mob**, hostile; cap 6 | Snowball 1–2, gold nugget 1–3 |
| `ice_warden` (new) | 70 | 6 | 0.16 | **Shielded brute**: knockback resistance 0.9, Resistance III shield until shattered by Frost Rend; cap 4 | Snowball 2–3, gold nugget 3–5 |
| `snow_strider` (new) | 45 | 4 | 0.28 | **Neutral** ice creature, fights back only; barter; cap 4 | — |
| `core` | 100 | — | — | Invisible marker `(0,101,5)` holding counts + boss state | — |

**Caps, zone 1 (slow block, `kill @e[...,c=1]` = nearest to core):** Scouts 6 (`o_cs=7..`), Brutes 3 (`o_cb=4..`), Wild Beasts 6 (`o_wb=7..`), adds 4 (`o_adds`), one boss (`o_bact`). Hunt accept only when `o_wb` ≤ 3; `grove/restock` only when `o_cs` ≤ 4 / `o_cb` ≤ 2.

**Caps, zone 2 (only while awake):** Skitters 6, Brutes 4, Nomads 4, one Wyrm; one over-cap mob is killed per slow tick, capped kills pay no shards, and Nara sends skitters only when `o_zks` ≤ 2. Details: [docs/HOWLING_SANDS.md](docs/HOWLING_SANDS.md).

**Caps, zone 3 (only while awake):** Leapers 6 (`o_zfl=7..`), Wardens 4 (`o_ziw=5..`), Striders 4 (`o_zss=5..`). **Caps, dungeon (only while awake):** arena adds 4 leapers + 3 wardens (`o_dl=5..` / `o_di=4..`), whole hall 10 leapers + 6 wardens (`o_dpl=11..` / `o_dpi=7..`), one Varthen, scout adds 4 (`o_adds`). One cull per over-cap slow tick.

**Loot display names (item ids):** full list in [docs/HOWLING_SANDS.md](docs/HOWLING_SANDS.md) (zone 1/2) and [docs/FROSTVAULT.md](docs/FROSTVAULT.md) (zone 3: Frost Mote `snowball`, Frost Key `iron_nugget`, Rimecleaver `netherite_axe`, Frostguard Leggings `iron_leggings`, Frostberry Tonic `sweet_berries`, Frostlight Lantern Kit `lantern` + `torch`, Heartstone `emerald`). Quest/coin/XP credit is by scoreboard on death; drops are extras. Boss display: no boss bar on 1.18.12; both bosses use an actionbar `[BOSS] ...` banner + spawn title (the Wyrm banner runs only while `o_zp=1`; Varthen's banner and `[Wave n/3]` only while `o_dgp=1`; both skip the hunt line).

## 7. Economy, shops, items

### Trork Deserter (`/function grove/npc/shop`, coins)

Orbis Blade 80 (`diamond_sword`, Unbreaking III), Groveborn Blade 120 (`iron_sword`, Unbreaking III + Sharpness I), Trork Club 60 (`iron_axe`, Unbreaking III, unlocks Trork Slam), Kweebec Charm 80 (`golden_sword`, Unbreaking III, unlocks Nature's Boon), Golden Apple 15, Cooked Beef ×4 8, Grove Stew 20 (`mushroom_stew` + Instant Health II + Regeneration 4 s), Swiftroot Bite 15 (`cookie` ×2 + Speed II 30 s), Campfire Kit 25 (`campfire` + 2 beef), Grove Guide free (spare `book`). Tokens: Temper Orbis Blade 2 (`diamond_sword`, Unbreaking III + Sharpness II), Forge Warden's Edge 4 (`netherite_sword`, Unbreaking III + Sharpness II).

**Dune Trader Hakim** (zone 2, 5 goods above zone-1 prices: Sandreaver 240, Sunstring Bow 150 + 32 arrows, Dunehide Chestguard 140, Duneberry Tonic 35, Wyrmfang 3 Wyrm Scales + 100 coins) — item table, refusals and scratch flag: [docs/HOWLING_SANDS.md](docs/HOWLING_SANDS.md).

### Frost Trader Skadi (`/function grove/borea/npc/skadi`, zone 3, prices above zone 2)

| Item | Price | What you get |
| --- | --- | --- |
| **Rimecleaver** (tier-4 blade) | 320 coins | `netherite_axe` (Unbreaking III + Sharpness III), main hand; unlocks **Frost Rend** |
| **Frostguard Leggings** (legs armor) | 180 coins | `iron_leggings` in `slot.armor.legs`; main hand kept |
| **Frostberry Tonic** (frost consumable) | 45 coins | `sweet_berries` + Regeneration II 8 s + Resistance 30 s at purchase |
| **Frostlight Lantern Kit** (dungeon light) | 60 coins | `lantern` ×4 + `torch` ×16 |
| **Heartstone** (boss-drop item) | 2 Warden's Hearts + 150 coins | `emerald` ×1; scratch flag `o_wkc` |

Prices above zone 2: 320 > 240, 180 > 140, 45 > 35, 60 > 25/20. Refusals print `Not enough coins` / `Not enough Warden's Hearts` and change nothing.

### Coins and tokens

- Start **20**; quest 2→3 **+30**; 3→4 **+30, +2 tokens**; Varthen **+120, +3 tokens**; Ember Vein (`grove/mine`, `-10,101,9`) **+2 coins, +1 Mining XP**, 1.5 s cd; wildlife **+1/kill** (up to +7 per start); Scout hunt **+25/turn-in**.
- **Zone 2:** Nara step 1 **+40**, step 2 **+60**, Wyrm first kill **+150, +3 tokens**, repeat **+60**; Nomad barter **+25** per 3 Sun Shards. Zone-2 adds 250 coins + 3 tokens on first clear, 60 per repeat kill.
- **Zone 3 + dungeon (v1.3):** Yrsa step 1 **+45**, step 2 **+70**; side chests **+25** each (once per player); Varthen **+120, +3 tokens**; final chest first clear **+100, +2 tokens**, repeat **+35**; Snow Strider barter **+40** per 3 Frost Motes.
- 5 tokens per zone-1 playthrough → one temper or one forge. Scoreboard values drive everything; drops are bonus items.

### Skills and levels

- **Orbis Slash** (`grove/skills/slash`, starter): Instant Damage II to `family=monster` within 6 blocks, cd 140 ticks.
- **Trork Slam** (`grove/skills/slam`, Trork Club): Instant Damage III in 5 blocks + Resistance 4 s, cd 240 ticks.
- **Nature's Boon** (`grove/skills/boon`, Kweebec Charm): Instant Health II, Regeneration II 6 s, Absorption II 12 s, cd 400 ticks.
- **Frost Rend** (`grove/skills/rend`, Rimecleaver): Instant Damage II to ice wardens within 6 blocks + shatters their Resistance shield (`orbis_shbroken`), cd 200 ticks.
- Only `family=monster` is hit (Trork, Wild Beasts, Varthen, Skitter, Brute, Wyrm); Guards, Nomads, NPCs and critters are never hurt.
- **Combat** (`o_combat`, `o_cxp`): Scout +1, Brute +2, Varthen +3, hunt +3, Nara step 1 +3 / step 2 +4, Wyrm +5 first / +2 repeat; Yrsa step 1 +3 / step 2 +4, side chests +1 each, Varthen +3, final chest +2 first / +1 repeat; 5 XP → +1 level. **Mining** (`o_mining`, `o_mxp`): Ember Vein +1; 4 XP → +1 level.

## 8. World settings / side effects of `/function grove/start`

- `sendCommandFeedback false`, `doMobSpawning false`, `keepInventory true`, `doWeatherCycle false`; `difficulty normal`, `time set day`, `weather clear`, `setworldspawn 0 101 7`.
- **85 dummy objectives:** the 53 v1.2 names unchanged (`o_on o_quest o_coins o_tokens o_shards o_combat o_cxp o_mining o_mxp o_cdslash o_cdslam o_cdboon o_cdmine o_hud o_prompt o_seen o_cs o_cb o_cboss o_ps o_pb o_ds o_db o_breq o_bact o_adds o_addcd o_slow o_aoecd o_hk o_hunt o_wb o_pw o_dw o_cc o_pc o_dc`) + `o_zq o_zsh o_zfw o_z2 o_zws o_zwc o_zkc o_ws o_zp o_zks o_zb o_zn o_zds o_zps o_zw o_zwst o_dq` + v1.3: `o_z3q o_fm o_fkey o_z3 o_z3c o_wh o_cdrend o_wkc o_dgc o_dg o_dfc o_dc1 o_dc2 o_dwk o_z3p o_zfl o_zfp o_zfd o_ziw o_zss o_dgp o_door o_dwv o_dgact o_dl o_di o_dpl o_dpi o_dk o_p1 o_p2`. None renamed or removed.
- Clears/rebuilds zone 1 (4 fills + 5-room hall walls/chests/glowstone), zone 2 (2 fills) and Borea (2 fills), kills `family=orbis`, summons 1 core, 8 NPCs, 5 Scouts, 2 Brutes, 2 Beasts, 2 Guards, 7 critters, 5 Skitters, 2 Dune Brutes, 2 Nomads, 5 Frost Leapers, 2 Ice Wardens, 2 Snow Striders (no Wyrm, no Varthen); sets core scores (`o_z3p 0 o_zfl 5 o_zfp 5 o_ziw 2 o_zss 2 o_dgp 0 o_door 0 o_dwv 0 o_dgact 0 o_p1 0 o_p2 0`).
- Existing worlds: **all scores kept**; missing zone-2 and zone-3/dungeon scores created as 0 for started players; new players get the kit (started players are not overwritten). Entities rebuild: reseals the Sun Gate and the arena door, removes a live Wyrm/Varthen and respawns the room packs. `tick.json` lists only `grove/tick`.

## 9. Full command list (69 functions, all under `/function`)

Full table (zone 1, zone 2, zone 3 and dungeon): [docs/FROSTVAULT.md](docs/FROSTVAULT.md) (section 6). Every command is also listed in the in-game Field Guide (`/function grove/guide`).

## 10. 1.18.12 compatibility notes

- **No `hasitem`** (1.18.30+): no inventory detection. Weapons go to main hand; consumables give item + effect at purchase; drops are extras while coins drive the shop.
- **No boss bar**: actionbar banner + spawn title for both bosses. **Only `dummy` objectives**: invisible `orbis:core` counts live mobs every 4 ticks; decreases become shards, Combat XP, hunt progress, critter coins, Sun Shard credit or boss defeat.
- **Old execute only**; **no custom items/blocks** → vanilla renames in `en_US.lang` + RP texture overrides + enchant glint + function effects.
- **Nested `/function` (v1.3):** `grove/tick` → `grove/gates` (one line, slow-gated by `o_slow=4` on the core) → `grove/sands/tick` (`o_zp=1`) / `grove/borea/tick` (`o_z3p=1`) / `grove/dungeon/tick` (`o_dgp=1`); each zone tick may only call its own subtree (`grove/sands/tick` → `grove/sands/gate`). Validator rejects all other nested calls and checks gate tokens.
- **Ranged mob:** Sand Skitter = `minecraft:shooter` (`minecraft:arrow`) + `minecraft:behavior.ranged_attack` + target behaviour; validator checks `attack_radius_min < attack_radius`. Bow = vanilla `bow` + enchants; arrows are items.
- **Buttons** = `tellraw` `clickEvent` `run_command` + typed command in gray. **No book pages** from commands → named book + `/function grove/guide`.
- **Order rule:** state changes are written last (every line re-checks its selector; wake sets `o_bact 1` then `o_dwv 4` under its own selector, boss defeat sets `o_dwv 5`/`o_adds 0` before `o_bact 0`). **v1.3 blocks/items:** `snow`, `snow_layer`, `packed_ice`, `ice`, `chest`; `snowball`, `iron_nugget`, `netherite_axe`, `iron_leggings`, `sweet_berries`, `lantern`, `torch`, `emerald`; `slot.armor.legs`; hostile entities carry `minecraft:attack`. **Era JSON:** entities `format_version 1.16.0`, empty `component_groups`/`events`, no NBT in `/summon`.

## 11. Performance audit and validation

### Performance (v1.3 vs v1.2 vs v1.1 vs v1)

`tick.json` runs one function, `grove/tick`, every game tick.

| Measure | v1 | v1.1 | v1.2 | v1.3 |
| --- | --- | --- | --- | --- |
| Command lines in `grove/tick` (budget 124) | 124 | 124 | 123 | **85** |
| Every-tick lines (budget 66 = v1.2) | 81 | 70 | 66 | **51** |
| Slow-block lines (`o_slow=4`, act 1 of 4 ticks) | 43 | 54 | 57 | **34** |
| Zone work per tick with no player in any zone | — | — | 0 zone-2 lines | **0 zone-2 / zone-3 / dungeon lines** |
| Zone ticks (1 of 4 ticks, only when their own core flag is 1) | — | — | `sands/tick` 38 | `gates` 22 · `sands/tick` 38 · `borea/tick` 20 · `dungeon/tick` 146 |

- **Sleep gates:** one slow-gated line calls `grove/gates` (22 lines). It sets `o_z2`/`o_zp` (r38 around `86,101,0`), `o_z3`/`o_z3p` (r34 around `0,101,-52`) and `o_dg`/`o_dgp` (r22 around `34,101,0`) from separate checks, then calls each zone tick only when its own core flag is 1. Zone 2, zone 3 and the dungeon never wake each other; the dungeon tick only runs while a player is inside the hall.
- **Validator budgets:** `TICK_LINE_BUDGET = 124`, `TICK_EVERY_TICK_BUDGET = 66`, `tick.json == ["grove/tick"]`, one `grove/gates` call, exact gate lines, each call flag-gated only by its own flag, `o_z2/o_z3/o_dg` only from position checks, no `o_slow` in zone ticks, nested `function` only in the allowed five functions.

### Static validation (`python3 mcpe-hytale/tools/build_orbis.py` → VALIDATION PASSED)

- **89 JSON files**: manifests `format_version 2`, `min_engine_version [1,18,0]`, version `[1,3,0]`, only `data`/`resources` modules, 4 unique UUIDs, BP → RP dependency; no `experimental_`, `hasitem`, `bossbar`, `@minecraft/server`, scripts or custom blocks/items.
- **69 functions / 1,462 command lines**: old-style `execute` only; whitelisted commands, selectors (85 objectives), blocks (1.18.11 ids + data incl. `snow`, `snow_layer`, `packed_ice`, `ice`, `chest`), fill ≤ 32,768, sounds/particles/effects/enchants/items/slots (incl. `slot.armor.legs`); rawtext JSON; clickEvent targets; tick budget + gate checks.
- **BP ↔ RP**: 24 BP entities, 24 client entities, 24 geometries, 2 animations, 1 render controller, 12 loot tables, 24 entity textures + 29 item textures, 2 icons, 73 lang keys. Frost Leaper = fast hostile (movement ≥ 0.4), Ice Warden = shielded brute (`monster`, HP ≥ 60, knockback resistance ≥ 0.8, melee attack), Snow Strider = neutral; zone-2 checks unchanged.
- **Zip**: 214 entries, 142,950 bytes, CRC passes, SHA-256 `ec70e3291d2817280387d393c84a784fdec7672be15cca95dc69f57c46e5bccd`.

### Headless simulation (`python3 mcpe-hytale/tools/sim_orbis.py` → SIMULATION PASSED)

**22 simulated worlds, 0 failed checks** (Python model, not Minecraft). v1.3 adds `sim_frost.py` (6 worlds: gates/sleep, Yrsa chain, Borea mobs/caps, Skadi, dungeon key/refusal/waves/chest, dungeon caps), models non-player `effect`s, `setblock`, `slot.armor.legs` and a `slow()` tick helper; the dungeon segments of the v1.1 and v1.0 scenarios now use the key + waves flow (boss reward values unchanged). Full check list: [docs/FROSTVAULT.md](docs/FROSTVAULT.md) (section 7).

## 12. What is NOT validated (cannot run MCPE here)

**Nothing here has been run inside Minecraft** (no Bedrock runtime here). Untested in game: importing v1.3.0 over a v1/v1.1/v1.2 world; Borea terrain fills (snow, `snow_layer`, packed ice, ice) and the 5-room hall rebuild on the iPad; the 5 new models/AI (Frost Leaper speed, Ice Warden shield + `resistance` refresh + `orbis_shbroken`, Snow Strider neutrality, Yrsa/Skadi) and 7 new item ids/texture paths/`en_US.lang` names; `slot.armor.legs`; Frost Rend on tagged wardens; `grove/gates` nested calls and leave cleanup on real disconnect/death; key-room drop and shared key; arena door fill; wave pacing and `[Wave n/3]` HUD vs quest/hunt lines; Varthen AoE/add timings; final chest `setblock`/claim/re-arm; Borea/dungeon HUD timing; sounds, particles and FPS on the 2 GB iPad.

Check first on device: (1) import shows 1.3.0 and `/function grove/start` runs cleanly on a v1.2 world with progress kept; (2) Wayfinder → Borea lands at `(0,101,-36)` and the camp renders; (3) Yrsa chain → Frost Key and Skadi's five goods show names/effects; (4) Sunken Hall: keys drop, door refuses then opens, 3 waves → Varthen → final chest pays once then repeats smaller; (5) leaving the hall clears mobs, and lag with nobody inside any zone.

## 13. Repo layout, rebuild and release

```
mcpe-hytale/
  README.md, RELEASE_NOTES.md                  docs + GitHub release body
  docs/FROSTVAULT.md · docs/HOWLING_SANDS.md   detailed v1.3 / v1.2 reference (maps, tables, commands)
  assets/ (29 item PNGs + icon), dist/OrbisGrove.mcaddon   build outputs, not committed
  tools/  orbis_art.py · orbis_models.py · orbis_defs.py · orbis_funcs.py · orbis_funcs_world.py
          orbis_funcs_b.py · orbis_funcs_sands.py · orbis_funcs_frost.py · build_orbis.py
          validate_orbis.py + validate_orbis_b.py   validator + tick/zone gate budget checks
          sim_core.py · sim_orbis.py · sim_scenarios.py · sim_camp.py · sim_sands.py · sim_frost.py (22 worlds)
.github/workflows/orbis-grove.yml   workflow_dispatch only (inputs: tag, title): build, validate,
                                    simulate, create/update that release (--latest=false), upload asset
```

- **Rebuild:** `python3 mcpe-hytale/tools/build_orbis.py`, then `python3 mcpe-hytale/tools/sim_orbis.py` (stdlib only). Release: commit `mcpe-hytale/` to `main`, run workflow **"Orbis Grove addon release"** with `tag` + `title` (builds, validates, simulates, creates/updates that release with `--latest=false` and `RELEASE_NOTES.md`, uploads the asset; commits use `[skip ci]`). The Swift wrapper, `ios.yml` and other releases stay untouched.
- **Art:** all original code-generated pixel art (`orbis_art.py` + `orbis_models.py`); v1.3 adds 7 item icons (Frost Mote, Frost Key, Rimecleaver, Frostguard Leggings, Frostberry Tonic, Frostlight Lantern, Heartstone) and 5 entity textures (Frostsage Yrsa, Frost Trader Skadi, Frost Leaper, Ice Warden, Snow Strider). No ripped or copyrighted assets.
