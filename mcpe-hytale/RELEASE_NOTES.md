# Orbis Grove v1.3 — "Frostvault" (MCPE 1.18.12)

Round 3 of the Orbis Grove addon: **zone 3 "Borea"** and a **5-room rework of the Sunken Hall dungeon**. Pure JSON, `min_engine_version [1,18,0]`, no experiments, no scripts, no custom blocks or items, old `execute` only. Zone 1 and zone 2 progress is kept: same scoreboard names, no resets, `/function grove/start` in an existing world keeps everything.

- **Asset:** `OrbisGrove.mcaddon` — **142,950 bytes**, 214 files (`OrbisGrove_BP/` + `OrbisGrove_RP/`), pack version **1.3.0**
- **SHA-256:** `ec70e3291d2817280387d393c84a784fdec7672be15cca95dc69f57c46e5bccd`
- **Build:** 69 functions, 89 JSON, 1,462 command lines, 24 entities, 12 loot tables, 29 item textures, 73 lang keys, 85 objectives

## Zone 3: Borea

- Cold highland north of the Grove, built by `/function grove/start` from vanilla blocks only (snow, `snow_layer`, packed ice, ice, stone, spruce). Own camp: campfire, Yrsa's blue tent, Skadi's awning.
- **Travel:** Sands Wayfinder at the grove gate now offers **[Travel: Borea]** next to **[Travel: Howling Sands]**; `/function grove/travel/borea` lands at `(0,101,-36)`; `/function grove/travel/camp` returns. Existing wayfinder travel unchanged.
- **3 new mobs (original code pixel art, capped and culled):**
  - **Frost Leaper** — fast leaping frost mob, hostile, HP 24, atk 3, speed 0.46, cap 6.
  - **Ice Warden** — heavy shielded brute, hostile, HP 70, atk 6, knockback resistance 0.9, Resistance III shield refreshed while unbroken; **Frost Rend** (or raw force) shatters it (`orbis_shbroken`). Cap 4.
  - **Snow Strider** — neutral ice creature, HP 45, atk 4, fights back only. Barter: 3 Frost Motes → 40 coins. Cap 4.
- **Camp NPCs:**
  - **Frostsage Yrsa** `(-4,101,-40)` — 3-step chain into the dungeon: slay 5 Frost Leapers (one-time, +45 coins, +3 Combat XP) → collect 8 Frost Motes (one-time, +70 coins, +4 Combat XP) → **Frost Key**. Turn-ins cannot be farmed by restarting or re-accepting.
  - **Frost Trader Skadi** `(4,101,-40)` — 5 goods, all priced above zone 2: **Rimecleaver** 320 coins (tier-4 blade, `netherite_axe` Unbreaking III + Sharpness III, unlocks Frost Rend), **Frostguard Leggings** 180 (`slot.armor.legs`), **Frostberry Tonic** 45 (Regeneration II + Resistance), **Frostlight Lantern Kit** 60 (4 lanterns + 16 torches), **Heartstone** 2 Warden's Hearts + 150 coins.
- **Frost Rend** (`/function grove/skills/rend`, cd 200 ticks): Instant Damage II to ice wardens within 6 blocks and shatters their shield.

## Sunken Hall: 5-room dungeon rework

- **Rooms:** entrance (`x 20..25, z −3..3`) → north and south side rooms (`z −13..−5`, `5..13`), each with a 3-mob pack (2 leapers + 1 warden) and a chest (25 coins, Combat XP, Frost Motes, Golden Apple — once per player, locked while the pack lives) → key room (`x 27..29`) whose 3 guardians drop the **Frost Key** → arena door (`x=30`) → arena (`x 31..47`).
- **Arena door** (`/function grove/dungeon/door`): refuses with a clear message ("frozen shut… Frost Key… key room… Yrsa") when the player has no key; opens (`fill air`) with the key.
- **3 waves before the boss:** wave 1 = 3 leapers, wave 2 = 2 leapers + 1 warden, wave 3 = 2 leapers + 2 wardens. A `[Wave n/3]` line is written in the dungeon HUD (actionbar), which never overlaps the zone-1 quest step or the hunt line. Varthen wakes when wave 3 is cleared.
- **Varthen, Grove Warden:** quake slam every 35 slow ticks (Instant Damage I in 5 blocks, warning first), 2 capped scout adds every 70 slow ticks (max 4). Boss defeat gives the unchanged v1.2 reward (+120 coins, +3 tokens, Warden's Edge, +3 Combat XP) + 1 Warden's Heart and places the final chest.
- **Final reward chest** `(44,101,0)`: **first clear** (one-time per player) +100 coins, +2 tokens, +2 Combat XP, 1 Warden's Heart, 2 Frost Motes, 1 Golden Apple; **repeat** +35 coins, +1 Combat XP, 1 Frost Mote. Claiming re-arms the arena for another run.
- **Hard caps:** arena adds 4 leapers + 3 wardens; whole hall 10 leapers + 6 wardens; scout adds 4. Leaving the hall or dying clears every dungeon mob (`orbis_dg`), resets the waves and flags, and keeps key/chest/door progress.

## Lag budget and sleep gates

| Measure | v1.2 | v1.3 |
| --- | --- | --- |
| `grove/tick` lines (budget 124) | 123 | **85** |
| Every-tick lines (budget 66 = v1.2) | 66 | **51** |
| Slow-gated lines (`o_slow=4`) | 57 | **34** |

- **Zone 2 gate:** `o_z2` (player) / `o_zp` (core), r38 around `(86,101,0)` — unchanged.
- **Zone 3 gate:** `o_z3` (player) / `o_z3p` (core), r34 around `(0,101,-52)`.
- **Dungeon gate:** `o_dg` (player) / `o_dgp` (core), r22 around `(34,101,0)`.
- One slow-gated line calls `grove/gates` (22 lines). It sets each flag from its own position check and calls `grove/sands/tick` (38 lines), `grove/borea/tick` (20) or `grove/dungeon/tick` (146) only when its own core flag is 1. Zone 2, zone 3 and the dungeon never wake each other; the dungeon tick only runs while a player is inside the hall. `tick.json` lists only `grove/tick`.

## Validation

- JSON parse + static validator (`build_orbis.py`): **VALIDATION PASSED** — manifests `format_version 2`, `[1,18,0]`, version `[1,3,0]`; no experiments/scripts/hasitem/bossbar/custom blocks or items; old-style `execute` only; 89 JSON, 69 functions, 1,462 command lines, 24 entities BP↔RP, 12 loot tables, 24 entity + 29 item textures, 73 lang keys; tick and gate budgets checked.
- Headless simulator (`sim_orbis.py`): **SIMULATION PASSED — 22 worlds, 0 failed checks**, including new worlds for the zone-3 chain, the trader, the dungeon key refusal, the 3 waves, the chest, the `o_z3` sleep gate and the caps, plus all v1, v1.1 and v1.2 scenarios.
- The workflow rebuilds the addon and checks that the downloaded release asset is byte-identical to the local build (142,950 bytes, SHA-256 `ec70e3291d2817280387d393c84a784fdec7672be15cca95dc69f57c46e5bccd`).
- `orbis-v1`, `orbis-v1.1`, `orbis-v1.2`, `latest`, `native-v3` and the Swift wrapper (`ios.yml`, `OrbisGrove` app sources) are untouched.

## Untested in game

Nothing here was run inside Minecraft. Not yet checked on the iPad: importing 1.3.0 over an older world, the Borea terrain fills and the 5-room hall rebuild, the 5 new entity models/AI and 7 new item icons/names, `slot.armor.legs`, Frost Rend on tagged wardens, nested `grove/gates` calls and dungeon leave cleanup on real death/disconnect, the key-room drop and shared key, the arena door fill, wave pacing and `[Wave n/3]` HUD vs quest/hunt lines, Varthen timings, the final chest claim/re-arm, sounds, particles and FPS. Full checklist: README section 12.

## Previous releases (untouched)

- `orbis-v1.2` "Howling Sands" — 106,230 bytes, sha256 `013da658134a12e41381db765ec9e8410698f4b2485c482c45950b0bbb69741f`
- `orbis-v1.1` "Camp Life", `orbis-v1` v1.0.0, `native-v3`, `latest`

Full docs: [README.md](https://github.com/9hpcj25ckb-hash/freebuff-lite/blob/main/mcpe-hytale/README.md) · [docs/FROSTVAULT.md](https://github.com/9hpcj25ckb-hash/freebuff-lite/blob/main/mcpe-hytale/docs/FROSTVAULT.md)
