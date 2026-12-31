# Orbis Grove — camp life and Howling Sands (zones 1–2) reference

Moved out of the main README starting with v1.3 to keep the README readable. Content is unchanged from v1.2.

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

### Dune Trader Hakim (`/function grove/sands/npc/hakim`, zone 2, prices above zone 1)

| Item | Price | What you get |
| --- | --- | --- |
| **Sandreaver** (tier-3 blade) | 240 coins | `diamond_axe` (Unbreaking III + Sharpness II), main hand |
| **Sunstring Bow** (ranged tool) | 150 coins | `bow` (Unbreaking III + Power II + Infinity I), main hand + 32 `arrow` |
| **Dunehide Chestguard** (armor) | 140 coins | `iron_chestplate` in `slot.armor.chest`; main hand kept |
| **Duneberry Tonic** (consumable) | 35 coins | `honey_bottle` + Regeneration II 6 s + Fire Resistance 30 s at purchase |
| **Wyrmfang** (boss-drop upgrade) | 3 Wyrm Scales + 100 coins | `trident` (Unbreaking III + Sharpness II), main hand |

Weapons replace the main hand; consumables give item + effect at once. Purchases re-check `o_on=1` and the price; refusals print `Not enough coins` / `Not enough Wyrm Scales` and change nothing. Wyrmfang uses a scratch flag (`o_zwc`), so a stale flag can never buy it free. Above zone 1: 240 > 120, 150 > 80, 140 > 60, 35 > 25/20. Item ids and names: section 6.




## Zone 1: Scout hunt and wildlife (v1.0)

### Scout hunt (`o_hunt`, `o_hk`)

`grove/npc/scout` → **[Accept: Hunt 3 Wild Beasts]** (`scout_accept`): `o_hk 0`, `o_hunt 1`; if `o_wb` ≤ 3, 3 beasts appear at `(-36,-1) (-41,-6) (-33,5)` (cap 6). Each Wild Beast death adds +1 to `o_hk` (max 3); at 3/3 `scout_turnin` pays **+25 coins, +3 Combat XP** and clears `o_hunt`/`o_hk`. Repeat any time.

### Wildlife

Grove Rabbits `(-7,7) (7,7) (-12,5)` (HP 4; Cottontail Pelt 1 `leather`, Emerald Coin 1–2), Meadow Fowl `(4,6) (-5,4)` (HP 4; Grove Plume 1–2 `feather`, Speckled Egg 1 `egg`, Coin 1), Sunscale Skinks `(-18,4) (-19,-5)` (HP 5; Coin 2–3, Pelt 1). All passive (`family=critter,animal,mob`): they wander, never attack, and are never hit by `family=monster` skills. Each critter death pays +1 coin to every started player and drops Emerald Coins + forage. Only `grove/start` places them, so they cannot multiply.


## Zone 2 caps (v1.2)

**Caps, zone 2 (only while awake, `kill @e[...,c=1]`):** Skitters 6 (`o_zks=7..`), Brutes 4 (`o_zb=5..`), Nomads 4 (`o_zn=5..`), one Wyrm (`o_zwst=0,o_zw=0`). Each over-cap slow tick kills one mob and lowers the count by 1 (no stale counts, capped kills pay no shards). Nara sends skitters only when `o_zks` ≤ 2. `grove/start` clears `family=orbis` and respawns base 5/2/2.


## Zone 2 commands (v1.2)

| Command | Who / cost | What it does |
| --- | --- | --- |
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

## Loot display names (item ids, zones 1–2)

Emerald Coin `gold_nugget`, Ember Shard `blaze_powder`, Warden's Heart `nether_star`, Cottontail Pelt `leather`, Grove Plume `feather`, Speckled Egg `egg`, Sun Shard `prismarine_shard`, Wyrm Scale `prismarine_crystals`, Sun Key `blaze_rod`, Sandreaver `diamond_axe`, Sunstring Bow `bow`, Sunstring Arrow `arrow`, Dunehide Chestguard `iron_chestplate`, Duneberry Tonic `honey_bottle`, Wyrmfang `trident`. Zone 3 ids are in `docs/FROSTVAULT.md` (shop table) and the main README.
