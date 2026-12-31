# Orbis Grove v1.4 — "Deepworks" (MCPE 1.18.12)

Round 4 of the Orbis Grove addon: a **3-layer mine with ore veins and depth rewards**, a **workbench with 6 recipes**, **2 skill perks per skill** and **10 achievements**. Pure JSON, `min_engine_version [1,18,0]`, no experiments, no scripts, no custom blocks or items, old `execute` only, no `hasitem`, no `/bossbar`. Zone 1, 2 and 3 progress survives: same scoreboard names, no resets, `/function grove/start` in an existing world keeps everything.

- **Asset:** `OrbisGrove.mcaddon` — **160,891 bytes**, 229 files (`OrbisGrove_BP/` + `OrbisGrove_RP/`), pack version **1.4.0**
- **SHA-256:** `57a156859a449daf71e36f4dc557a9f87f2b1cc935ad867ef8ac71e48c9c9655`
- **Build:** 78 functions (69 + 9 new), 89 JSON, 2,267 command lines, 24 entities, 12 loot tables, 35 item textures, 79 lang keys, 123 objectives (85 + 38 new)
- **Full reference:** [docs/DEEPWORKS.md](https://github.com/9hpcj25ckb-hash/freebuff-lite/blob/main/mcpe-hytale/docs/DEEPWORKS.md)

## 1. The Deepworks mine (depth + ore)

- Command-built mine under the Grove, below the zone-1 camp (y=100). Covered stair mouth at **(10,101,10..12)** (camp tree moved off it), 3 enclosed stair tunnels, 3 lit halls: **layer 1 floor y 86**, **layer 2 floor y 78**, **layer 3 floor y 70**. Max distance ~63 blocks from camp (inside the 72-block rescue radius). All vanilla blocks (`fill`/`setblock`), built once by `/function grove/start` (~1.3k lines, zero per-tick cost).
- **6 two-block veins = 12 ore nodes**, hard **marker cap 12** (`ORE_MARKER_CAP`), 2 veins per layer.
- **"Deeper is better" curve:**

| Layer | Floor | Ore block | Named material | Coins | Mining XP | Item |
| --- | --- | --- | --- | --- | --- | --- |
| 1 shallow | y 86 | `iron_ore` | **Duskiron Ore** | +3 | +1 | `raw_iron` |
| 2 mid | y 78 | `gold_ore` | **Gildstone Ore** | +6 | +2 | `raw_gold` |
| 3 deep | y 70 | `diamond_ore` | **Starstone** | +12 | +3 | `diamond` |

- **Break/dig detect, old-style only:** each slow tick (1 of 4) a position check sets a scoreboard marker on a started player within 4 blocks of a node who is not on cooldown (`o_orn=N`, marks cleared at the start of every pass); `execute @a[scores={o_orn=N}] ~ ~ ~ detect <x> <y> <z> air 0 <payout>` pays coins + Mining XP + ore counter + named item + message + sound, sets `o_orncd 4` (0.8 s cooldown), restores the ore block (`setblock`), then clears the marker. Nobody near → pays nobody, ore stays air for the next miner. Materials flow into coins, Mining XP (4 XP = +1 level), inventory items and the ore scores the workbench uses.

## 2. Deepworks Workbench (crafting station)

- Station: `crafting_table` at **(12,101,8)** beside the mine entrance, log post, slow-tick prompt (radius 3) with **[Workbench]** (`/function grove/craft`) and **[Achievements]** buttons.
- **6 recipes**, each checks named materials **and** coins, refuses cleanly with a message when short, and only deducts when it succeeds (`o_crf` scratch flag):

| Recipe | Command | Needs | Coins | Result |
| --- | --- | --- | --- | --- |
| Tier 1 → 2: **Groveborn Blade** | `grove/craft/tier2` | 2 Duskiron | 40 | `iron_sword` U3 + Sharp I (main hand), tier 2 |
| Tier 2 → 3: **Sandreaver** | `grove/craft/tier3` | 2 Duskiron + 2 Gildstone | 120 | `diamond_axe` U3 + Sharp II, tier 3 |
| Tier 3 → 4: **Rimecleaver** | `grove/craft/tier4` | 2 Gildstone + 3 Starstone | 180 | `netherite_axe` U3 + Sharp III, unlocks **Frost Rend**, tier 4 |
| **Deepforge Cuirass** (new armor) | `grove/craft/cuirass` | 4 Duskiron + 2 Gildstone | 100 | `diamond_chestplate` (`slot.armor.chest`) |
| **Deepcore Pickaxe** (new tool) | `grove/craft/pickaxe` | 2 Duskiron + 1 Starstone | 80 | `diamond_pickaxe` U3 + Efficiency III |
| **Deepglow Lantern Kit** (lantern kit upgrade) | `grove/craft/deepglow` | 2 Gildstone + 1 Starstone + Skadi's Frostlight Lantern Kit (`o_lightkit=1`) | 90 | +8 lantern, +32 torch, Night Vision 120 s — **one-time** (`o_deepglow 1`) |

- Refusals: `Not enough Duskiron Ore / Gildstone Ore / Starstone`, `Not enough coins`; Deepglow adds "already yours" (one-time) and "do not own a Frostlight Lantern Kit" (no kit). Nothing is deducted or given on a refusal.
- **Not farmable:** spam-clicking refuses once resources are gone (single payout under `ok`, each deduction selector-gated on `o_crf=1` + its own resource); `/function grove/start` keeps ore, craft count, tier and Deepglow state, so restarting never refills; Deepglow refuses on `o_deepglow=1` regardless of materials. Trader blades also set the blade tier (upwards only); `grove/start` backfills finished v1.3 players (quest 6) to tier 4 and everyone else to tier 1.

## 3. Skill perks (2 per skill, 8 total)

Unlocked by successful uses of each skill: **3 uses → perk 1, 6 uses → perk 2** (slow-gated unlock checks). Real effects via old-style `effect`/`particle`/`playsound` only (per-combination selectors).

| Skill | Perk 1 (3 uses) | Perk 2 (6 uses) |
| --- | --- | --- |
| **Orbis Slash** | Wide Slash: radius 6 → **8** | Keen Slash: Instant Damage II → **III** |
| **Trork Slam** | Earthshaker: radius 5 → **7** | Quick Slam: cooldown 240 → **160** ticks |
| **Nature's Boon** | Deep Boon: Regeneration 6 → **10 s**, Absorption 12 → **18 s** | Quick Boon: cooldown 400 → **280** ticks |
| **Frost Rend** | Wide Rend: radius 6 → **9** | Bitter Rend: Instant Damage II → **III**, cooldown 200 → **150** ticks |

- Unlocked state shown with `§a+` / `§8-` lines in `/function grove/skills` and `/function grove/guide`; `[Perk unlocked]` message + sound on unlock. Flags `o_pk1..o_pk8` and counters `o_sl/o_sm/o_bn/o_rd` survive `/function grove/start` and restarts.

## 4. Achievements (10, one-time)

Flags `o_a1..o_a10` + total `o_acnt`; menu `/function grove/achievements`; checks in the slow-gated deep tick only. Each pays **1 Deepworks Seal** (`gold_ingot`, named) once and adds 1 to the total.

1. **First Blood** — first monster kill (`o_kills=1..`, fed by zone-1/2/3 slow ticks)
2. **Boss Breaker** — defeat Varthen (`o_quest=6`) or the Dune Wyrm (`o_zws=2`)
3. **Three Zones** — visit Howling Sands and Borea (`o_vz2=1,o_vz3=1`, set by the zone ticks)
4. **Hall Cleared** — Sunken Hall final chest (`o_dfc=1`)
5. **Good Customer** — any trader purchase or workbench craft (`o_trades=1..`)
6. **Tier-4 Weapon** — Rimecleaver / Warden's Edge (`o_tier=4..`)
7. **Deep Delver** — mine Starstone in the deep layer (`o_star=1..`)
8. **Pick to Stone** — mine any ore (`o_mined=1..`)
9. **Frostsmith** — obtain the Frost Key (`o_fkey=1`)
10. **Deepworks Smith** — any workbench recipe (`o_craft=1..`)

Guide total line: `Achievements: <o_acnt>/10 unlocked`; menu total line and summary in `/function grove/menu`.

## 5. Lag budget and sleep gates

| Measure | v1.2 | v1.3 | v1.4 |
| --- | --- | --- | --- |
| `grove/tick` lines (budget 124) | 123 | 85 | **86** |
| Every-tick lines (budget 51 = v1.3) | 66 | 51 | **51** (unchanged) |
| Slow-gated lines (`o_slow=4`) | 57 | 34 | **35** |

- **All three sleep gates unchanged** (`grove/gates`, 22 lines): `o_z2`/`o_zp` (r38 around 86,101,0), `o_z3`/`o_z3p` (r34 around 0,101,-52), `o_dg`/`o_dgp` (r22 around 34,101,0); `sands/tick` 40 (was 38: +`o_vz2`, `o_kills`), `borea/tick` 22 (was 20: +`o_vz3`, `o_kills`), `dungeon/tick` 146 (unchanged).
- The mining/crafting/perk/achievement checks live in **`grove/deep/tick` (217 lines)**, called from **one** new slow-gated core line in `grove/tick`: `execute @e[type=orbis:core,scores={o_slow=4}] ~ ~ ~ function grove/deep/tick`. It runs **1 of 4 ticks**, never every tick for everyone, and never wakes the gates. `tick.json` still lists only `grove/tick`.

## 6. Wiring, items, validation

- **Wiring:** welcome text (first-join + `grove/start`), Grove Guide (new mine/workbench/perks/achievements section + locked/unlocked perk lines + achievements total), menu (Deepworks line, buttons, achievement/tier/ore summary), README changelog and new `docs/DEEPWORKS.md`.
- **New names/textures:** Duskiron Ore, Gildstone Ore, Starstone, Deepforge Cuirass, Deepcore Pickaxe, Deepworks Seal — 6 new original 16×16 pixel-art icons in `orbis_art_deep.py`; blocks `iron_ore`, `gold_ore`, `diamond_ore`, `crafting_table`; enchant `efficiency`.
- **Static validation** (`build_orbis.py`): **VALIDATION PASSED** — 89 JSON, 78 functions, 2,267 command lines, 123 objectives, 79 lang keys, 35 item textures, 24 BP↔RP entities, 12 loot tables; no experiments/scripts/hasitem/bossbar/custom blocks or items; old-style `execute` only (incl. `detect`); tick/gate/nested-function budgets and all Deepworks invariants (ore cap, 12 marker+detect+restore sets, increasing curve, perk thresholds, achievement rewards, recipe scratch flag/refusals/deductions, start creates new scores with `add … 0` and builds mine/workbench, guide/menu wiring).
- **Headless simulator** (`sim_orbis.py`): **SIMULATION PASSED — 27 worlds, 0 failed checks** (22 v1–v1.3 worlds unchanged + 5 new Deepworks worlds: mine/depth/cooldown/restore, all 6 recipes success + refusal + spam/restart + one-time deepglow, all 8 perk unlocks + effect differences + menus + start survival, all 10 achievement triggers + one-time + menu/guide totals, v1.3-world `grove/start` survival + tier backfill + reset). The sim now tracks placed blocks, old-style `detect`, effect durations.
- **Previous releases untouched:** `orbis-v1`, `orbis-v1.1`, `orbis-v1.2`, `orbis-v1.3`, `latest`, `native-v3`, the Swift wrapper and `ios.yml`. The workflow rebuilds the addon and the release asset must match the local build byte-for-byte (160,891 bytes, SHA-256 `57a156859a449daf71e36f4dc557a9f87f2b1cc935ad867ef8ac71e48c9c9655`).

## 7. Untested in game

Nothing here was run inside Minecraft. Not yet checked on the iPad: importing 1.4.0 over a v1.3 world; the mine fills and stair tunnels on real terrain; real block-breaking timing for `detect … air` payout + `setblock` restore; workbench station and prompt radius; `replaceitem`/enchant results (Sharpness on axes, Efficiency on the pickaxe, chest slot); Night Vision duration; real achievement firing (kills, chest, quest states); perk damage/radius/cooldown feel; chat length of the guide/skills text; FPS on the 2 GB iPad with the extra slow-tick lines. Full checklist: README section 12 and [docs/DEEPWORKS.md](https://github.com/9hpcj25ckb-hash/freebuff-lite/blob/main/mcpe-hytale/docs/DEEPWORKS.md).

## Previous releases (untouched)

- `orbis-v1.3` "Frostvault" — 142,950 bytes, SHA-256 `ec70e3291d2817280387d393c84a784fdec7672be15cca95dc69f57c46e5bccd`
- `orbis-v1.2` "Howling Sands" — 106,230 bytes, SHA-256 `013da658134a12e41381db765ec9e8410698f4b2485c482c45950b0bbb69741f`
- `orbis-v1.1` "Camp Life", `orbis-v1` v1.0.0, `native-v3`, `latest`

Full docs: [README.md](https://github.com/9hpcj25ckb-hash/freebuff-lite/blob/main/mcpe-hytale/README.md) · [docs/DEEPWORKS.md](https://github.com/9hpcj25ckb-hash/freebuff-lite/blob/main/mcpe-hytale/docs/DEEPWORKS.md) · [docs/FROSTVAULT.md](https://github.com/9hpcj25ckb-hash/freebuff-lite/blob/main/mcpe-hytale/docs/FROSTVAULT.md)
