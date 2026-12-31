# Orbis Grove v1.3 "Frostvault" — Borea (zone 3) and the Sunken Hall dungeon rework

Detailed reference for v1.3. The main README has the overview, changelog and validation report.
Minecraft Bedrock 1.18.12, pure JSON, `min_engine_version [1,18,0]`, old `execute` only.

## 1. Sleep gates: zone 2, zone 3 and the dungeon

`grove/tick` (85 lines = 51 every-tick + 34 slow-gated) calls `grove/gates` from **one** slow-gated line:

```
execute @e[type=orbis:core,scores={o_slow=4}] ~ ~ ~ function grove/gates
```

`grove/gates` (22 lines, 1 of 4 ticks, executor = Grove Core) recomputes all three gates from position checks, then calls each zone tick only when its own flag is 1:

| Region | Player flag | Position check (started players) | Core flag | Tick called (only when core flag 1) |
| --- | --- | --- | --- | --- |
| Zone 2 Howling Sands | `o_z2` | `x=86,y=101,z=0,r=38` | `o_zp` | `execute @s[scores={o_zp=1}] ~ ~ ~ function grove/sands/tick` (38 lines) |
| Zone 3 Borea | `o_z3` | `x=0,y=101,z=-52,r=34` | `o_z3p` | `execute @s[scores={o_z3p=1}] ~ ~ ~ function grove/borea/tick` (20 lines) |
| Dungeon Sunken Hall | `o_dg` | `x=34,y=101,z=0,r=22` | `o_dgp` | `execute @s[scores={o_dgp=1}] ~ ~ ~ function grove/dungeon/tick` (146 lines) |

- Every tick starts by clearing `o_z2`/`o_z3`/`o_dg` for started players and `o_zp`/`o_z3p`/`o_dgp` on the core, then sets each flag from its own check. Zone 2 never sets `o_z3p`, zone 3 never sets `o_zp`, the dungeon never sets either: **the three regions never wake each other**.
- Nothing in `grove/gates`, `grove/sands/*`, `grove/borea/tick` or `grove/dungeon/*` is in `tick.json`; it lists only `["grove/tick"]`.
- Validator: every-tick budget 66 (v1.2 value); `grove/tick` must contain the single `grove/gates` call and must not compute `o_z2/o_z3/o_dg` itself; `grove/gates` must contain the exact gate lines and calls; each call may depend only on its own flag; zone ticks must not re-check `o_slow`.
- When the dungeon is left or the player dies (`o_dgp=0,o_dgact=1`) `grove/gates` clears it: kills `tag=orbis_dg`, `orbis:varthen`, arena `trork_scout`s, resets core `o_dwv 0`, `o_bact 0`, `o_adds 0`, `o_dgact 0`. Player key/chest flags (`o_fkey`, `o_dc1`, `o_dc2`, `o_dfc`) are kept, and the opened door (`o_door`) stays open.
- The zone-1 HUD (6 quest lines) and the Varthen banner skip `o_z3=1,o_dg=1`; the zone-3 and dungeon HUD skip `o_hunt=1`; the hunt line wins; the rescue line skips `o_z2=1,o_z3=1`.

## 2. Zone 3 — Borea

Cold highland north of the Grove, built by `/function grove/start` with vanilla blocks only (snow, `snow_layer`, packed ice, ice, stone, spruce logs/leaves, wool, planks, chest).

| Area | Coordinates | Details |
| --- | --- | --- |
| Build volume | x −24..24, z −74..−32, y 100..110, floor/walk y=100/101 | 2 air fills, snow floor fill, packed-ice road `x −1..1, z −74..−32`, camp plaza `x −8..8, z −42..−34` |
| Rim | all four edges | 2-high `packed_ice` walls at x=±24 and z=−74/−32 |
| Pond, outcrops, spruces | pond `x 12..18, z −66..−60` (`ice`); outcrops at `(-18,-70) (-12,-48) (-20,-36) (10,-64) (18,-36)` (stone + snow layer); ice spires `(-22,-54) (-21,-66) (22,-48)`; 6 snow spruces | cover + landmarks |
| Camp | campfire `(0,100,-38)`, log seats, waystones `(±3,101..102,-34)` | Yrsa's blue tent `x −8..0, z −44..−36`; Skadi's ice-blue awning `x 1..9, z −44..−36`; counter planks `(2..6,101,-38)` |
| NPCs | Frostsage Yrsa `(-4,101,-40)`; Frost Trader Skadi `(4,101,-40)` | quest chain / shop |
| Spawns | 5 Frost Leapers `(-12,-56) (10,-58) (-6,-66) (14,-68) (2,-71)`; 2 Ice Wardens `(-16,-64) (16,-54)`; 2 Snow Striders `(-14,-46) (12,-44)` | all inside the gate sphere (centre `0,101,-52`, r 34) |

**Travel:** Sands Wayfinder at the grove gate `(-12,101,-3)` now offers `[Travel: Howling Sands]` **and** `[Travel: Borea]`; prompt in `grove/tick` and `grove/menu`/`grove/guide` add the button. `/function grove/travel/borea` teleports to `(0,101,-36)` yaw 180, sets `o_z3=1`, `o_z2=0`, adds missing zone-3 scores as 0, title "Borea / Zone 3 - Frostvault highlands". `/function grove/travel/camp` clears `o_z2`, `o_z3`, `o_dg` and teleports to `(0,101,7)`. `/function grove/travel/sands` still lands at `(66,101,0)` and now also clears `o_z3`, `o_dg`.

**Mobs (original art, capped, culled by `grove/borea/tick` only while `o_z3p=1`):**

| Mob | HP | Atk | Speed | Behaviour | Caps | Loot |
| --- | --- | --- | --- | --- | --- | --- |
| `orbis:frost_leaper` | 24 | 3 | 0.46 | Fast leaping frost mob, hostile, knockback resistance 0.1 | 6 (`o_zfl=7..` culls one) | Snowball 1–2 (`snowball`), gold nuggets 1–3 |
| `orbis:ice_warden` | 70 | 6 | 0.16 | Heavy shielded brute, hostile, knockback resistance 0.9; shield = Resistance III (`resistance 8 2 true`) refreshed every Borea tick while `tag=!orbis_shbroken` | 4 (`o_ziw=5..`) | Snowball 2–3, gold nuggets 3–5 |
| `orbis:snow_strider` | 45 | 4 | 0.28 | Neutral ice creature: no target behaviour, fights back when hurt, bartered with | 4 (`o_zss=5..`) | — |

- **Frost Mote credit:** `o_zfd = o_zfp − o_zfl` after counts/culls; each point is added to `o_fm` for players with `o_on=1,o_z3=1,o_z3q=2`; then `o_zfp = o_zfl`. One Frost Leaper outside Borea (e.g. in the dungeon) never counts.
- **Frost Rend** (`/function grove/skills/rend`, unlocked by the Rimecleaver tag `orbis_skill_rend`, cd `o_cdrend` 200 ticks): `effect @e[type=orbis:ice_warden,r=6] instant_damage 1 1 true` (Instant Damage II = 12), adds `orbis_shbroken` to unbroken wardens in 6 blocks (their shield is not refreshed while shattered), particle + sound.
- **Snow Strider barter** (`/function grove/borea/trade` → `/function grove/borea/trade/motes`): a temporary tag `orbis_strider_near` is set when a Snow Strider is within 6 blocks; 3 Frost Motes → 40 coins; refused far away or under 3 motes; the tag is removed at the end of both functions.
- **Zone-3 HUD** (written by `grove/borea/tick`, `o_z3=1,o_hunt=0`): step 1 "Slay the 5 Frost Leapers…", step 2 "Frost Motes: n/8…", step 3 "Frost Key forged! Enter the Sunken Hall…".

**Frostsage Yrsa (`grove/borea/npc/yrsa`, `yrsa_accept`, `yrsa_step1`, `yrsa_step2`, `yrsa_leapers`)** — 3-step chain feeding the dungeon, one-time per player (scores `o_z3q`, `o_z3c`, `o_fm`, `o_fkey`; restart never resets them):

| Step | Condition | Turn-in | Reward |
| --- | --- | --- | --- |
| 0 → 1 | `yrsa_accept` (`o_z3q=0`) | — | `o_z3q 1` |
| 1 → 2 | `o_z3q=1,o_z3c=0` (core `o_zfl` copied into `o_z3c` by `yrsa_*` and on dialog) | `yrsa_step1` | +45 coins, +3 Combat XP |
| 2 → 3 | `o_z3q=2,o_fm=8..` | `yrsa_step2`: −8 `o_fm`, `iron_nugget` (Frost Key), `o_fkey 1` | +70 coins, +4 Combat XP, **Frost Key** |

`yrsa_leapers` works only on step 2 with `o_z3c≤2` and summons 3 Frost Leapers at `(2,101,-64) (-10,101,-66) (12,101,-68)`.

**Frost Trader Skadi (`grove/borea/npc/skadi`) — 5 goods, all priced above zone 2:**

| Good | Price | Effect |
| --- | --- | --- |
| **Rimecleaver** (tier-4 blade) | 320 coins | `netherite_axe` main hand, Unbreaking III + Sharpness III, tag `orbis_skill_rend` unlocks Frost Rend |
| **Frostguard Leggings** (legs armor) | 180 coins | `iron_leggings` in `slot.armor.legs` (main hand kept) |
| **Frostberry Tonic** (frost consumable) | 45 coins | `sweet_berries` + Regeneration II 8 s + Resistance 30 s at purchase |
| **Frostlight Lantern Kit** (dungeon light) | 60 coins | `lantern` ×4 + `torch` ×16 |
| **Heartstone** (from the dungeon boss drop) | 2 Warden's Hearts + 150 coins | `emerald` ×1; uses scratch flag `o_wkc` so a stale flag can never buy it free |

Prices above zone 2: 320 > 240, 180 > 140, 45 > 35, 60 > 25/20; Heartstone consumes the Varthen/chest drop `o_wh`.

## 3. Sunken Hall — 5-room dungeon rework

Zone 1 hall `x 20..48, z −14..14` (floor y=100, roof y=107) rebuilt by `/function grove/start`:

| Room | Coordinates | Contents |
| --- | --- | --- |
| Entrance | x 20..25, z −3..3 | quest step 4 → 5 trigger at `(25,101,0)` r4; doorway to the key room at `x=26, z −1..1`; side-room doorways at `z=±4, x 22..23` |
| North side room | x 20..25, z −13..−5 | pack `(22,-9) (23,-12)` leapers + `(21,-10)` warden, `tag=orbis_dp1`; chest `(22,101,-11)` |
| South side room | x 20..25, z 5..13 | pack `(22,9) (23,12)` leapers + `(21,10)` warden, `tag=orbis_dp2`; chest `(22,101,11)` |
| Key room | x 27..29, z −4..4 | guardians `(28,-3) (28,3)` leapers + `(29,0)` warden, `tag=orbis_dkey` |
| Arena door | wall `x=30` (kept), doorway `z −1..1` frozen `stonebrick 2` | `grove/dungeon/door`: needs `o_fkey=1` |
| Arena | x 31..47, z −14..14 | packed-ice centre `(39..41,100,−1..1)`, pillars `(34,±9) (46,±9)`; Varthen `(40,101,0)`; scout adds `(33,101,±9)`; final chest `(44,101,0)` |

New walls added by start: `fill 26 101 -13 26 106 13 stonebrick 0` + doorway `fill 26 101 -1 26 102 1 air`; `fill 20 101 -4 25 106 -4 stonebrick 0` + `fill 22 101 -4 23 102 -4 air`; `fill 20 101 4 25 106 4 stonebrick 0` + `fill 22 101 4 23 102 4 air`. Interior glowstone at y=106: `(22,-9) (22,9) (28,0) (36,0) (44,0)`.

**`grove/dungeon/tick` (146 lines) order** (executor = core, only while `o_dgp=1`, 1 of 4 ticks):
1. Counts: `o_cboss` (varthen), `o_dl`/`o_di` (`tag=orbis_dadd`), `o_dpl`/`o_dpi` (`tag=orbis_dg`), `o_dk` (`orbis_dkey`), `o_p1`/`o_p2` (`orbis_dp1`/`dp2`). Hard culls: arena adds max 4 leapers (`o_dl=5..`), 3 wardens (`o_di=4..`); whole hall max 10 leapers (`o_dpl=11..`), 6 wardens (`o_dpi=7..`) — one cull each per slow tick.
2. Key drop (`o_dgact=1,o_dk=0`): title, message, `give iron_nugget`, sound, `o_fkey 1` for players inside without the key.
3. Side chests: pack dead (`o_p1=0`/`o_p2=0`) and player within r3 of the chest with `o_dc1=0`/`o_dc2=0` → +25 coins, +1 Combat XP, `snowball` ×2, `golden_apple` ×1, sound, flag set last (once per player, survives restart).
4. Boss defeat (`o_bact=1,o_cboss=0`): quest-5 reward unchanged from v1.2 (title, message, +120 coins, +3 tokens, +3 Combat XP, Warden's Edge `netherite_sword` Unbreaking III + Sharpness II, `o_quest 6`), +1 `o_wh` (Warden's Heart) for everyone inside, kills arena adds/scouts, `setblock 44 101 0 chest`, `o_dwv 5`, `o_adds 0`, `o_bact 0` last.
5. Final chest (`o_dwv=5`, player at `(44,101,0)` r3): repeat block first (`o_dfc=1`: +35 coins, +1 Combat XP, 1 Frost Mote item), then first block (`o_dfc=0`: +100 coins, +2 tokens, +2 Combat XP, +1 Warden's Heart, 2 Frost Mote items, a Golden Apple, `o_dfc 1` last); then any claim re-arms the arena (`o_dwv 0`, chest → air) and wave 1 starts in the same tick.
6. Waves (highest state first, one advance per slow tick): wave 1 (`o_door=1,o_dwv=0`) 3 leapers `(36,±6) (40,0)`; wave 2 (`o_dwv=1,o_dl=0,o_di=0`) 2 leapers `(36,±6)` + 1 warden `(42,0)`; wave 3 (`o_dwv=2`) 2 leapers `(35,±8)` + 2 wardens `(43,±6)`; wake (`o_dwv=3,o_bact=0,o_dl=0,o_di=0`) summons Varthen `(40,101,0)` with `o_aoecd 25`, titles, `o_addcd 70`, `o_bact 1`, `o_dwv 4`.
7. Varthen fight: `o_aoecd` −1 each slow tick; at `..0`: warning, roar, `effect @a[r=5] instant_damage 1 0 true`, particles, `o_aoecd 35`. Adds: `o_addcd` −1; `o_bact=1,o_addcd=..0,o_adds=..2` → 2 `trork_scout` at `(33,101,±9)`, `o_adds +2`, `o_addcd 70` (max 4).
8. HUD (`o_dg=1,o_hunt=0`): exploring line, open-door hint, `[Wave n/3]` while `o_door=1,o_bact=0,o_dwv=1..3` (`o_dwk` = copy of core `o_dwv`), boss line while `o_bact=1`, chest line while `o_dwv=5`.
9. Door prompt: player within r5 of `(28,101,0)` with `o_prompt=..0` gets `[Open the Arena Door]` + `/function grove/dungeon/door`, `o_prompt 160`.
10. Activation last (`o_dgact=0`): summons the 3 room packs (9 mobs), tags everything inside the hall `orbis_dg`, tags the packs `orbis_dp1`/`orbis_dp2`/`orbis_dkey`, welcome message, `o_dgact 1`.

**`grove/dungeon/door`** (player-run, 10 lines): copies `o_door` into `o_dgc`; far from the door (`rm=5`) → hint; already open → message; `o_fkey=0` → clear refusal ("The arena door is frozen shut… Frost Key… key room… Yrsa"); `o_fkey=1,o_dgc=0` → `fill 30 101 -1 30 102 1 air`, core `o_door 1`, message, sound. The door stays open until `grove/start`.

**v1 dungeon compatibility:** the quest-4 trigger at `(25,101,0)` now only prints the dungeon hint and sets `o_quest 5`; Varthen no longer spawns there. Players still on quests 1–4 keep their progress and follow the new 5-room flow. To open the arena a player needs the Frost Key: from the key room (guardians killed while inside) or from Yrsa's chain. The boss reward values (200 coins total, 5 tokens, Warden's Edge, combat 3/cxp 2) are unchanged.

## 4. Scores added in v1.3 (85 objectives total, nothing renamed or removed)

- Player: `o_z3q o_fm o_fkey o_z3 o_z3c o_wh o_cdrend o_wkc o_dgc o_dg o_dfc o_dc1 o_dc2 o_dwk`
- Core: `o_z3p o_zfl o_zfp o_zfd o_ziw o_zss o_dgp o_door o_dwv o_dgact o_dl o_di o_dpl o_dpi o_dk o_p1 o_p2`

`/function grove/start` creates any missing score as 0 for started players and initialises the core (`o_z3p 0 o_zfl 5 o_zfp 5 o_zfd 0 o_ziw 2 o_zss 2 o_dgp 0 o_door 0 o_dwv 0 o_dgact 0 o_dl 0 o_di 0 o_dpl 0 o_dpi 0 o_dk 0 o_p1 0 o_p2 0`); existing scores are never reset. `grove/reset` clears the new player scores and the new tags (`orbis_skill_rend`, `orbis_strider_near`).

## 5. v1.3 command list (19 new functions)

| Command | Who / cost | What it does |
| --- | --- | --- |
| `grove/gates` | core, slow-gated | Zone 2 / zone 3 / dungeon gates, leave cleanup, three flag-gated zone tick calls |
| `grove/borea/tick` | core, `o_z3p=1` | Borea counts, caps/culls, Ice Warden shield, Frost Mote delta, zone-3 HUD |
| `grove/dungeon/tick` | core, `o_dgp=1` | 5-room dungeon: counts/caps, key drop, side chests, boss defeat, final chest, 3 waves, Varthen, HUD, prompt, activation |
| `grove/dungeon/door` | player at door | Refuses without `o_fkey`; opens the arena door with the key |
| `grove/travel/borea` | player | Teleport to Borea `(0,101,-36)`, `o_z3 1`, `o_z2 0`, title |
| `grove/borea/npc/yrsa` | player | Yrsa dialog (state-aware buttons) |
| `grove/borea/npc/yrsa_accept` | `o_z3q=0` | Accept step 1 |
| `grove/borea/npc/yrsa_step1` | `o_z3q=1,o_z3c=0` | +45 coins, +3 cxp, step 2 |
| `grove/borea/npc/yrsa_step2` | `o_z3q=2,o_fm=8..` | −8 motes, Frost Key, +70 coins, +4 cxp, step 3 |
| `grove/borea/npc/yrsa_leapers` | step 2, `o_z3c≤2` | Summon 3 Frost Leapers |
| `grove/borea/npc/skadi` | player | Skadi shop menu (5 goods) |
| `grove/borea/shop/blade` | 320 coins | Rimecleaver + Frost Rend |
| `grove/borea/shop/greaves` | 180 coins | Frostguard Leggings (`slot.armor.legs`) |
| `grove/borea/shop/tonic` | 45 coins | Frostberry Tonic + effects |
| `grove/borea/shop/light` | 60 coins | Frostlight Lantern Kit (4 lanterns + 16 torches) |
| `grove/borea/shop/heartstone` | 2 `o_wh` + 150 coins | Heartstone (`emerald`) |
| `grove/borea/trade` / `trade/motes` | near Snow Strider / 3 motes | Barter button/menu; −3 motes → +40 coins |
| `grove/skills/rend` | tag `orbis_skill_rend` | Frost Rend: Instant Damage II in 6 blocks + shatters shield, cd 200 |

## 6. Full command list (69 functions, v1.3)

| Command | Who / cost | What it does |
| --- | --- | --- |
| `grove/start` | player | Builds zone 1 + zone 2, gamerules, clears `family=orbis`, summons everything, kit for new players, tp to camp. Keeps progress |
| `grove/tick` | `tick.json` | Welcome, timers, rescue, slow block (counts, caps, credit, hunt, critter coins), `grove/gates` call, quest 3→5, levels, HUD, prompts, zone tags (85 lines) |
| `grove/menu` / `guide` / `camp` / `skills` | player | Menu buttons / field guide / tp to camp / skill buttons |
| `grove/skills/slash` / `slam` / `boon` | tag + `o_on=1` | Skills, cd 140 / 240 / 400 ticks |
| `grove/mine` | near `(-10,101,9)` | +2 coins, +1 Mining XP, 30-tick cd; hint if far |
| `grove/npc/elder` / `elder_accept` | player | Elder dialogue; accept quest (`o_quest` 1 → 2, Slash tag) |
| `grove/npc/shop` | player | Zone-1 shop menu (12 buttons) |
| `grove/npc/scout` / `scout_accept` / `scout_turnin` | player | Scout dialogue; start hunt (`o_hunt 1`, `o_hk 0`, +3 beasts if `o_wb` ≤ 3); 3 kills → +25 coins, +3 Combat XP |
| `grove/shop/buy_*` | coins | `buy_blade` 80, `buy_groveblade` 120, `buy_club` 60 (Slam), `buy_charm` 80 (Boon), `buy_apple` 15, `buy_beef` 8, `buy_stew` 20, `buy_swiftroot` 15, `buy_campfire` 25, `buy_guide` free |
| `grove/shop/temper_blade` / `forge_edge` | 2 / 4 tokens | Tempered Orbis Blade / Warden's Edge |
| `grove/restock` / `reset` | player | Add 2 Scouts + 1 Brute if under cap / clear your scores + tags |
| `grove/sands/*` (13 functions) | core (gated) / player, per step | Zone-2 tick (38 lines, only `o_zp=1`), Sun Gate, Nara dialog/chain/rearm, Hakim shop (5 goods), Nomad barter — full table: [docs/HOWLING_SANDS.md](docs/HOWLING_SANDS.md) |
| `grove/travel/sands` / `travel/camp` | player | tp to `(66,101,0)` with `o_z2 1` (`o_z3 0,o_dg 0`) / tp to `(0,101,7)` with `o_z2 0,o_z3 0,o_dg 0` |
| `grove/npc/wayfinder` | player | Wayfinder: **[Travel: Howling Sands]**, **[Travel: Borea]**, **[Return to Camp]** |

**v1.3 functions (19):** `grove/gates`, `grove/borea/tick`, `grove/dungeon/tick`, `grove/dungeon/door`, `grove/travel/borea`, `grove/borea/npc/yrsa` (+ `yrsa_accept` / `yrsa_step1` / `yrsa_step2` / `yrsa_leapers`), `grove/borea/npc/skadi`, `grove/borea/shop/blade` / `greaves` / `tonic` / `light` / `heartstone`, `grove/borea/trade` (+ `trade/motes`), `grove/skills/rend` — full table: [docs/FROSTVAULT.md](docs/FROSTVAULT.md).

## 7. Simulation checks (v1.3, from `sim_orbis.py` — 22 worlds, 0 failed checks)

**22 simulated worlds, 0 failed checks** (Python model, not Minecraft). v1.3 adds `sim_frost.py` (6 worlds: gates/sleep, Yrsa chain, Borea mobs/caps, Skadi, dungeon key/refusal/waves/chest, dungeon caps), models non-player `effect`s, `setblock`, `slot.armor.legs` and a `slow()` tick helper; the dungeon segments of the v1.1 and v1.0 scenarios now use the key + waves flow (boss reward values unchanged).

- **Gates:** at camp zero zone ticks run; in Borea only `borea/tick` runs (`o_zp=0,o_dgp=0`); in Howling Sands only `sands/tick` runs; in the hall only `dungeon/tick` runs; `travel/camp` clears `o_z3`/`o_dg`; rescue skips Borea; `/function grove/start` on a v1.2 world keeps every old score and creates the 14 new player scores as 0.
- **Borea / Yrsa / Skadi:** caps 6/4/4 with counts matching live mobs; Ice Warden shield applied and not refreshed once shattered; step 1 refused at 5 leapers, pays 45 coins + 3 XP at 0; step 2 needs 8 Frost Motes (3/6/9 credited on leaper kills), pays 70 coins + 4 XP + `iron_nugget` + `o_fkey 1`; repeat turn-ins, a second accept and restart + retry pay nothing; Skadi charges 320/180/45/60/150 and applies gear/effects (`netherite_axe` + Frost Rend tag, legs slot, berries + effects, 4 lanterns + 16 torches, `emerald` + 2 hearts), refusals keep gear/coins; barter needs a Snow Strider within 6 blocks, −3 motes → +40 coins; Frost Rend locked without the tag, 12 damage + `orbis_shbroken`, cd 200.
- **Dungeon:** activation spawns 6 leapers + 3 wardens (`orbis_dg`, packs `dp1`/`dp2`/`dkey`); HUD shows the Frostvault line, never the zone-1 quest line; chests stay locked while a pack lives, pay +25 coins/+1 XP/apple/2 motes once per player; door refuses without the key ("frozen shut… Frost Key… key room") and spawns no waves; key room drops `iron_nugget` + `o_fkey 1` once; with the key the door opens (`o_door 1`, gate fill); waves 1–3 = 3 leapers / 2 leapers + 1 warden / 2 leapers + 2 wardens, `Wave n/3` HUD via `o_dwk`; Varthen wakes at wave 3 clear (`o_aoecd 25→24`, `o_addcd 70→69`), slam deals 6 in 5 blocks then resets to 35, add pairs 2 → 4 (capped); boss kill pays +120 coins/+3 tokens/+3 XP/Warden's Edge/+1 Heart, places the chest, sets `o_dwv 5`; final chest first clear +100 coins/+2 tokens/+2 XP/+1 Heart/apple/2 motes, repeat +35/+1 XP/1 mote, both re-arm in the same tick; leave clears `orbis_dg` mobs and keeps key/chests/door; hard caps cull 10→4 leapers and 8→3 wardens (arena), hall ≤10/≤6.
- **Regression:** all v1, v1.1 and v1.2 scenarios (main quest, boss, shop, skills, mining, re-arm/reset, camp life, hunt, critters, zone-2 gate/chain/Wyrm/trader/barter) still pass.
- **How v1.3 fit the budget (123 → 85, every-tick 66 → 51):** moved Varthen adds (4), boss defeat (12), AoE (7), boss request (8), re-arm (1) and `o_cboss` counts (2) out of `grove/tick` into the gated `grove/dungeon/tick`; replaced the 8 zone-2 gate lines with 1 `grove/gates` call; added `o_cdrend` to the timers (+1 every-tick). Caps keep mob counts bounded: Borea 6/4/4, dungeon arena 4/3 and hall 10/6.
