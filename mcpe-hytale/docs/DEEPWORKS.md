# Orbis Grove v1.4 "Deepworks" - Reference

Deepworks is the systems round of Orbis Grove for Minecraft Bedrock (MCPE) 1.18.12:

1. a command-built mine under the Grove with three depth layers and named ore materials,
2. a Deepworks Workbench that turns ore and coins into gear (blade tier upgrades, a new chest
   armor, a new pickaxe tool and a one-time lantern upgrade),
3. two unlockable perks for each of the four existing skills,
4. ten achievements with one-time rewards and a `grove/achievements` menu.

It is still pure JSON: `min_engine_version [1,18,0]`, no experiments, no scripts, no custom blocks
or items, original code-drawn pixel art, old-style `execute` only (no `hasitem`, no `/bossbar`).

---

## 1. The Deepworks mine

### Layout

Everything is built by `/function grove/start` (see `mine_build_lines()` in
`tools/orbis_funcs_deep.py`) under the zone-1 camp, below the Grove floor at y=100.

| Hall | x | z | Floor y | Air | Floor block | Ceiling lights |
|---|---|---|---|---|---|---|
| Layer 1 | -26..-4 | 0..12 | 86 | 4 | `cobblestone` | glowstone at (-24,3), (-15,6), (-6,10) on y=91 |
| Layer 2 | -42..-30 | 0..12 | 78 | 4 | `stonebrick 1` | glowstone at (-40,3), (-36,6), (-32,10) on y=83 |
| Layer 3 | -54..-42 | 0..12 | 70 | 4 | `polished_blackstone_bricks` | glowstone at (-52,3), (-48,6), (-44,10) on y=75 |

The three enclosed stair tunnels (2 wide, 3 high air, side walls and roof on every step):

| Tunnel | Steps (x,y) | z range | Step block |
|---|---|---|---|
| Camp to layer 1 | (10,100) down to (-4,86) | 10..12 | `cobblestone` |
| Layer 1 to layer 2 | (-22,86) down to (-30,78) | 5..7 | `stonebrick 1` |
| Layer 2 to layer 3 | (-34,78) down to (-42,70) | 5..7 | `polished_blackstone_bricks` |

The mine entrance sits at `(10,101,10..12)` on the south edge of camp, next to the workbench.
Doorways into each hall are at (-4,87..89,10..12), (-30,79..81,5..7) and (-42,71..73,5..7).

### Depth layers and reward curve

| Layer | Floor y | Ore block | Named material | Item given | Coins | Mining XP (`o_mxp`) | Layer counter |
|---|---|---|---|---|---|---|---|
| 1 Shallow | 86 | `iron_ore` | Duskiron Ore | `raw_iron` | +3 | +1 | `o_dusk` |
| 2 Mid | 78 | `gold_ore` | Gildstone Ore | `raw_gold` | +6 | +2 | `o_gild` |
| 3 Deep | 70 | `diamond_ore` | Starstone | `diamond` | +12 | +3 | `o_star` |

Deeper is better: each layer doubles the coin payout of the one above and adds one more Mining
XP. Every payout also adds 1 to `o_mined` (first-ore achievement counter).

### Ore nodes (12 markers, cap 12)

| Marker | Layer | x,y,z | Node |
|---|---|---|---|
| 1, 2 | 1 | -26,88..89,2 | vein A (layer 1 west wall) |
| 3, 4 | 1 | -12,88..89,12 | vein B (layer 1 south wall) |
| 5, 6 | 2 | -42,80..81,3 | vein C (layer 2 west wall) |
| 7, 8 | 2 | -36,80..81,0 | vein D (layer 2 north wall) |
| 9, 10 | 3 | -54,72..73,3 | vein E (layer 3 west wall) |
| 11, 12 | 3 | -44,72..73,12 | vein F (layer 3 south wall) |

`ORE_MARKER_CAP = 12` limits the number of ore markers; the build uses exactly 12.

### How mining is detected (old-style execute only)

`grove/deep/tick` runs 1 of 4 game ticks (slow-gated). For each of the 12 nodes:

1. `scoreboard players set @a[scores={o_on=1,o_orncd=..0},x=X,y=Y,z=Z,r=4] o_orn N` - position
   check: a started player within 4 blocks of the node and not on cooldown gets the marker
   `o_orn = N`.
2. For each payout command:
   `execute @a[scores={o_orn=N}] ~ ~ ~ detect X Y Z air 0 <payout>` - old-style `detect`: the
   payout fires only when the ore block at that position is air, i.e. the player has just mined it.
   Payout lines: `o_mined +1`, layer counter `+1`, coins, `o_mxp`, `give <item>`, a tellraw line,
   a dig sound, and `o_orncd = 4`.
3. The last `detect` line restores the ore block (`setblock X Y Z <ore> 0`).
4. An unconditional line outside the detect chain clears the marker: `scoreboard players set
   @a[scores={o_orn=N}] o_orn 0`.

Markers are cleared at the start of every pass (`scoreboard players set @a[scores={o_orn=1..}] o_orn 0`),
and `o_orncd` counts down by 1 each slow tick. The ore cooldown (`ORE_CD = 4`) means a player can
mine at most one ore every 4 slow ticks (0.8 s). No custom blocks are involved; the ore blocks are
vanilla `iron_ore`, `gold_ore` and `diamond_ore`.

---

## 2. Deepworks Workbench

The station is a `crafting_table` at `(12,101,8)` on a `stonebrick 1` block with a spruce post at
`(13,101..102,7)`. Open it with `/function grove/craft` or walk within 3 blocks to get a chat
prompt (repeats every 8 s: `o_prompt` timer).

### Recipes

| Command | Recipe | Cost | Result | Notes |
|---|---|---|---|---|
| `/function grove/craft/tier2` | Tier 1 -> 2 Groveborn Blade | 2 `o_dusk` + 40 coins | `iron_sword` U3 Sharp I | sets `o_tier` to at least 2 |
| `/function grove/craft/tier3` | Tier 2 -> 3 Sandreaver | 2 `o_dusk` + 2 `o_gild` + 120 coins | `diamond_axe` U3 Sharp II | sets `o_tier` to at least 3 |
| `/function grove/craft/tier4` | Tier 3 -> 4 Rimecleaver | 2 `o_gild` + 3 `o_star` + 180 coins | `netherite_axe` U3 Sharp III | sets `o_tier` to at least 4, tags `orbis_skill_rend` |
| `/function grove/craft/cuirass` | Deepforge Cuirass (new armor) | 4 `o_dusk` + 2 `o_gild` + 100 coins | `diamond_chestplate` in `slot.armor.chest` | replaces chest armor |
| `/function grove/craft/pickaxe` | Deepcore Pickaxe (new tool) | 2 `o_dusk` + 1 `o_star` + 80 coins | `diamond_pickaxe` U3 Efficiency III in main hand | replaces main-hand item |
| `/function grove/craft/deepglow` | Deepglow Lantern Kit (lantern upgrade) | 2 `o_gild` + 1 `o_star` + 90 coins, needs `o_lightkit=1` | 8 lanterns + 32 torches + Night Vision 120 s | one-time: sets `o_deepglow=1` |

### Refusals

Every recipe (`_craft_fn`) emits a refusal line per missing material and per missing coins, e.g.:

- `Not enough Duskiron Ore. The Groveborn Blade (tier 2) costs 2 Duskiron Ore + 40 coins - you have 1.`
  followed by a hint where to mine it.
- `Not enough coins. The ... costs ... - you have N coins.`
- The Deepglow upgrade refuses when `o_deepglow=1` ("already yours ... one-time upgrade") and
  when `o_lightkit=0` ("You do not own a Frostlight Lantern Kit ... Skadi in Borea, 60 coins").
- A player who has not run `/function grove/start` gets the start message from every recipe.

### Anti-farm

- Each recipe runs against a scratch flag `o_crf`: the recipe first sets `o_crf=0`, pays only
  under the full cost condition, sets `o_crf=1`, then deducts each material and the coins once
  and adds 1 to `o_craft` (craft counter for the Deepworks Smith achievement), then resets
  `o_crf=0`.
- Gear is given through `replaceitem` into a fixed slot, so spam-clicking cannot stack items
  beyond one per paid recipe.
- Blade tiers only move up (`o_tier=..1 -> 2`, `..2 -> 3`, `..3 -> 4`); the dungeon lantern kit
  upgrade is a one-time flag `o_deepglow`.
- `/function grove/start` never resets `o_tier`, `o_deepglow`, `o_craft` or any material.
  Restarting the world or re-running start does not restore spent materials or coins.

---

## 3. Skill perks

Two perks per skill, defined in `tools/orbis_funcs_skills.py` (`PERKS`). Unlock state is a
scoreboard flag `o_pk1..o_pk8`; the use counter (`o_sl`, `o_sm`, `o_bn`, `o_rd`) is added by 1
each time the skill fires successfully. Perks unlock permanently at 3 uses (perk 1) and 6 uses
(perk 2) inside the slow-gated `grove/deep/tick`, with a chat message and level-up sound.

| Skill | Counter | Perk 1 (3 uses) | Perk 2 (6 uses) |
|---|---|---|---|
| Orbis Slash | `o_sl` | `o_pk1` Wide Slash: radius 6 -> 8 blocks | `o_pk2` Keen Slash: Instant Damage II -> III |
| Trork Slam | `o_sm` | `o_pk3` Earthshaker: radius 5 -> 7 blocks | `o_pk4` Quick Slam: cooldown 240 -> 160 ticks (12 s -> 8 s) |
| Nature's Boon | `o_bn` | `o_pk5` Deep Boon: regeneration 6 -> 10 s, absorption 12 -> 18 s | `o_pk6` Quick Boon: cooldown 400 -> 280 ticks (20 s -> 14 s) |
| Frost Rend | `o_rd` | `o_pk7` Wide Rend: radius 6 -> 9 blocks | `o_pk8` Bitter Rend: damage II -> III, cooldown 200 -> 150 ticks (10 s -> 7.5 s) |

- Shown in `/function grove/skills` (each skill lists its two perks as locked/unlocked) and in
  the Field Guide (`§6§lSkills & Perks` section lists unlocked perks, or "none yet").
- Survives `/function grove/start` and restart: `o_pk1..o_pk8` and the four counters are
  created at 0 only when absent (`scoreboard players add ... 0`) and never reset.
- Effects are real: the skill functions branch on the perk flags (`o_pk1`/`o_pk2` for Slash -> 4
  combinations, `o_pk3`/`o_pk5`/`o_pk7`/`o_pk8` radii and amplifiers, `o_pk4`/`o_pk6`/`o_pk8`
  cooldowns) using `execute`, `effect`, `particle`, `playsound`, `summon`-free old-style commands
  only.

---

## 4. Achievements

One objective per achievement: `o_a1..o_a10`, total count `o_acnt`. Menu: `/function grove/achievements`.
Each achievement pays once: 1 `gold_ingot` named **Deepworks Seal**, adds 1 to `o_acnt`, and
prints a chat line. Field Guide shows the total line (`Achievements: N/10`).

| Objective | Name | Trigger conditions |
|---|---|---|
| `o_a1` | First Blood | `o_kills=1..` (zone-1 monster kills counted from `o_dq` + `o_dw` deltas, sands `o_zds`, borea `o_zfd`) |
| `o_a2` | Boss Breaker | `o_quest=6` (Varthen) or `o_zws=2` (Dune Wyrm slain) |
| `o_a3` | Three Zones | `o_vz2=1,o_vz3=1` (visited Howling Sands and Borea) |
| `o_a4` | Hall Cleared | `o_dfc=1` (Sunken Hall first clear) |
| `o_a5` | Good Customer | `o_trades=1..` (bought from any trader) |
| `o_a6` | Tier-4 Weapon | `o_tier=4..` (forged at the workbench or bought from a trader) |
| `o_a7` | Deep Delver | `o_star=1..` (mined Starstone in the deep layer) |
| `o_a8` | Pick to Stone | `o_mined=1..` (mined any ore) |
| `o_a9` | Frostsmith | `o_fkey=1` (forged the Frost Key) |
| `o_a10` | Deepworks Smith | `o_craft=1..` (crafted any workbench recipe) |

All checks are in `grove/deep/tick` (slow-gated, 1 of 4 ticks), never per tick for everyone.

---

## 5. Lag budget and gates

- `tick.json`: **86** command lines (budget 124) = **51** every-tick (budget: v1.3's 51) + **35**
  slow-gated.
- `grove/tick` every-tick part is unchanged except one added slow-gated call:
  `execute @e[type=orbis:core,scores={o_slow=4}] ~ ~ ~ function grove/deep/tick`.
- The three sleep gates in `grove/gates` are unchanged: `o_z2`/`o_zp` (sands), `o_z3`/`o_z3p`
  (borea), `o_dg`/`o_dgp` (dungeon); `grove/gates` is still 22 lines.
- New slow-gated work: `grove/deep/tick` 217 lines; `sands/tick` 38 -> 40 lines (adds `o_vz2` and
  zone-2 `o_kills`); `borea/tick` 20 -> 22 lines (adds `o_vz3` and `o_kills`); `dungeon/tick`
  unchanged at 146.

---

## 6. Scoreboard objectives added in v1.4

Created as 0 for started players by `/function grove/start` (`NEW_SCORES`):

- Materials / crafting: `o_dusk`, `o_gild`, `o_star`, `o_mined`, `o_orn`, `o_orncd`, `o_crf`,
  `o_craft`, `o_tier`, `o_trades`, `o_lightkit`, `o_deepglow`
- Skills / perks: `o_sl`, `o_sm`, `o_bn`, `o_rd`, `o_pk1`..`o_pk8`
- Achievements: `o_kills`, `o_vz2`, `o_vz3`, `o_acnt`, `o_a1`..`o_a10`

No existing scoreboard objective was renamed or reset. `grove/start` backfills `o_tier`: players
with `o_quest=6` get at least tier 4, otherwise at least tier 1. `/function grove/reset` clears the
new objectives too.

---

## 7. Validation and known limits

- JSON parse and static validator pass (78 functions, 89 JSON files, 2,267 command lines, 123
  objectives, 35 item textures, 79 lang keys, 24 entities, 12 loot tables, old-style execute only,
  no `hasitem`, no `/bossbar`, tick budget checks).
- Simulator: 27 worlds, 0 failed checks - 22 unchanged old scenarios plus 5 new worlds:
  - `deep_mine`: ore payout on all three layers (coin/XP/material curve), ore cooldown,
    block restore, marker cap;
  - `deep_craft`: every recipe success and refusal (materials, coins, lantern kit gate,
    one-time Deepglow, tier never drops, no double pay);
  - `deep_perks`: each of the 8 perks unlocks at 3/6 uses and changes radius/amplifier/cooldown;
  - `deep_achievements`: every achievement triggers once and pays one Deepworks Seal;
  - `deep_start_survival`: `/function grove/start` in an existing v1.3 world keeps all old and
    new scores, tags and progress.
- Not tested in Minecraft Bedrock 1.18.12 in game. Known limits: ore nodes are vanilla blocks in
  the mine walls (breaking one is restored by the next slow tick); the workbench is a player-run
  chat menu (`/function grove/craft`), not a villager NPC; gear is given by `replaceitem` into a
  fixed slot.
