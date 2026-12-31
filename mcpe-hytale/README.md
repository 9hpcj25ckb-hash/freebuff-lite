# Orbis Grove v1.2 "Howling Sands" — Emerald Grove + Howling Sands (Minecraft Bedrock 1.18.12)

An original, Hytale-inspired addon for **Minecraft Bedrock / MCPE 1.18.12**, built for Nirab's iPad (6th gen, 2 GB RAM). Pure-JSON BP + RP: no JavaScript, no `@minecraft/server`, no experiments, no custom blocks or items.

- **Download (v1.2):** https://github.com/9hpcj25ckb-hash/freebuff-lite/releases/download/orbis-v1.2/OrbisGrove.mcaddon
- **Release page:** https://github.com/9hpcj25ckb-hash/freebuff-lite/releases/tag/orbis-v1.2
- **File:** `OrbisGrove.mcaddon` — **106,230 bytes**, 166 files (`OrbisGrove_BP/` + `OrbisGrove_RP/`), pack version **1.2.0**, `min_engine_version [1,18,0]`, manifests `format_version 2`
- **SHA-256:** `013da658134a12e41381db765ec9e8410698f4b2485c482c45950b0bbb69741f`
- **Previous releases:** `orbis-v1.1` "Camp Life" (https://github.com/9hpcj25ckb-hash/freebuff-lite/releases/tag/orbis-v1.1) · `orbis-v1` v1.0.0 (https://github.com/9hpcj25ckb-hash/freebuff-lite/releases/tag/orbis-v1)

The Freebuff Lite Swift wrapper, its workflow (`ios.yml`), and the `native-v3`, `native-v2`, `native-v1` and `latest` releases are not touched by this addon.

## Changelog

### v1.2 "Howling Sands" (release `orbis-v1.2`)
- **Zone 2: Howling Sands** — command-built desert east of the Grove with its own camp, sandstone waystones, **Sands Wayfinder** at the grove gate `(-12,101,-3)`, `/function grove/travel/sands` and `/function grove/travel/camp` shortcuts.
- **Sleep gate (hard rule kept):** `grove/tick` = **123 lines** (budget 124) = **66 every-tick** (v1.1: 70) + **57 slow-gated** (v1.1: 54). Zone 2 runs **zero** per-tick lines unless a started player is inside it: a slow-gated position check sets `o_z2=1` per player (x=86,y=101,z=0,r=38) and `o_zp=1` on the Grove Core; one line `execute @e[type=orbis:core,scores={o_slow=4,o_zp=1}] ~ ~ ~ function grove/sands/tick` calls the 38-line zone-2 slow tick. Nothing in `grove/sands/*` is in `tick.json`.
- **3 new mobs (original art, capped + culled):** **Sand Skitter** (fast ranged, `shooter` + `ranged_attack` arrows; cap 6), **Dune Brute** (heavy armored, 60 HP, knockback resistance; cap 4), **Dune Nomad** (neutral, never hunts, fights back; barter 3 Sun Shards → 25 coins; cap 4). Culls remove one over-cap mob per slow tick (`c=1`).
- **Camp + 2 NPCs:** **Sandsage Nara** (3-step chain: 5 Sand Skitters → 8 Sun Shards → Sun Key → Sun Gate) and **Dune Trader Hakim** (Sandreaver 240, Sunstring Bow + 32 arrows 150, Dunehide Chestguard 140, Duneberry Tonic 35, Wyrmfang 3 Wyrm Scales + 100 coins; prices above zone 1).
- **Boss: the Dune Wyrm** — Sun Gate trigger `(106,101,0)` opens the gate, summons the Wyrm `(116,101,0)` + 2 Skitter adds, title + `[BOSS]` actionbar banner, ground-slam AoE every 28 slow ticks (Instant Damage I in 5 blocks, warning first), defeat state, **one-time first-kill reward** (+150 coins, +3 tokens, +5 Combat XP, +2 Wyrm Scales + 1 item) and **repeatable weaker reward** (+60 coins, +2 Combat XP, +1 Wyrm Scale + 1 item). Nara re-arms the gate; restarting mid-fight pays nothing.
- **Items + loot:** 9 new named items (`prismarine_shard`, `prismarine_crystals`, `blaze_rod`, `diamond_axe`, `bow`, `arrow`, `iron_chestplate`, `honey_bottle`, `trident`), 22 item icons, 3 new loot tables.
- **Wiring:** Grove Guide, `grove/guide`, `grove/menu`, first-join welcome and camp prompt name zone 2 and how to reach it. Zone-2 HUD step hides while a hunt is active (no overlap); the Wyrm banner follows the same rule.
- Totals: **50 functions, 72 JSON, 19 entities, 10 loot tables, 22 item textures, 53 lang keys**, 961 command lines; tick 123 = 66 every tick + 57 slow-gated; zone-2 slow tick 38 lines.

### v1.1 "Camp Life" (release `orbis-v1.1`)
- Tick 124 lines (70 every-tick, 54 slow-gated); caps 6 scouts, 3 brutes, 6 wild beasts, 4 adds; 3 passive critters with coin + forage drops; repeatable Scout hunt; shop +5 goods; Grove Guide book.

### v1.0.0 (release `orbis-v1`)
- Camp hub, Elder quest, shop, Scout, Varthen boss, Trork Scout/Brute, Kweebec Guard, Wild Beast, 3 skills, Combat/Mining levels, Ember Vein, named weapons, token forge.

## 1. What is in v1.2

Zone 1 (Emerald Grove): camp hub with **Elder Kweebec** (5-step quest ending in **Varthen, Grove Warden**), **Trork Deserter** (12 goods, token forge), **Kweebec Scout** (repeatable hunt), 7 passive critters, 3 skills, Combat + Mining levels, Ember Vein, **Grove Guide** book + `/function grove/guide` + `grove/menu`; caps 6/3/6/4.

**Zone 2 (v1.2, Howling Sands):** command-built desert camp; **Sands Wayfinder** at the grove gate + `grove/travel/sands` / `grove/travel/camp`; **Sand Skitter, Dune Brute, Dune Nomad** (caps 6/4/4); **Sandsage Nara** (3-step chain) + **Dune Trader Hakim** (5 goods, prices above zone 1); **Dune Wyrm** boss (Sun Gate, AoE, first-kill + repeat rewards); 9 new items, 3 loot tables. Zone 2 sleeps unless a player is inside it.

## 2. Import on the iPad (Nirab)

1. **Download** `OrbisGrove.mcaddon` in Safari (lands in **Files → Downloads**). Updating from v1/v1.1? Import v1.2.0 the same way (same UUIDs, replaces the pack); make sure **1.2.0** is active for both packs. Progress is kept.
2. **Files** → tap `OrbisGrove.mcaddon` → **Share → Copy to Minecraft** (or tap → Minecraft). Wait for *Successfully imported*.
3. **New world (recommended):** Cheats **ON**; all Experiments **OFF**; activate the RP and BP; create.
4. Chat: `/function grove/start` or **[Begin Adventure]**. Existing world: run `/function grove/start` once — camp rebuilt, new content and objectives added, progress kept.

> `/function grove/start` clears `x -48..49, z -16..16, y 100..114` (zone 1) and `x 52..126, z -18..18, y 100..114` (zone 2), then builds. It sets `doMobSpawning false`, `keepInventory true`, `sendCommandFeedback false`, `doWeatherCycle false`, difficulty `normal`, time `day`, weather `clear`, spawn `0 101 7`. With cheats off, commands and buttons do nothing.

## 3. Start the quest and first checks

1. `/function grove/start` / **[Begin Adventure]**: you stand on the plaza facing the campfire; actionbar shows coins / Combat / Mining and your task. **Starter kit (new players):** Orbis Blade (diamond sword, Unbreaking III), stone pickaxe, 4 bread, **Grove Guide** book, 20 coins, levels 1/1, **Orbis Slash**, hunt 0/0.
2. **Elder** `(-5,-5)` → **[Talk to Elder]** → **[Accept: Slay the Trork Scouts]**.
3. **Wildlife:** Grove Rabbits `(7,7) (-7,7) (-12,5)` → +1 coin + drops; Fowl `(4,6) (-5,4)`; Skinks `(-18,4) (-19,-5)`.
4. **Scout hunt:** `(0,101,-9)` → **[Talk to Scout]** → **[Accept: Hunt 3 Wild Beasts]** → kill 3 → **[Turn in hunt: 25 coins + 3 Combat XP]**.
5. **Zone 2:** grove gate `(-12,101,-3)` → **Sands Wayfinder** → **[Travel: Howling Sands]**, or `/function grove/travel/sands`.
6. On device: buttons respond; new names show; mobs render; hunt and zone-2 HUD work; `grove/skills/slash` hurts a Trork Scout.

## 4. How to play

- **Prompts:** near an NPC (radius 3, every 8 s) or in the grove / Sunken Hall you get buttons + typed command. Everything also works as `/function` (section 9).
- **HUD:** coins, Combat, Mining, task. Zone 1: actionbar every 10 ticks (skipped for `o_z2=1`). Zone 2: `grove/sands/tick` writes the step for `o_z2=1,o_hunt=0`. Hunt line wins while `o_hunt=1`; boss banner wins near a boss; zone-2 HUD skips `o_hunt=1`, so lines never overlap.
- **Grove Guide:** named `book` (free spare at shop); read with `/function grove/guide` (no book pages from commands on 1.18.12).
- **Survival:** `keepInventory` on; `barrier` above fences/rails; lost zone-1 players (over 72 blocks from camp) teleport back (`o_z2=1` players are exempt).

### Main quest (`o_quest`)

| Step | HUD task | Advances when | Reward |
| --- | --- | --- | --- |
| 1 | Speak with Elder Kweebec | talk → **[Accept]** | quest 2 |
| 2 | Slay all 5 Trork Scouts | 5 grove scouts dead | +30 coins, quest 3 |
| 3 | Collect 8 Ember Shards | Scout +1, Brute +2 per kill | at 8+: +30 coins, +2 tokens, quest 4 |
| 4 | Enter the Sunken Hall | trigger `(25,101,0)` r4 | seal opens, Varthen summoned, quest 5 |
| 5 | Defeat Varthen | Varthen dies | +120 coins, +3 tokens, **Warden's Edge** (netherite sword, Unbreaking III + Sharpness II), +3 Combat XP, quest 6 |
| 6 | Grove saved | — | `grove/restock`; `grove/reset` + `grove/start` replays |

Combat XP: Scout +1, Brute +2, Varthen +3, hunt +3; 5 XP = +1 level. Early kills count. `grove/start` on step 5 reseals the gate and removes the boss; re-enter to resummon.

### Scout hunt (`o_hunt`, `o_hk`)

`grove/npc/scout` → **[Accept: Hunt 3 Wild Beasts]** (`scout_accept`): `o_hk 0`, `o_hunt 1`; if `o_wb` ≤ 3, 3 beasts appear at `(-36,-1) (-41,-6) (-33,5)` (cap 6). Each Wild Beast death adds +1 to `o_hk` (max 3); at 3/3 `scout_turnin` pays **+25 coins, +3 Combat XP** and clears `o_hunt`/`o_hk`. Repeat any time.

### Wildlife

Grove Rabbits `(-7,7) (7,7) (-12,5)` (HP 4; Cottontail Pelt 1 `leather`, Emerald Coin 1–2), Meadow Fowl `(4,6) (-5,4)` (HP 4; Grove Plume 1–2 `feather`, Speckled Egg 1 `egg`, Coin 1), Sunscale Skinks `(-18,4) (-19,-5)` (HP 5; Coin 2–3, Pelt 1). All passive (`family=critter,animal,mob`): they wander, never attack, and are never hit by `family=monster` skills. Each critter death pays +1 coin to every started player and drops Emerald Coins + forage. Only `grove/start` places them, so they cannot multiply.

### Zone 2 - Howling Sands (v1.2)

**How to get there:** **Sands Wayfinder** at the grove gate `(-12,101,-3)` (two sandstone pillars with glowstone) → **[Travel: Howling Sands]** (`/function grove/travel/sands`); same button in `grove/menu`, `grove/guide`, the welcome text and the camp prompt. Return with `/function grove/travel/camp` or **[Return to Camp]**. Travel only teleports; terrain and mobs are built by `/function grove/start`.

| Area | Coordinates | Details |
| --- | --- | --- |
| Grove gate | wayfinder `(-12,101,-3)` | Sandstone pillars `(-13,101..102,±2)` + glowstone |
| Sands camp | x 58..76, z −10..10 | Sand/sandstone floor, campfire, Nara's pavilion, Hakim's stall; spawn `66 101 0`; Nara `(64,101,-4)`, Hakim `(72,101,2)` |
| Wastes | x 82..106, z −14..14 | Sandstone road; 5 Skitters `(84,-8) (90,-3) (87,8) (96,11) (100,-11)`, 2 Brutes `(100,4) (102,-6)`, 2 Nomads `(80,-9) (82,9)` |
| Sun Gate + Arena | gate x=108, z −1..1; arena x 108..124 | Sealed gate; trigger `(106,101,0)` r5 at step 3; Wyrm `(116,101,0)`, adds `(119,101,±4)` |

**Scores:** player `o_zq` (0 none, 1 five skitters, 2 Sun Shards, 3 Sun Gate, 4 Wyrm / report, 5 done), `o_zsh` Sun Shards, `o_zfw` first-kill claimed, `o_z2` in zone 2, `o_zws` Wyrm defeated, `o_zwc` + `o_zkc` scratch, `o_ws` Wyrm Scales. Core: `o_zp` occupied, `o_zks` skitters, `o_zb` brutes, `o_zn` nomads, `o_zds` shard delta, `o_zps` previous skitters, `o_zw` Wyrm alive, `o_zwst` Wyrm state (0 none, 1 fight, 2 slain), `o_dq` zone-1 delta. `grove/start` creates missing ones as 0 and never resets old scores.

**Nara's 3-step chain:**

| Step | HUD (zone 2, no hunt) | Advances when | Reward |
| --- | --- | --- | --- |
| 0 | — | **[Accept: Cleanse the Howling Sands]** (`nara_accept`) | `o_zq` 1 |
| 1 | Slay the 5 Sand Skitters | all 5 wild skitters dead; turn in (`nara_step1`) | +40 coins, +3 Combat XP, `o_zq` 2 |
| 2 | Sun Shards n/8 | skitter kill on step 2 inside zone 2 → +1 shard (shared by step-2 players in zone 2); **[Ask Nara for more skitters]** sends 3 when ≤2 live; turn in 8 (`nara_step2`) | −8 shards, +60 coins, +4 Combat XP, **Sun Key** (`blaze_rod`), `o_zq` 3 |
| 3 | Open the Sun Gate | trigger `(106,101,0)` with `o_zq=3` (`grove/sands/gate`) | gate opens, Wyrm + 2 adds, `o_zq` 4 |
| 4 | Defeat the Dune Wyrm → report | Wyrm dies (`o_zwst` 1→2, `o_zws 2`) | claim at Nara (`nara_turnin`) |
| 5 | Howling Sands saved | **[Challenge the Wyrm again]** (`nara_rearm`) | re-arm `o_zq` 3 |

**Dune Wyrm boss:** 240 HP, 5 attack, knockback resistance 1.0. While alive: title `The Dune Wyrm awakens!` + actionbar `[BOSS] The Dune Wyrm ...`; every 28 slow ticks it slams the ground (warning + roar, then Instant Damage I within 5 blocks; `o_aoecd`). On death: title `Victory! The Dune Wyrm is slain!`, skitters within 22 blocks of `(116,101,0)` removed, quest-4 players get `o_zws=2`. Loot: 2–3 Wyrm Scales, 4–6 Sun Shards, 10–16 Emerald Coins, 1 Golden Apple; **Wyrm Scale** feeds Hakim's Wyrmfang.

**Wyrm rewards (`nara_turnin`, needs `o_zq=4,o_zws=2`):** first kill (`o_zfw=0`, one time per player, survives `grove/start`): **+150 coins, +3 tokens, +5 Combat XP, +2 Wyrm Scales** + 1 item. Repeat (`o_zfw=1`): **+60 coins, +2 Combat XP, +1 Wyrm Scale** + 1 item. Cannot repeat at step 5 or pay twice after restart; mid-fight `grove/start` removes the Wyrm without paying (Nara re-arms to step 3). `nara_rearm` works at step 5 or step 4 with no Wyrm alive.

**Dune Nomad barter:** within 6 blocks of a Nomad, `/function grove/sands/trade` → **[Barter: 3 Sun Shards -> 25 coins]** (`trade/shards`). Refused under 3 shards or with no Nomad near. Nomads are neutral: never hunt, fight back when hurt.

**Sleep gate:** `grove/tick` slow block has 4 gate lines: clear `o_z2` for started players; set `o_z2=1` for started players within r38 of `(86,101,0)`; clear `o_zp` on the core; set `o_zp=1` when any player has `o_z2=1`. One slow-gated line `execute @e[type=orbis:core,scores={o_slow=4,o_zp=1}] ~ ~ ~ function grove/sands/tick` then runs the 38-line zone-2 tick only when occupied. Outside zone 2 nothing in `grove/sands/*` runs (counts, caps, shard credit, Wyrm AoE/defeat, Sun Gate trigger, zone-2 HUD all sleep). `grove/sands/gate` is called only from inside `grove/sands/tick`; `tick.json` lists only `grove/tick`.

## 5. Zone 1 map (floor y=100, walk y=101)

| Area | Coordinates | Details |
| --- | --- | --- |
| Camp hub | x −14..14, z −14..14 | Grass, cobble path, plaza, spawn `0 101 7`, campfire `0 100 2`. Elder `(-5,-5)`, Deserter `(5,-4)`, Scout `(0,-9)`, Ember Vein `(-10,9)`; rabbits `(-7,7) (7,7) (-12,5)`, fowl `(4,6) (-5,4)` |
| Emerald Grove | x −46..−14, z −14..14 | Spruce trees, lights. 5 Scouts `(-21,-6) (-22,5) (-29,-8) (-30,7) (-39,0)`; 2 Brutes `(-43,-3) (-35,3)`; 2 Beasts `(-38,-8) (-37,8)`; 2 Guards `(-27,-3) (-27,3)`; 2 Skinks `(-18,4) (-19,-5)` |
| Bridge | x 15..19, z −2..2 | Stonebrick walkway, fence rails + barriers at z = ±2 |
| Sunken Hall | x 20..48, z −14..14, roof y=107 | Entrance x=20; trigger `(25,101,0)` r4; gate wall x=30; arena x 31..47, pillars `(34,±9) (46,±9)`; Varthen `(40,101,0)` |

Prompts: NPC r3; grove enter r16 from `(-30,101,0)` / leave r18; Hall enter r19 from `(34,101,0)` / leave r21. Ember Vein: `/function grove/mine` near `(-10,101,9)`.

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
| `core` | 100 | — | — | Invisible marker `(0,101,5)` holding counts + boss state | — |

**Caps, zone 1 (slow block, `kill @e[...,c=1]` = nearest to core):** Scouts 6 (`o_cs=7..`), Brutes 3 (`o_cb=4..`), Wild Beasts 6 (`o_wb=7..`), adds 4 (`o_adds`), one boss (`o_bact`). Hunt accept only when `o_wb` ≤ 3; `grove/restock` only when `o_cs` ≤ 4 / `o_cb` ≤ 2.

**Caps, zone 2 (only while awake, `kill @e[...,c=1]`):** Skitters 6 (`o_zks=7..`), Brutes 4 (`o_zb=5..`), Nomads 4 (`o_zn=5..`), one Wyrm (`o_zwst=0,o_zw=0`). Each over-cap slow tick kills one mob and lowers the count by 1 (no stale counts, capped kills pay no shards). Nara sends skitters only when `o_zks` ≤ 2. `grove/start` clears `family=orbis` and respawns base 5/2/2.

Loot names: Emerald Coin `gold_nugget`, Ember Shard `blaze_powder`, Warden's Heart `nether_star`, Cottontail Pelt `leather`, Grove Plume `feather`, Speckled Egg `egg`, Sun Shard `prismarine_shard`, Wyrm Scale `prismarine_crystals`, Sun Key `blaze_rod`, Sandreaver `diamond_axe`, Sunstring Bow `bow`, Sunstring Arrow `arrow`, Dunehide Chestguard `iron_chestplate`, Duneberry Tonic `honey_bottle`, Wyrmfang `trident`. Quest/coin/XP credit is by scoreboard on death; drops are extras. Boss display: no boss bar on 1.18.12, so both bosses use an actionbar `[BOSS] ...` banner + spawn title; the Wyrm banner runs from `grove/sands/tick` only while `o_zp=1` and is skipped while a hunt is active.

## 7. Economy, shops, items

### Trork Deserter (`/function grove/npc/shop`, coins)

Orbis Blade 80 (`diamond_sword`, Unbreaking III), Groveborn Blade 120 (`iron_sword`, Unbreaking III + Sharpness I), Trork Club 60 (`iron_axe`, Unbreaking III, unlocks Trork Slam), Kweebec Charm 80 (`golden_sword`, Unbreaking III, unlocks Nature's Boon), Golden Apple 15, Cooked Beef ×4 8, Grove Stew 20 (`mushroom_stew` + Instant Health II + Regeneration 4 s), Swiftroot Bite 15 (`cookie` ×2 + Speed II 30 s), Campfire Kit 25 (`campfire` + 2 beef), Grove Guide free (spare `book`). Tokens: Temper Orbis Blade 2 (`diamond_sword`, Unbreaking III + Sharpness II), Forge Warden's Edge 4 (`netherite_sword`, Unbreaking III + Sharpness II).

### Dune Trader Hakim (`/function grove/sands/npc/hakim`, zone 2, prices above zone 1)

| Item | Price | What you get |
| --- | --- | --- |
| **Sandreaver** (tier-3 blade) | 240 coins | `diamond_axe` (Unbreaking III + Sharpness II), main hand |
| **Sunstring Bow** (ranged tool) | 150 coins | `bow` (Unbreaking III + Power II + Infinity I), main hand + 32 `arrow` |
| **Dunehide Chestguard** (armor) | 140 coins | `iron_chestplate` in `slot.armor.chest`; main hand kept |
| **Duneberry Tonic** (consumable) | 35 coins | `honey_bottle` + Regeneration II 6 s + Fire Resistance 30 s at purchase |
| **Wyrmfang** (boss-drop upgrade) | 3 Wyrm Scales + 100 coins | `trident` (Unbreaking III + Sharpness II), main hand |

Weapons replace the main hand; consumables give item + effect at once. Purchases re-check `o_on=1` and the price; refusals print `Not enough coins` / `Not enough Wyrm Scales` and change nothing. Wyrmfang uses a scratch flag (`o_zwc`), so a stale flag can never buy it free. Above zone 1: 240 > 120, 150 > 80, 140 > 60, 35 > 25/20. Item ids and names: section 6.

### Coins and tokens

- Start **20**; quest 2→3 **+30**; 3→4 **+30, +2 tokens**; Varthen **+120, +3 tokens**; Ember Vein (`grove/mine`, `-10,101,9`) **+2 coins, +1 Mining XP**, 1.5 s cd; wildlife **+1/kill** (up to +7 per start); Scout hunt **+25/turn-in**.
- **Zone 2:** Nara step 1 **+40**, step 2 **+60**, Wyrm first kill **+150, +3 tokens**, repeat **+60**; Nomad barter **+25** per 3 Sun Shards. Zone-2 adds 250 coins + 3 tokens on first clear, 60 per repeat kill.
- 5 tokens per zone-1 playthrough → one temper or one forge. Scoreboard values drive everything; drops are bonus items.

### Skills and levels

- **Orbis Slash** (`grove/skills/slash`, starter): Instant Damage II to `family=monster` within 6 blocks, cd 140 ticks.
- **Trork Slam** (`grove/skills/slam`, Trork Club): Instant Damage III in 5 blocks + Resistance 4 s, cd 240 ticks.
- **Nature's Boon** (`grove/skills/boon`, Kweebec Charm): Instant Health II, Regeneration II 6 s, Absorption II 12 s, cd 400 ticks.
- Only `family=monster` is hit (Trork, Wild Beasts, Varthen, Skitter, Brute, Wyrm); Guards, Nomads, NPCs and critters are never hurt.
- **Combat** (`o_combat`, `o_cxp`): Scout +1, Brute +2, Varthen +3, hunt +3, Nara step 1 +3 / step 2 +4, Wyrm +5 first / +2 repeat; 5 XP → +1 level. **Mining** (`o_mining`, `o_mxp`): Ember Vein +1; 4 XP → +1 level.

## 8. World settings / side effects of `/function grove/start`

- `sendCommandFeedback false`, `doMobSpawning false`, `keepInventory true`, `doWeatherCycle false`; `difficulty normal`, `time set day`, `weather clear`, `setworldspawn 0 101 7`.
- **53 dummy objectives:** the 37 v1.1 names unchanged (`o_on o_quest o_coins o_tokens o_shards o_combat o_cxp o_mining o_mxp o_cdslash o_cdslam o_cdboon o_cdmine o_hud o_prompt o_seen o_cs o_cb o_cboss o_ps o_pb o_ds o_db o_breq o_bact o_adds o_addcd o_slow o_aoecd o_hk o_hunt o_wb o_pw o_dw o_cc o_pc o_dc`) + `o_zq o_zsh o_zfw o_z2 o_zws o_zwc o_zkc o_ws o_zp o_zks o_zb o_zn o_zds o_zps o_zw o_zwst o_dq`. None renamed or removed.
- Clears/rebuilds zone 1 (4 fills) and zone 2 (2 fills), kills `family=orbis`, then summons 1 core, 6 NPCs (Elder, Deserter, Scout, Wayfinder, Nara, Hakim), 5 Scouts, 2 Brutes, 2 Beasts, 2 Guards, 7 critters, 5 Skitters, 2 Dune Brutes, 2 Nomads (no Wyrm); sets core scores (`o_zks/o_zps 5`, `o_zb 2`, `o_zn 2`, `o_zw 0`, `o_zwst 0`, `o_zp 0`, `o_dq 0`).
- Existing worlds: **all scores kept**; missing zone-2 scores created as 0 for started players; new players get the kit (started players are not overwritten). Entities rebuild, so it reseals the Sun Gate and removes a live Wyrm. `tick.json` lists only `grove/tick`.

## 9. Full command list (50 functions, all under `/function`)

| Command | Who / cost | What it does |
| --- | --- | --- |
| `grove/start` | player | Builds zone 1 + zone 2, gamerules, clears `family=orbis`, summons everything, kit for new players, tp to camp. Keeps progress |
| `grove/tick` | `tick.json` | Welcome, timers, rescue, slow block (counts, caps, credit, hunt, critter coins, boss), quest 3→6, boss trigger/AoE, levels, HUD, prompts, zone tags, zone-2 gate |
| `grove/menu` / `guide` / `camp` / `skills` | player | Menu buttons / field guide / tp to camp / skill buttons |
| `grove/skills/slash` / `slam` / `boon` | tag + `o_on=1` | Skills, cd 140 / 240 / 400 ticks |
| `grove/mine` | near `(-10,101,9)` | +2 coins, +1 Mining XP, 30-tick cd; hint if far |
| `grove/npc/elder` / `elder_accept` | player | Elder dialogue; accept quest (`o_quest` 1 → 2, Slash tag) |
| `grove/npc/shop` | player | Zone-1 shop menu (12 buttons) |
| `grove/npc/scout` / `scout_accept` / `scout_turnin` | player | Scout dialogue; start hunt (`o_hunt 1`, `o_hk 0`, +3 beasts if `o_wb` ≤ 3); 3 kills → +25 coins, +3 Combat XP |
| `grove/shop/buy_*` | coins | `buy_blade` 80, `buy_groveblade` 120, `buy_club` 60 (Slam), `buy_charm` 80 (Boon), `buy_apple` 15, `buy_beef` 8, `buy_stew` 20, `buy_swiftroot` 15, `buy_campfire` 25, `buy_guide` free |
| `grove/shop/temper_blade` / `forge_edge` | 2 / 4 tokens | Tempered Orbis Blade / Warden's Edge |
| `grove/restock` / `reset` | player | Add 2 Scouts + 1 Brute if under cap / clear your scores + tags |
| `grove/sands/tick` | core, gated | Zone-2 slow tick (38 lines): counts, caps/culls, Sun Shard credit, Wyrm defeat/AoE, Sun Gate trigger, zone-2 HUD + banner. Only when `o_zp=1` |
| `grove/sands/gate` | player at gate, `o_zq=3` | Opens Sun Gate (fill air), summons Wyrm + 2 adds, titles, `o_zwst 1`, `o_zq 4` |
| `grove/sands/npc/nara` / `nara_accept` | player | Nara dialogue; accept (`o_zq` 0 → 1) |
| `grove/sands/npc/nara_step1` | player | 5 skitters dead: +40 coins, +3 Combat XP, `o_zq` 2; else refused |
| `grove/sands/npc/nara_step2` | player | 8 Sun Shards: −8 shards, +60 coins, +4 Combat XP, Sun Key, `o_zq` 3 |
| `grove/sands/npc/nara_skitters` | step 2 | Summons 3 Skitters only when `o_zks` ≤ 2 |
| `grove/sands/npc/nara_turnin` | `o_zq=4,o_zws=2` | Wyrm reward: first +150/+3 tokens/+5 cxp/+2 scales/+1 item; repeat +60/+2 cxp/+1 scale/+1 item; `o_zq` 5 |
| `grove/sands/npc/nara_rearm` | step 5 / step 4 no Wyrm | Re-arms Sun Gate (`o_zq` 3) |
| `grove/sands/npc/hakim` | player | Hakim shop menu (5 goods) |
| `grove/sands/shop/blade` / `bow` | 240 / 150 coins | Sandreaver / Sunstring Bow + 32 `arrow` |
| `grove/sands/shop/armor` / `tonic` | 140 / 35 coins | Dunehide Chestguard (`slot.armor.chest`) / Duneberry Tonic + effects |
| `grove/sands/shop/wyrmfang` | 3 Wyrm Scales + 100 coins | Wyrmfang (`trident`) |
| `grove/sands/trade` / `trade/shards` | near Nomad / 3 Sun Shards | Barter button/menu; −3 Sun Shards → +25 coins (Nomad within 6 blocks) |
| `grove/travel/sands` / `travel/camp` | player | tp to `(66,101,0)` with `o_z2 1` / tp to `(0,101,7)` with `o_z2 0` |
| `grove/npc/wayfinder` | player | Wayfinder: **[Travel: Howling Sands]**, **[Return to Camp]** |

## 10. 1.18.12 compatibility notes

- **No `hasitem`** (1.18.30+): no inventory detection. Weapons go to main hand; consumables give item + effect at purchase; drops are extras while coins drive the shop.
- **No boss bar**: actionbar banner + spawn title for both bosses. **Only `dummy` objectives**: invisible `orbis:core` counts live mobs every 4 ticks; decreases become shards, Combat XP, hunt progress, critter coins, Sun Shard credit or boss defeat.
- **Old execute only**; **no custom items/blocks** → vanilla renames in `en_US.lang` + RP texture overrides + enchant glint + function effects.
- **Nested `/function` (v1.2):** only `grove/tick` → `grove/sands/tick` (line gated by `o_slow=4,o_zp=1` on the core) and `grove/sands/tick` → `grove/sands/gate`. Validator rejects all other nested calls and checks gate tokens.
- **Ranged mob:** Sand Skitter = `minecraft:shooter` (`minecraft:arrow`) + `minecraft:behavior.ranged_attack` + target behaviour; validator checks `attack_radius_min < attack_radius`. Bow = vanilla `bow` + enchants; arrows are items.
- **Buttons** = `tellraw` `clickEvent` `run_command` + typed command in gray. **No book pages** from commands → named book + `/function grove/guide`.
- **Order rule:** state changes are written last in each function (every line re-checks its selector). **Era JSON:** entities `format_version 1.16.0`, empty `component_groups`/`events`, no NBT in `/summon`.

## 11. Performance audit and validation

### Performance (v1.2 vs v1.1 vs v1)

`tick.json` runs one function, `grove/tick`, every game tick.

| Measure | v1 | v1.1 | v1.2 |
| --- | --- | --- | --- |
| Command lines in `grove/tick` (budget 124) | 124 | 124 | **123** |
| Every-tick lines (not slow-gated) | 81 | 70 | **66** |
| Slow-block lines (`o_slow=4`, act 1 of 4 ticks) | 43 | 54 | **57** |
| Zone-2 work per tick with no player in zone 2 | — | — | **0 lines** |
| `grove/sands/tick` | — | — | 38 lines, 1 of 4 ticks, **only when `o_zp=1`** |

- **Sleep gate:** 4 slow-gated lines compute `o_z2` (position check `x=86,y=101,z=0,r=38`) and `o_zp` (core); one line calls `grove/sands/tick` only when `o_zp=1`. Outside zone 2 all 38 zone-2 lines are skipped. Simulator asserts call count 0 in zone 1 and after returning to camp, > 0 after travel to zone 2.
- **Validator budgets:** `TICK_LINE_BUDGET = 124`, `TICK_EVERY_TICK_BUDGET = 70`, `tick.json == ["grove/tick"]`, one gated call, four gate lines exactly once, `o_z2 1` only from the position check, no `o_slow` in `grove/sands/tick`, nested `function` only in the two allowed functions.
- **How v1.2 fit in 124 (+1 spare):** +4 gate lines, +1 gated call, +2 wayfinder prompt = +7; −5 playsounds, −2 Varthen flame particles, v1.1 credit compressed into `o_dq` (−3) = −8. Every-tick 70 → **66**. Zone-2 entities capped 6 + 4 + 4 + 1. In-game FPS unmeasured (section 12).

### Static validation (`python3 mcpe-hytale/tools/build_orbis.py` → VALIDATION PASSED)

- **72 JSON files**: manifests `format_version 2`, `min_engine_version [1,18,0]`, version `[1,2,0]`, only `data`/`resources` modules, 4 unique UUIDs, BP → RP dependency; no `experimental_`, `hasitem`, `bossbar`, `@minecraft/server`, scripts or custom blocks/items.
- **50 functions / 961 command lines**: old-style `execute` only; whitelisted commands, selectors (53 objectives), blocks (1.18.11 ids + data), fill ≤ 32,768, sounds/particles/effects/enchants/items/slots; rawtext JSON; clickEvent targets; tick budget + gate checks.
- **BP ↔ RP**: 19 BP entities, 19 client entities, 19 geometries, 2 animations, 1 render controller, 10 loot tables, 19 entity textures + 22 item textures, 2 icons, 53 lang keys. Skitter = shooter + ranged_attack + target; Nomad = neutral; Wyrm = `boss,monster`.
- **Zip**: 166 entries, 106,230 bytes, CRC passes, SHA-256 `013da658134a12e41381db765ec9e8410698f4b2485c482c45950b0bbb69741f`.

### Headless simulation (`python3 mcpe-hytale/tools/sim_orbis.py` → SIMULATION PASSED)

**15 simulated worlds, 0 failed checks** (Python model, not Minecraft). v1.2 adds `sim_sands.py` (4 worlds) and models nested `function`, `slot.armor.chest` and the Sun Gate fill.

- **Gate/sleep:** `grove/sands/tick` calls 0 in zone 1 (also after an outside kill), > 0 after `travel/sands`, 0 again after `travel/camp`; `o_z2`/`o_zp` flip; rescue catches lost zone-1 players and ignores zone-2 players; wayfinder, travel, pre-start refusal; v1.1 update keeps all old scores and creates zone-2 scores as 0.
- **Chain + Wyrm:** step-1 refused at 5 skitters, pays +40/+3 XP when 0 and refuses repeats/restarts; step 2 refused at 0 shards, send-skitters refused at 5 / accepted at 2, 8 shards → −8/+60/+4 XP/Sun Key; gate opens, 1 Wyrm + 2 adds, `o_zwst 1`, `o_zq 4`; no re-summon while alive; AoE (−6 HP in 5 blocks); defeat clears arena skitters, `o_zws 2`; first turn-in +150/+3 tokens/+5 XP/+2 scales/+1 item; second claim refused; restart keeps completion; re-arm → second kill → repeat +60/+2 XP/+1 scale, no tokens; mid-fight restart pays nothing and Nara re-arms.
- **Trader, Nomad, caps, HUD:** labels + 3 refusals at 39 coins; tonic 35; armor 140 (chest slot, main hand kept); bow 150 (+32 arrows, enchants); blade 240; Wyrmfang refused at 2 scales / 99 coins, succeeds at 3 + 100 coins; stale `o_zwc=1` cannot buy free. Barter refused far from a Nomad and at 2 shards, pays +25 coins at 3. Over-cap 15/8/8 culled one per slow tick (→ 12/5/5 after 3, held at 6/4/4) with counts matching live mobs. Shared Sun Shard credit for two step-2 players in zone 2, none outside. Zone-2 HUD only in zone 2; hunt line wins while `o_hunt=1`; zone-1 HUD hidden.
- **Regression:** the 7 v1.1 worlds (main quest, boss, shop, skills, mining, re-arm/reset/multi-player, camp life/hunt/critters/caps/restock) still pass.

## 12. What is NOT validated (cannot run MCPE here)

**Nothing here has been run inside Minecraft** (no Bedrock runtime here). Untested in game: importing v1.2.0 over a v1/v1.1 world; the zone-2 terrain builds (sand/sandstone fills, camp, waystones, Sun Gate) and the 2 large fills on the iPad; the 7 new models/textures/animations and AI (Skitter `shooter` + `ranged_attack`, Nomad neutrality and barter proximity, Wyrm hitbox/AI, mobs walking off plateau edges); the new item ids/texture paths and `en_US.lang` names; `replaceitem entity @s slot.armor.chest`; bow enchants from commands; tonic effects; nested `function` inside `execute` on 1.18.12; sleep gate timing in real play (radius 38 around `(86,101,0)`, `o_z2`/`o_zp` on the 4-tick slow clock); Sun Gate fill/trigger and Wyrm AoE timing; `kill @e[...,c=1]` culls and cap counts; Sun Shard credit and Nara's send-skitters; Wyrm banner vs HUD/hunt; sounds, particles and performance on the 2 GB iPad.

Check first on device: (1) import shows 1.2.0 and `grove/start` runs cleanly on a v1.1 world with progress kept; (2) wayfinder and `/function grove/travel/sands` land in the desert camp, `grove/travel/camp` returns; (3) Skitter shoots, Brute is tanky, Nomad does not attack first; (4) Nara's chain: accept → 5 skitters → 8 Sun Shards → Sun Key → Sun Gate → Wyrm; (5) Hakim's five goods and names; (6) lag in the grove with nobody in zone 2 vs inside the desert.

## 13. Repo layout, rebuild and release

```
mcpe-hytale/
  README.md, RELEASE_NOTES.md    docs + GitHub release body
  assets/ (22 item PNGs + icon), dist/OrbisGrove.mcaddon   build outputs, not committed
  tools/  orbis_art.py · orbis_models.py · orbis_defs.py · orbis_funcs.py · orbis_funcs_world.py
          orbis_funcs_b.py · orbis_funcs_sands.py · build_orbis.py
          validate_orbis.py + validate_orbis_b.py (validator, tick/zone-2 gate budget checks)
          sim_core.py · sim_orbis.py · sim_scenarios.py · sim_camp.py · sim_sands.py (15 worlds)
.github/workflows/orbis-grove.yml   workflow_dispatch only (inputs: tag, title): build, validate,
                                    simulate, create/update that release (--latest=false), upload asset
```

- **Rebuild:** `python3 mcpe-hytale/tools/build_orbis.py` (stdlib only), then `python3 mcpe-hytale/tools/sim_orbis.py`. Repo holds source only; the workflow builds the asset.
- **Release each round:** commit `mcpe-hytale/` to `main`, run workflow **"Orbis Grove addon release"** with `tag` + `title`: builds, validates, simulates, creates/updates that release (`--latest=false`, notes from `RELEASE_NOTES.md`), uploads `OrbisGrove.mcaddon`. The Swift wrapper, `ios.yml` and other releases stay untouched; commits use `[skip ci]`.
- **Art:** all original code-generated pixel art (`orbis_art.py` + `orbis_models.py`); v1.2 adds 9 item icons and 7 entity textures (Sands Wayfinder, Sandsage Nara, Dune Trader Hakim, Sand Skitter, Dune Brute, Dune Nomad, Dune Wyrm). No ripped or copyrighted assets.
