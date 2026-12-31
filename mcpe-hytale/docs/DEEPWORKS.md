# Orbis Grove v1.4 "Deepworks" — mine, workbench, skill perks, achievements

Round 4 of the Orbis Grove addon (Minecraft Bedrock / MCPE 1.18.12). Pure JSON, `min_engine_version [1,18,0]`, no experiments, no scripts, no custom blocks or items, old-style `execute` only, no `hasitem`, no `/bossbar`. Zone 1, 2 and 3 progress survives: same scoreboard names, no resets, `/function grove/start` in an existing world keeps everything.

- **Build:** 78 functions (69 + 9 new), 89 JSON, 2,267 command lines, 24 entities, 12 loot tables, 35 item textures, 79 lang keys, 123 objectives, 229 files, **160,891 bytes**, pack version **1.4.0**
- **`grove/tick`:** **86 lines = 51 every-tick + 35 slow-gated** (v1.3: 51 + 34). `grove/deep/tick` 217 lines runs from ONE new slow-gated core line, 1 of 4 ticks for everyone; never every tick.
- **Sleep gates:** `grove/gates` is byte-identical in behaviour (22 lines): `o_z2`/`o_zp` (r38 around 86,101,0), `o_z3`/`o_z3p` (r34 around 0,101,-52), `o_dg`/`o_dgp` (r22 around 34,101,0).
- **Docs:** [../README.md](../README.md) · [FROSTVAULT.md](FROSTVAULT.md) · [HOWLING_SANDS.md](HOWLING_SANDS.md)

## 1. The Deepworks mine

Command-built under the Grove and the zone-1 camp, below the y=100 platform. Everything is vanilla blocks placed by `fill`/`setblock` in `/function grove/start`; the covered stair mouth sits at the south-east of camp, **(10,101,10..12)** (camp tree moved from `(11,11)` to `(-8,12)` to clear it). The mine is inside the 72-block rescue radius (farthest point ~63 blocks from camp), so a miner is never teleported out.

| Part | Coordinates | Build |
| --- | --- | --- |
| Stair 1 | `(10,100,10..12)` → `(-4,86,10..12)`, 15 steps | cobblestone steps, 3-high air, stonebrick side walls + roof on every step |
| Layer 1 hall | `x -26..-4, z 0..12`, floor **y 86**, air 87..90, ceiling 91 | cobblestone floor, stonebrick walls/ceiling, 3 glowstone lights; doorway at `x=-4, z 10..12` |
| Stair 2 | `(-22,86,5..7)` → `(-30,78,5..7)`, 9 steps | stonebrick 1 steps, enclosed the same way |
| Layer 2 hall | `x -42..-30, z 0..12`, floor **y 78**, air 79..82, ceiling 83 | stonebrick 1 floor, stonebrick walls/ceiling, 3 glowstone; doorway at `x=-30, z 5..7` |
| Stair 3 | `(-34,78,5..7)` → `(-42,70,5..7)`, 9 steps | polished blackstone brick steps |
| Layer 3 hall | `x -54..-42, z 0..12`, floor **y 70**, air 71..74, ceiling 75 | polished blackstone brick floor, stonebrick walls/ceiling, 3 glowstone; doorway at `x=-42, z 5..7` |

Every stair step is a self-contained slice (floor, 3 air above it, wall blocks at `z1-1` and `z2+1`, roof at `y+4`), so the tunnel is sealed against the terrain it cuts through. The 3 hall doorways are cut from the hall side and the stair roof block serves as the lintel. The mine lies entirely below the y=100 platform, inside the zone-1 clear volume footprint (`x -48..49, z -16..16`), and adds ~1.3k lines of fills once at `/function grove/start`, nothing per tick.

### Ore veins and depth layers

Six two-block veins, two per layer = **12 ore nodes**. `ORE_MARKER_CAP = 12` (`orbis_funcs_deep.py`); the validator fails the build if the node list exceeds the cap or an index is missing.

| # | Layer | Block | Position | Pays |
| --- | --- | --- | --- | --- |
| 1, 2 | 1 (shallow, y 86) | `iron_ore` | `(-26,88,2)` `(-26,89,2)` — west wall | **Duskiron Ore** (`raw_iron`) |
| 3, 4 | 1 | `iron_ore` | `(-12,88,12)` `(-12,89,12)` — south wall | Duskiron Ore |
| 5, 6 | 2 (mid, y 78) | `gold_ore` | `(-42,80,3)` `(-42,81,3)` — west wall | **Gildstone Ore** (`raw_gold`) |
| 7, 8 | 2 | `gold_ore` | `(-36,80,0)` `(-36,81,0)` — north wall | Gildstone Ore |
| 9, 10 | 3 (deep, y 70) | `diamond_ore` | `(-54,72,3)` `(-54,73,3)` — west wall | **Starstone** (`diamond`) |
| 11, 12 | 3 | `diamond_ore` | `(-44,72,12)` `(-44,73,12)` — south wall | Starstone |

**"Deeper is better" reward curve** (set in `LAYERS`, validator enforces strictly increasing coins and Mining XP):

| Layer | Floor | Ore | Named material | Coins | Mining XP | Item |
| --- | --- | --- | --- | --- | --- | --- |
| 1 shallow | y 86 | `iron_ore` | Duskiron Ore | **+3** | **+1** | `raw_iron` ×1 |
| 2 mid | y 78 | `gold_ore` | Gildstone Ore | **+6** | **+2** | `raw_gold` ×1 |
| 3 deep | y 70 | `diamond_ore` | Starstone | **+12** | **+3** | `diamond` ×1 |

Materials drop into the existing flow: coins + Mining XP (`o_mxp`, 4 XP = +1 Mining level) + the named ore item in the inventory + the ore score (`o_dusk` / `o_gild` / `o_star`) that the workbench checks.

### Break/dig detection (old-style `execute` only, no custom blocks)

`grove/deep/tick` (slow-gated) walks the 12 nodes in order. Per node (11 lines):

```
scoreboard players set @a[scores={o_on=1,o_orncd=..0},x=<x>,y=<y>,z=<z>,r=4] o_orn <i>     # position check sets the marker (capped at 12)
execute @a[scores={o_orn=<i>}] ~ ~ ~ detect <x> <y> <z> air 0 scoreboard players add @s o_mined 1
execute @a[scores={o_orn=<i>}] ~ ~ ~ detect <x> <y> <z> air 0 scoreboard players add @s <o_dusk|o_gild|o_star> 1
... coins, o_mxp, give <item>, tellraw, playsound dig.stone
execute @a[scores={o_orn=<i>}] ~ ~ ~ detect <x> <y> <z> air 0 scoreboard players set @s o_orncd 4
execute @a[scores={o_orn=<i>}] ~ ~ ~ detect <x> <y> <z> air 0 setblock <x> <y> <z> <ore block> 0
scoreboard players set @a[scores={o_orn=<i>}] o_orn 0                                # marker clear (outside the detect chain)
```

- The marker is set only on a started player within 4 blocks of the node who is not on cooldown (`o_orncd=..0`); **markers are cleared at the start of every pass** (`o_orn=1.. -> 0`), so at most 12 markers exist.
- `detect <x> <y> <z> air 0` matches only while the node block is air: a player who breaks the ore gets paid on the next slow tick and the node is restored with `setblock`. The restore is the last detect line; the marker clear is a separate unconditional line after it.
- **Payout cooldown `o_orncd = 4` slow ticks (~0.8 s)**, decremented at the top of `grove/deep/tick`. One block per cooldown per player; spam-breaking gives nothing extra.
- An ore broken with nobody within 4 blocks pays nobody and stays air; the next miner who walks up to it (marker matches, block already air) claims it and the node restores. A miner on cooldown gets no marker, so the ore stays open.
- Nodes are placed in hall walls, reachable from the hall floor. Nothing in `grove/tick` contains `detect` or `o_orn` (validator enforced).

## 2. Deepworks Workbench (crafting station)

- **Station:** `crafting_table` block at **(12,101,8)** on a stonebrick base, spruce log post at `(13,101..102,7)`, just west of the mine entrance. A prompt (`grove/deep/tick`, 1 of 4 ticks, radius 3, `o_prompt 160`) offers **[Workbench]** (`/function grove/craft`) and **[Achievements]** (`/function grove/achievements`).
- **Menu** `/function grove/craft`: shows your coins, Duskiron, Gildstone, Starstone, blade tier, the mine hint and a button per recipe.

| Recipe | Command | Needs | Coins | Result | Notes |
| --- | --- | --- | --- | --- | --- |
| Tier 1 → 2: **Groveborn Blade** | `grove/craft/tier2` | 2 Duskiron | 40 | `iron_sword`, Unbreaking III + Sharpness I, main hand | sets `o_tier 2` if `o_tier=..1` |
| Tier 2 → 3: **Sandreaver** | `grove/craft/tier3` | 2 Duskiron + 2 Gildstone | 120 | `diamond_axe`, Unbreaking III + Sharpness II, main hand | sets `o_tier 3` if `o_tier=..2` |
| Tier 3 → 4: **Rimecleaver** | `grove/craft/tier4` | 2 Gildstone + 3 Starstone | 180 | `netherite_axe`, Unbreaking III + Sharpness III, main hand, tag `orbis_skill_rend` (unlocks Frost Rend) | sets `o_tier 4` if `o_tier=..3` |
| **Deepforge Cuirass** (new armor) | `grove/craft/cuirass` | 4 Duskiron + 2 Gildstone | 100 | `diamond_chestplate` in `slot.armor.chest` | main hand untouched |
| **Deepcore Pickaxe** (new tool) | `grove/craft/pickaxe` | 2 Duskiron + 1 Starstone | 80 | `diamond_pickaxe`, Unbreaking III + Efficiency III, main hand | tool |
| **Deepglow Lantern Kit** (lantern kit upgrade) | `grove/craft/deepglow` | 2 Gildstone + 1 Starstone + own Skadi's **Frostlight Lantern Kit** (`o_lightkit=1`) | 90 | +8 `lantern`, +32 `torch`, Night Vision 120 s | **one-time**: sets `o_deepglow 1`; refused when already owned (`o_deepglow=1`) or without the kit (`o_lightkit=0`) |

- **Checks and refusals:** every recipe first refuses if not started; then prints a message for each short material (`Not enough <name> … costs … - you have <score>`) and `Not enough coins`; then runs the payout only under one `ok` selector that requires *all* materials and the coins at once, so nothing happens when short. Deepglow's short-material/coin messages are gated behind `o_deepglow=0,o_lightkit=1` so its own two refusal messages ("already yours" / "do not own a Frostlight Lantern Kit") are not mixed with ore messages.
- **Not farmable by spam-clicking:** each recipe sets the scratch flag `o_crf 0`, runs the payout + message under `ok`, then `o_crf 1`, then each deduction lines is separately selector-gated (`o_crf=1` and its own resource ≥ cost), then `o_craft +1`, then tier/one-time flags, then `o_crf 0` last. Repeated clicks without the resources refuse cleanly; a single click deducts once and pays once.
- **Not farmable by restarting:** `/function grove/start` never resets `o_dusk / o_gild / o_star / o_craft / o_tier / o_lightkit / o_deepglow`, and the Deepglow upgrade is refused on `o_deepglow=1` regardless of materials.
- **Tier tracking:** trader blades also set the tier (Orbis Blade → 1, Groveborn Blade → 2, Sandreaver → 3, Rimecleaver → 4, only upwards via `o_tier=..N`); `/function grove/start` backfills finished v1.3 players (`o_quest=6`) to `o_tier 4` and everyone else to `o_tier 1`.
- Every workbench purchase counts a trade (`o_trades +1`), so the first craft/trade also feeds the Good Customer achievement.

## 3. Skill perks (2 per skill)

Each skill counts successful casts: **3 uses unlock perk 1, 6 uses unlock perk 2**. Unlock lines live in `grove/deep/tick` (slow-gated). Flags and counters are created as 0 by `grove/start` and never reset by it.

| Skill | Counter | Perk 1 (3 uses) | Perk 2 (6 uses) |
| --- | --- | --- | --- |
| **Orbis Slash** (`grove/skills/slash`) | `o_sl` | **Wide Slash** (`o_pk1`): radius 6 → **8** blocks | **Keen Slash** (`o_pk2`): Instant Damage II → **III** (amp 1 → 2) |
| **Trork Slam** (`grove/skills/slam`) | `o_sm` | **Earthshaker** (`o_pk3`): radius 5 → **7** blocks | **Quick Slam** (`o_pk4`): cooldown 240 → **160** ticks (12 s → 8 s) |
| **Nature's Boon** (`grove/skills/boon`) | `o_bn` | **Deep Boon** (`o_pk5`): Regeneration 6 → **10 s**, Absorption 12 → **18 s** | **Quick Boon** (`o_pk6`): cooldown 400 → **280** ticks (20 s → 14 s) |
| **Frost Rend** (`grove/skills/rend`) | `o_rd` | **Wide Rend** (`o_pk7`): radius 6 → **9** blocks | **Bitter Rend** (`o_pk8`): Instant Damage II → **III**; cooldown 200 → **150** ticks (10 s → 7.5 s) |

- **Real effects, old-style only:** each skill function branches on its two perk flags with per-combination selectors — e.g. `execute @s[tag=orbis_skill_slash,scores={o_on=1,o_cdslash=..0,o_pk1=1,o_pk2=0}] ~ ~ ~ effect @e[family=monster,r=8] instant_damage 1 1 true`. Four combinations exist for Slash and Rend (base, perk 1, perk 2, both), two each for Slam (radius) and Boon (durations); cooldown lines are split per cooldown perk. No new commands: `effect`, `particle`, `playsound`, `tellraw`, `tag`, `scoreboard`.
- The use counter is incremented under the same `ok` selector before the cooldown is set last, so a refused cast (locked / cooling down) never counts.
- **Unlocked state shown:** `/function grove/skills` lists every perk as `§a+ <name> (unlocked: …)` or `§8- <name> (locked: N uses; …)` for the player; `/function grove/guide` prints the same `+`/`-` list for all 8 perks; the unlock moment shows `[Perk unlocked] …` + level-up sound.
- **Survives `/function grove/start`** and a restart: `o_pk1..o_pk8` and `o_sl/o_sm/o_bn/o_rd` are kept; learned-skill tags are kept.

## 4. Achievements (10, one-time)

One flag objective per achievement (`o_a1..o_a10`) plus a total counter `o_acnt`. All checks run in `grove/deep/tick` (slow-gated, 1 of 4 ticks), never per tick for everyone. Reward for each: **1 Deepworks Seal** (`gold_ingot`, renamed via `en_US.lang`) — an item reward chosen so achievements never disturb the coin/token economy of earlier tests and quests. Each trigger: give seal, `o_acnt +1`, message with `Total: <o_acnt>/10`, level-up sound, set flag last (one-time).

| # | Flag | Name | Trigger (score condition) | Where it comes from |
| --- | --- | --- | --- | --- |
| 1 | `o_a1` | First Blood | `o_kills=1..` | kill counter: zone-1 deltas `o_dq` (scouts/brutes) + `o_dw` (wild beasts), zone-2 `o_zds` (skitters), zone-3 `o_zfd` (leapers) |
| 2 | `o_a2` | Boss Breaker | `o_quest=6` or `o_zws=2` | Varthen defeated or Dune Wyrm defeated |
| 3 | `o_a3` | Three Zones | `o_vz2=1,o_vz3=1` | `o_vz2` set by zone-2 tick, `o_vz3` set by zone-3 tick |
| 4 | `o_a4` | Hall Cleared | `o_dfc=1` | Sunken Hall final chest claimed |
| 5 | `o_a5` | Good Customer | `o_trades=1..` | any trader purchase or workbench craft (`o_trades +1`) |
| 6 | `o_a6` | Tier-4 Weapon | `o_tier=4..` | Rimecleaver (Skadi or workbench), Warden's Edge, or a backfilled v1.3 finisher |
| 7 | `o_a7` | Deep Delver | `o_star=1..` | mine Starstone in the deep layer (y 70) |
| 8 | `o_a8` | Pick to Stone | `o_mined=1..` | mine any ore in the Deepworks |
| 9 | `o_a9` | Frostsmith | `o_fkey=1` | forge/obtain the Frost Key |
| 10 | `o_a10` | Deepworks Smith | `o_craft=1..` | any workbench recipe |

- **Menu** `/function grove/achievements`: total line `Unlocked: <o_acnt>/10`, live counters (kills, ore mined, crafts, trades, blade tier), all 10 entries with `§8[ ]` locked / `§a[+]` unlocked and their reward, buttons to Workbench / Guide / Menu.
- **Total count in the guide:** `/function grove/guide` prints `Achievements: <o_acnt>/10 unlocked` plus the full text section; `/function grove/menu` prints `Achievements unlocked: <o_acnt>/10`.

## 5. Wiring

- **Welcome text** (`grove/tick` first-join guide and the `/function grove/start` welcome): new lines naming the 3-layer mine (Duskiron, Gildstone, Starstone), the camp Workbench, skill perks and 10 achievements with `/function grove/craft` and `/function grove/achievements`.
- **Grove Guide:** a full "Deepworks – mine, workbench, perks, achievements" section (mine layers and coords, all 6 recipes with costs, all 8 perks with locked/unlocked state, achievements total line), plus `[Achievements]`/`[Workbench]` buttons.
- **Menu:** a Deepworks (v1.4) line with `[Workbench]`, `[Achievements]`, `[Field Guide]` buttons and an achievements/tier/ore summary line.
- **Craft menu** and **Achievements menu** as above; the **workbench prompt** appears near the station (radius 3, repeats every 8 s).
- **README** updated (title, v1.4 changelog, install, sections) and this document added.

## 6. Slow gating, tick budget and ordering

- `grove/tick` (86 lines) gains exactly **one** line: `execute @e[type=orbis:core,scores={o_slow=4}] ~ ~ ~ function grove/deep/tick`, right after the `grove/gates` call. Every-tick lines stay at **51** (unchanged from v1.3); slow-gated lines 34 → **35**; budget 124.
- `grove/deep/tick` (217 lines) runs 1 of 4 game ticks for everyone. It never contains `o_slow`, never calls `grove/gates`, and may only call `grove/deep/*` (it calls nothing). `gates` and the three zone ticks are untouched; `tick.json` still lists only `grove/tick`.
- `grove/gates` lines are unchanged; `grove/sands/tick` 38 → 40 (adds `o_vz2` and `o_kills`), `grove/borea/tick` 20 → 22 (adds `o_vz3` and `o_kills`), `grove/dungeon/tick` 146 (unchanged).
- Deep tick order: cooldown −1 → kill credit (`o_dq`, `o_dw`) → marker clear → 12 × (marker, detect payouts, cooldown 4, restore, marker clear) → workbench prompt → 8 perk unlocks → 10 achievements. Ore payouts therefore feed `o_mined`/`o_star` before the achievement checks in the same pass, and kill deltas feed `o_kills` before First Blood.
- Validator additions: `TICK_EVERY_TICK_BUDGET = 51`; `grove/tick` must call `grove/deep/tick` exactly once through the slow-gated core line and must not contain `detect`, `o_orn`, `o_a1`, `o_a2`, `o_acnt`, `o_pk1`, `o_dusk`, `o_gild`, `o_star`; `grove/deep/tick` checks (non-empty, no `o_slow`, ≤ cap ore nodes, marker + detect lines + restore per node, increasing reward curve, each perk unlock at 3/6 uses, each achievement flag + reward, `o_acnt` line, workbench prompt); every recipe must use `o_crf` 0/1, refuse with coin and material messages and deduct ores + coins; the achievements menu must list every name and `o_acnt`; `grove/start` must create every new score with `add … 0`, place the `crafting_table` and the three ore blocks; guide/menu must mention `grove/craft`, `grove/achievements` and (guide) `o_acnt`; six new lang keys checked.

## 7. Objectives, items and textures added

- **38 new dummy objectives** (85 → **123**): `o_dusk o_gild o_star o_mined o_orn o_orncd o_crf o_craft o_tier o_trades o_lightkit o_deepglow o_sl o_sm o_bn o_rd o_pk1..o_pk8 o_kills o_vz2 o_vz3 o_acnt o_a1..o_a10`. Nothing renamed or removed.
- **6 new item names** (lang keys, `en_US.lang`): Duskiron Ore (`raw_iron`), Gildstone Ore (`raw_gold`), Starstone (`diamond`), Deepforge Cuirass (`diamond_chestplate`), Deepcore Pickaxe (`diamond_pickaxe`), Deepworks Seal (`gold_ingot`). New original 16×16 pixel art in `orbis_art_deep.py` (registered into `orbis_art` at build time; `orbis_art.py` itself untouched).
- **Blocks** added to the validator whitelist: `iron_ore`, `gold_ore`, `diamond_ore`, `crafting_table`. Enchant added: `efficiency`. Slots reused: `slot.weapon.mainhand`, `slot.armor.chest`.
- **9 new functions:** `grove/deep/tick`, `grove/craft`, `grove/craft/tier2`, `grove/craft/tier3`, `grove/craft/tier4`, `grove/craft/cuirass`, `grove/craft/pickaxe`, `grove/craft/deepglow`, `grove/achievements`.

## 8. Validation

- **JSON parse + static validator** (`python3 tools/build_orbis.py`): VALIDATION PASSED — 89 JSON, 78 functions, 2,267 command lines, 24 BP/RP entities, 12 loot tables, 35 item textures, 79 lang keys, 123 objectives, 4 UUIDs, manifests `[1,4,0]` / `[1,18,0]`, no experiments/scripts/hasitem/bossbar/custom blocks/items; zip 229 entries, 160,891 bytes, SHA-256 `57a156859a449daf71e36f4dc557a9f87f2b1cc935ad867ef8ac71e48c9c9655`.
- **Simulator** (`python3 tools/sim_orbis.py`): SIMULATION PASSED — **27 worlds, 0 failed checks** (22 v1–v1.3 worlds unchanged + 5 new Deepworks worlds in `sim_deep.py` / `sim_deep_b.py`). The simulator now tracks a block world (`fill`/`setblock` → `block_at`), supports old-style `execute … detect <x> <y> <z> <block> <data> <cmd>`, stores effect durations (`durations`) and has a higher runaway limit for the longer runs.
  - **Mine world:** mine halls/stairs/doorways/glowstone/workbench built at the right coordinates; all 12 ore nodes present; 12 marker lines (cap); shallow/mid/deep dig → payout (coins +3/+6/+12, Mining XP +1/+2/+3, `raw_iron`/`raw_gold`/`diamond` item, named message), ore restored; cooldown blocks an instant re-dig and the open ore pays after 4 slow ticks; nobody-near ore pays nobody until a miner arrives; Mining level up at 7 XP; Pick to Stone and Deep Delver seals; player not rescued; deep tick absent on the 3 non-slow ticks and present on the slow tick.
  - **Workbench world:** prompt near the station; menu lists all 6 recipes; every recipe refuses with a message at 0 materials/coins and changes nothing; tier2 coin refusal at 39, material refusal at 1 Duskiron, success (Groveborn Blade, tier 2, o_craft 1, 2 Duskiron + 40 coins gone), 4 spam-clicks pay nothing, `grove/start` keeps tier and does not refill, still refuses after restart; tier3 → Sandreaver (tier 3); tier4 → Rimecleaver (tier 4, tag rend, Tier-4 Weapon seal); cuirass → `diamond_chestplate` in chest slot; pickaxe → `diamond_pickaxe` Efficiency III; deepglow refused without kit, Skadi kit purchase (`o_lightkit 1`, 60 coins, lantern 4, torch 16, `o_trades 1`), deepglow success (lantern 12, torch 48, Night Vision 120 s, `o_deepglow 1`), second click refused ("already yours") and deducts nothing; Good Customer + Deep Delver seals; `grove/start` keeps deepglow/kit/tier/craft.
  - **Perks world:** for each of the 4 skills: base cast effects + cooldown + counter; locked lines in skills menu and guide; 3 uses → perk 1 on the slow tick with `[Perk unlocked]`; real effect difference (Wide Slash 7-block hit at radius 8; Keen Slash 24 dmg; Earthshaker 6-block hit at radius 7; Quick Slam cd 160; Deep Boon regen 10 s / absorption 18 s; Quick Boon cd 280; Wide Rend 8-block hit/shatter at radius 9; Bitter Rend 24 dmg + cd 150); 6 uses → perk 2; unlocked `+` lines in skills menu and guide; `grove/start` keeps all 8 flags, counters and tags.
  - **Achievements world:** menu 0/10 locked; First Blood from a real kill (core delta → `o_kills` → seal); Boss Breaker (`o_quest 6`); Three Zones from real `travel/sands` + `travel/borea` (zone ticks set `o_vz2`/`o_vz3`); real `buy_apple` trade; Hall Cleared, Tier-4 Weapon, Deep Delver, Pick to Stone, Frostsmith, Deepworks Smith; total 10/10 and 10 Deepworks Seals; 3 more slow ticks → no repeat seals/messages; menu 10/10 all `[+]`; guide `10/10`; menu count line and buttons.
  - **Start-survival world:** a v1.3 finisher (quest 6, 321 coins, 7 tokens, zone 2/3 and dungeon scores, tags, inventory, main hand) runs `grove/start` → all kept, 38 new scores created as 0, `o_tier` backfilled to 4; a mid-quest v1.3 player gets `o_tier 1`; a v1.4 player with Deepworks ore/craft/perks/achievements/lantern-kit keeps everything; `grove/reset` clears the v1.4 state.

## 9. Untested in game

Nothing here was run inside Minecraft (no Bedrock runtime in this environment). Not yet checked on the iPad: importing 1.4.0 over a v1.3 world; the mine fills (halls, three stair tunnels, doorways, glowstone) on real terrain and whether the y=86..70 rooms render/collide as expected; the `detect` payout timing and `setblock` restore when a player actually breaks the ore block (the real client must see air at the node on the next slow tick; block-update lag could delay a payout by one slow tick; no double-pay is expected because the block is restored); `playsound dig.stone` pitch; the workbench station model/position and prompt radius; `replaceitem`/`enchant` results on real items (Sharpness on an axe, Efficiency on a pickaxe, chest slot replacement); Night Vision duration; the 10 achievements firing on real kills/chests/quest states; perk damage/radius/cooldown feel and whether the `/function grove/skills` and guide text fits the chat screen; overall FPS/lag on the 2 GB iPad with the extra slow-tick lines (ore detect lines run 5×/s for everyone, independent of zone occupancy).

Check first on device: (1) `/function grove/start`, walk down the stair at `(10,101,10..12)` and confirm the three halls and ore blocks; (2) break an iron ore block → coins +3, Duskiron Ore item, ore restored, then break it again at once → no payout; (3) craft tier 2 at `(12,101,8)` and confirm the Groveborn Blade + refusal text with too few coins; (4) cast Orbis Slash 3 times and confirm `+ Wide Slash` appears in `/function grove/skills`; (5) kill a Trork Scout and confirm the First Blood seal + `/function grove/achievements` count.
