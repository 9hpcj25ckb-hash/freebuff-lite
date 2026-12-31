# Orbis Grove v1.4 - "Deepworks"

**MCPE 1.18.12 addon (pure JSON, min_engine_version 1.18.0, no experiments, no scripts)**

Deepworks is the systems round: a command-built mine with three depth layers under the Grove, a
workbench that turns ore and coins into gear, two unlockable perks for each of the four skills,
and ten achievements with one-time rewards. Everything from v1.0 to v1.3 still works, and
`/function grove/start` in an existing world keeps all your progress (same scoreboards, no resets).

---

## 1. The Deepworks mine

A covered stair at the south-east of the Grove camp `(10,101,10..12)` leads down to three lit
halls, one per depth layer. Deeper layers pay more:

| Depth layer | Floor y | Ore block | Named material | Coins | Mining XP |
|---|---|---|---|---|---|
| 1 - Shallow | 86 | `iron_ore` | Duskiron Ore (`raw_iron`) | +3 | +1 |
| 2 - Mid | 78 | `gold_ore` | Gildstone Ore (`raw_gold`) | +6 | +2 |
| 3 - Deep | 70 | `diamond_ore` | Starstone (`diamond`) | +12 | +3 |

- 6 two-block veins (2 per layer) = **12 ore nodes**. The ore marker cap is 12.
- Mining uses only old-style commands: a slow-tick position check drops a scoreboard marker on a
  nearby player (`o_orn` = node index, capped at 12), then a `detect ... air 0` line pays out,
  restores the ore block and starts a short ore cooldown (`o_orncd`, 4 slow ticks). No custom blocks.
- Duskiron / Gildstone / Starstone count as Mining XP (`o_mxp`) and their layer counters (`o_dusk`,
  `o_gild`, `o_star`) are the workbench currencies: ore goes straight into the existing coin and
  material flow. Ore nodes live in the mine walls; the hall next to each vein is open so you can
  stand next to the ore and break it.

## 2. Deepworks Workbench

A `crafting_table` station with a post stands in camp at `(12,101,8)`, beside the mine entrance.
Open it with `/function grove/craft` (or stand near it for a prompt). The six recipes:

| Recipe | Cost | Result |
|---|---|---|
| Tier 1 -> 2: Groveborn Blade | 2 Duskiron + 40 coins | `iron_sword`, Unbreaking III, Sharpness I |
| Tier 2 -> 3: Sandreaver | 2 Duskiron + 2 Gildstone + 120 coins | `diamond_axe`, Unbreaking III, Sharpness II |
| Tier 3 -> 4: Rimecleaver | 2 Gildstone + 3 Starstone + 180 coins | `netherite_axe`, Unbreaking III, Sharpness III, unlocks Frost Rend |
| Deepforge Cuirass (new armor) | 4 Duskiron + 2 Gildstone + 100 coins | `diamond_chestplate` in the chest slot |
| Deepcore Pickaxe (new tool) | 2 Duskiron + 1 Starstone + 80 coins | `diamond_pickaxe`, Unbreaking III, Efficiency III |
| Deepglow Lantern Kit (lantern upgrade, one-time) | 2 Gildstone + 1 Starstone + 90 coins, needs Skadi's Frostlight Lantern Kit | 8 lanterns + 32 torches + Night Vision 2 min |

- Every recipe checks each material and the coin cost against your scoreboard and **refuses cleanly
  with a message that names what is short and how much it costs**.
- Anti-farm: the recipe runs through a scratch flag (`o_crf`) and pays exactly once per click; the
  received item goes to a fixed slot (`replaceitem`), so re-clicking cannot stack rewards. Blade
  tiers only move up (`o_tier` never drops), and the tier-4 blade/dungeon lantern upgrade is a
  one-time `o_deepglow` flag. Restarting (`/function grove/start`) does not reset any of it.
- Tier-4 weapons bought from traders (Skadi's Rimecleaver, the dungeon Warden's Edge) also set
  `o_tier=4`, so either path unlocks the tier-4 achievement.

## 3. Skill perks (2 per skill)

Each skill now has two perks. Perks unlock permanently from a scoreboard counter of successful
uses: 3 uses for the first perk, 6 for the second. Unlock messages appear in chat, the state is
listed in `/function grove/skills` and the Field Guide, and the flags (`o_pk1..o_pk8`) survive
`/function grove/start` and restarts.

| Skill | Perk 1 (3 uses) | Perk 2 (6 uses) |
|---|---|---|
| Orbis Slash (`o_sl`) | Wide Slash: radius 6 -> 8 | Keen Slash: Instant Damage II -> III |
| Trork Slam (`o_sm`) | Earthshaker: radius 5 -> 7 | Quick Slam: cooldown 12 s -> 8 s |
| Nature's Boon (`o_bn`) | Deep Boon: regeneration 6 -> 10 s, absorption 12 -> 18 s | Quick Boon: cooldown 20 s -> 14 s |
| Frost Rend (`o_rd`) | Wide Rend: radius 6 -> 9 | Bitter Rend: damage II -> III, cooldown 10 s -> 7.5 s |

All effects are old-style commands (`execute`, `effect`, particles, sounds) only. The perk checks
run on the slow clock inside `grove/deep/tick`.

## 4. Achievements

Ten achievements tracked by one scoreboard objective set (`o_a1..o_a10`, total in `o_acnt`). Open
`/function grove/achievements` to see every achievement, whether it is claimed, and your total;
the Field Guide shows the total count line too. Each pays **1 Deepworks Seal** (`gold_ingot`,
named) once:

| Achievement | Trigger |
|---|---|
| First Blood | Slay your first monster (`o_kills`) |
| Boss Breaker | Defeat Varthen or the Dune Wyrm |
| Three Zones | Visit Howling Sands and Borea |
| Hall Cleared | Claim the Sunken Hall first clear |
| Good Customer | Buy from any trader |
| Tier-4 Weapon | Forge or buy a tier-4 blade |
| Deep Delver | Mine Starstone in the deep layer |
| Pick to Stone | Mine your first ore |
| Frostsmith | Forge the Frost Key |
| Deepworks Smith | Craft any workbench recipe |

All achievement checks are slow-gated in `grove/deep/tick` (1 of 4 game ticks), never per tick
per player.

## 5. Lag budget and gates

- `tick.json`: 124 command lines or fewer - **86 lines** (51 every-tick + 35 slow).
- Every-tick lines: **51** (same as v1.3, budget 51).
- All three sleep gates stay exactly as they were: `o_z2`/`o_zp` (sands), `o_z3`/`o_z3p`
  (borea), `o_dg`/`o_dgp` (dungeon), and the gate line count is unchanged at 22.
- Every new mining, crafting, perk and achievement check lives in ONE slow-gated call:
  `execute @e[type=orbis:core,scores={o_slow=4}] ~ ~ ~ function grove/deep/tick`
  (1 of 4 game ticks, never every tick for everyone).

## 6. Upgrade notes

- Existing worlds: run `/function grove/start`. It keeps every score and tag and adds the new
  objectives at 0, builds the mine and workbench, and backfills `o_tier` from your progress
  (quest 6 -> tier 4, otherwise at least tier 1).
- `/function grove/reset` also clears the new v1.4 objectives.

## 7. Validation

- JSON parse + static validator: 78 functions, 89 JSON files, 2,267 command lines, 123 objectives,
  35 item textures, 79 lang keys, 24 entities, 12 loot tables, old-style execute only.
- Simulator: 27 worlds, 0 failed checks (all v1.0-v1.3 scenarios unchanged plus mine/depth ore,
  every recipe success and refusal, every perk unlock, every achievement trigger and
  `/function grove/start` survival in an existing world).
- Release asset `OrbisGrove.mcaddon`: 160,891 bytes, sha256
  `57a156859a449daf71e36f4dc557a9f87f2b1cc935ad867ef8ac71e48c9c9655`.
- Not tested in Minecraft Bedrock; see `docs/DEEPWORKS.md` for the full reference.
