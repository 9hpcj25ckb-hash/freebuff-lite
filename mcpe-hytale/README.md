# Orbis Grove v1 — Emerald Grove (Minecraft Bedrock 1.18.12)

An original, Hytale-inspired addon for **Minecraft Bedrock / MCPE 1.18.12**, made for Nirab's iPad (6th generation, 2 GB RAM). It is a pure-JSON behavior pack + resource pack: no JavaScript, no `@minecraft/server`, no experimental toggles, no custom blocks and no custom items. Whole pack is about 50 KB.

- **Download:** https://github.com/9hpcj25ckb-hash/freebuff-lite/releases/download/orbis-v1/OrbisGrove.mcaddon
- **Release page:** https://github.com/9hpcj25ckb-hash/freebuff-lite/releases/tag/orbis-v1
- **File size:** 50,335 bytes (`OrbisGrove.mcaddon`, zip with `OrbisGrove_BP/` + `OrbisGrove_RP/`, 77 files)
- **SHA-256:** `a613f503a0ad9fd128e394d367e9d709cd7e5cc77b6df542718f0c4bcd36e592`
- **Pack version:** 1.0.0, `min_engine_version [1,18,0]`, manifests `format_version 2`

The Freebuff Lite wrapper, its workflows, and the `native-v3`, `native-v2`, `native-v1` and `latest` releases are not touched by this addon.

---

## 1. What is in v1 (Zone 1: Emerald Grove)

| Part | What you get |
| --- | --- |
| Hub | Forest camp with campfire, three roofed posts (Elder, shop, Scout), oak trees, paths, fences and an Ember Vein boulder |
| NPCs | **Elder Kweebec** (main quest giver), **Trork Deserter** (shop + token forge), **Kweebec Scout** (combat tips). All three are custom entities, invulnerable and immovable |
| Quest chain | 5 steps tracked by scoreboards and shown on the actionbar: talk to Elder → slay 5 Trork Scouts → collect 8 Ember Shards → enter the Sunken Hall → defeat **Varthen, Grove Warden** |
| Rewards | Coins, tokens, and the named weapon **Warden's Edge** (netherite sword, Unbreaking III + Sharpness II) |
| Mobs | Trork Scout (fast melee), Trork Brute (tank), Kweebec Guard (neutral; only fights back when hit), Wild Beast (fast predator), Varthen (boss) |
| Boss | 180 HP, ground-slam AoE every 7 s with a warning, summons 2 Trork Scouts every 14 s (max 4), knockback-immune, actionbar boss banner + spawn titles |
| Economy | Coins are scoreboard money; the Trork Deserter sells weapons, food and token-forged blades |
| Weapons | Orbis Blade, Trork Club, Kweebec Charm, Warden's Edge — named vanilla items with custom textures, enchant glint and effects |
| Skills | Orbis Slash, Trork Slam, Nature's Boon — used from chat buttons or commands, each with a cooldown |
| Levels | Combat level (XP from Trork kills) and Mining level (XP from mining the Ember Vein) |
| Loot | Loot tables for Trork Scout, Trork Brute, Wild Beast and Varthen |
| Guide | Automatic first-join tellraw with **[Begin Adventure]** / **[Field Guide]** buttons, plus `/function grove/guide` and `/function grove/menu` |

---

## 2. Import on the iPad (Nirab)

1. **Download** `OrbisGrove.mcaddon` on the iPad (open the link above in Safari; the file lands in **Files → Downloads**).
2. In **Files**, tap `OrbisGrove.mcaddon` → **Share** → **Copy to Minecraft** (or just tap it and choose Minecraft). Minecraft shows *Import started* → *Successfully imported*. If Minecraft is not offered, use Share → More → Minecraft.
3. In Minecraft, create a **new world** (recommended) and open its settings:
   - **Game → Activate Cheats: ON** (needed for `/function` commands and chat buttons).
   - Leave every **Experiment** toggle **OFF** — the addon needs none.
   - **Resource Packs** → activate **Orbis Grove - Resource Pack**.
   - **Behavior Packs** → activate **Orbis Grove - Behavior Pack**.
   - Create the world.
4. In the world, open chat and type `/function grove/start`, or tap **[Begin Adventure]** in the welcome message. The camp, grove, bridge and Sunken Hall are built, NPCs and mobs are summoned, and you are teleported to the campfire.

> `/function grove/start` clears the box `x -48..49, z -16..16, y 100..114` above your terrain and builds there, so use a new world or one without builds in that area. It also sets `doMobSpawning false`, `keepInventory true`, `sendCommandFeedback false`, `doWeatherCycle false`, difficulty `normal`, time `day`, weather `clear`, and the world spawn to `0 101 7`. You can re-run it at any time: your quest, coins, tokens, levels and gear are kept.

If the game has no cheats enabled, commands and chat buttons do nothing. Type the command shown in gray next to each button if a button tap does not respond.

---

## 3. Start the quest and the first things to test

1. Run `/function grove/start` (or tap **[Begin Adventure]**). You should stand on the camp plaza facing the campfire, with the actionbar showing coins / Combat / Mining and the current quest step.
   - Starter kit for new players: **Orbis Blade** (diamond sword, Unbreaking III) in the main hand, stone pickaxe, 4 bread, 20 coins, Combat Lv 1, Mining Lv 1, **Orbis Slash** unlocked.
2. Walk up to **Elder Kweebec** (the kweebec under the green canopy to the left of the campfire). A chat prompt appears within a few seconds (it repeats every 8 s while you stand near). Tap **[Talk to Elder]**, then **[Accept: Slay the Trork Scouts]**.
3. Walk west through the camp gate into the **Emerald Grove**. A prompt with skill buttons appears. Find a Trork Scout and tap **[Orbis Slash]** when it is within 6 blocks (or type `/function grove/skills/slash`). Check the HUD, the drops and the kill tally.
4. First things worth checking on the device: the camp/Hall appear where expected, Elder/shop/Scout prompts appear, the actionbar HUD updates, `/function grove/npc/shop` opens the shop, and an Orbis Slash cast shows particles + sound and damages a Trork.

---

## 4. How to play

- **Prompts:** stand near an NPC, the glowing Ember Vein boulder (south-west of camp) or walk into the grove / the Sunken Hall. A tellraw line appears with tappable buttons and the typed command in gray, e.g. `§a[Talk to Elder] §8(/function grove/npc/elder)`.
- **Everything is also reachable by typed `/function` commands** (see section 9). No feature depends only on a chat button.
- **HUD:** the actionbar refreshes every 0.5 s with coins, Combat level, Mining level and the current quest step. While Varthen lives, the boss banner replaces it near the dungeon.
- **Survival rules:** keepInventory is on. If you fall or get stuck, run `/function grove/start` (progress is kept). Invisible barrier blocks at head height sit above every outer fence and bridge rail to stop accidental falls.
- **First-join guide:** any player without progress sees a welcome tellraw with **[Begin Adventure]** and **[Field Guide]** once (flag `o_seen`).

### Quest chain (scoreboard objective `o_quest`)

| Step | Objective (HUD text) | How it advances | Reward |
| --- | --- | --- | --- |
| 1 | Speak with Elder Kweebec | Talk to Elder → **[Accept: Slay the Trork Scouts]** | Slash unlocked (already from start), quest → 2 |
| 2 | Slay all 5 Trork Scouts | All 5 grove Trork Scouts are dead | **+30 coins**, quest → 3 |
| 3 | Collect 8 Ember Shards | Each Trork kill counts at once: **Scout +1**, **Brute +2** shards | At 8+: **+30 coins, +2 tokens**, quest → 4 |
| 4 | Enter the Sunken Hall | Walk into the hall entrance trigger (x 21–29, z −4..4, inside the hall) | Seal opens, Varthen is summoned, title card, quest → 5 |
| 5 | Defeat Varthen, Grove Warden | Varthen dies | **+120 coins, +3 tokens, Warden's Edge** (netherite sword, Unbreaking III + Sharpness II) in main hand, **+3 Combat XP**, quest → 6 |
| 6 | Grove saved | — (free play) | `/function grove/restock` for more Trork; `/function grove/reset` then `/function grove/start` to replay |

Notes:
- Combat XP: Scout +1, Brute +2, Boss +3. Every 5 Combat XP = +1 Combat level.
- Killing all 7 grove Trork before talking to the Elder still works: the tally is kept and the steps advance as soon as the quest reaches them (9 shards are available in total).
- If you run `/function grove/start` while on step 5, the gate is rebuilt closed and the boss is removed. Walk back into the hall trigger and the seal opens and Varthen returns.

---

## 5. Zone 1 map (fixed coordinates, floor at y=100, players walk at y=101)

| Area | Coordinates | Details |
| --- | --- | --- |
| Camp (hub) | x −14..14, z −14..14 | Grass floor, cobble path z −1..1, stonebrick plaza x −2..2 / z 2..9. Spawn/tp `0 101 7` facing north. Campfire `0 100 2`. Elder `(-5, 101, -5)`, Trork Deserter `(5, 101, -4)`, Kweebec Scout `(0, 101, -9)`. Ember Vein boulder `(-10, 101, 9)`, prompt/use radius 4. Gates at x = −14 (to grove) and x = 14 (to bridge), z −1..1 |
| Emerald Grove | x −46..−14, z −14..14 | Spruce trees, mossy stone clearing, path lights. **5 Trork Scouts** at (−21,−6), (−22,5), (−29,−8), (−30,7), (−39,0); **2 Trork Brutes** at (−43,−3), (−35,3); **2 Wild Beasts** at (−38,−8), (−37,8); **2 Kweebec Guards** at (−27,−3), (−27,3) |
| Bridge | x 15..19, z −2..2 | Stonebrick walkway, fence rails + barriers at z = ±2, walkway z −1..1 |
| The Sunken Hall | x 20..48, z −14..14, roof y=107 | Entrance opening x=20, z −1..1, y 101–102. Trigger zone centred `(25, 101, 0)`, radius 4. Sealed gate at x=30, z −1..1 (chiseled frame, cracked stonebrick blocks). Arena x 31..47, pillars at (34,±9) and (46,±9), arena floor pattern centred (40, 100, 0), Varthen spawns at `(40, 101, 0)` |
| Safety | — | Invisible `barrier` layer at y=102 on all outer fence lines and bridge rails; players farther than 72 blocks from camp are teleported back to camp with a message |

Prompts/zone radii: NPC prompts radius 3 (repeat every 8 s), Ember Vein radius 4, grove enter radius 16 from `(−30,101,0)` / leave 18, Sunken Hall enter radius 19 from `(34,101,0)` / leave 21.

---

## 6. Mobs, NPCs and loot

| Entity | HP | Attack | Speed | Notes | Loot (trophy drops) |
| --- | --- | --- | --- | --- | --- |
| `orbis:elder` Elder Kweebec | 100 | — | — | Quest giver, invulnerable, cannot be pushed | — |
| `orbis:trork_deserter` Trork Deserter | 100 | — | — | Shop + token forge, invulnerable | — |
| `orbis:kweebec_scout` Kweebec Scout | 100 | — | — | Combat tips, invulnerable | — |
| `orbis:trork_scout` Trork Scout | 20 | 2 | 0.33 | Hostile, targets players within 14, 5 in grove + boss adds | Emerald Coin ×1–2, Ember Shard ×1 |
| `orbis:trork_brute` Trork Brute | 40 | 4 | 0.20 | Hostile, knockback resistance 0.6 | Emerald Coin ×2–4, Ember Shard ×2 |
| `orbis:wild_beast` Wild Beast | 14 | 2 | 0.35 | Hostile quadruped, ambushes in the grove | Emerald Coin ×1 |
| `orbis:kweebec_guard` Kweebec Guard | 30 | 4 | 0.28 | **Neutral:** never attacks first, only fights back when hurt | — |
| `orbis:varthen` Varthen, Grove Warden | 180 | 4 | 0.25 | Boss: knockback immune; **Grove Quake** every 7 s (Instant Damage I to players within 5 blocks, chat warning, roar, explosion + flame particles); summons 2 Trork Scouts at (33,101,±9) every 14 s, max 4 adds | Warden's Heart ×1, Emerald Coin ×8–12, Ember Shard ×3, Golden Apple ×1 |
| `orbis:core` Grove Core | 100 | — | — | Invisible marker entity at `(0,101,5)` that holds mob counts and boss state; never collides, never visible | — |

Loot item names: Emerald Coin = `gold_nugget`, Ember Shard = `blaze_powder`, Warden's Heart = `nether_star` (renamed in the resource pack). Quests, coins and XP are credited by scoreboard when a Trork dies; the physical drops are extra trophy items you can pick up.

Boss health display: Minecraft 1.18.12 Bedrock has no boss bar command, so while Varthen is alive the actionbar shows `§4[BOSS] §cVarthen, Grove Warden §8- §fSlay the Warden to save the grove!`, and spawning him plays a title card (`Varthen, Grove Warden` / `The Grove Warden awakens`).

---

## 7. Economy, shop and items

### Trork Deserter shop (`/function grove/npc/shop`)

| Item | Price | What you get |
| --- | --- | --- |
| Orbis Blade | 80 coins | `diamond_sword` (Unbreaking III) in main hand — Orbis Slash stays unlocked |
| Trork Club | 60 coins | `iron_axe` (Unbreaking III) in main hand, unlocks **Trork Slam** |
| Kweebec Charm | 80 coins | `golden_sword` (Unbreaking III) in main hand, unlocks **Nature's Boon** |
| Golden Apple | 15 coins | 1× golden apple |
| Cooked Beef ×4 | 8 coins | 4× cooked beef |
| Temper Orbis Blade | 2 tokens | `diamond_sword` + Unbreaking III + Sharpness II in main hand |
| Forge Warden's Edge | 4 tokens | `netherite_sword` + Unbreaking III + Sharpness II in main hand |

Buying a weapon replaces whatever is in your main hand. There is no inventory detection in 1.18.12 (see section 10), so the purchase functions put the item directly into your main hand.

### Where coins and tokens come from

- Start: **20 coins**.
- Quest step 2→3: **+30 coins**. Step 3→4: **+30 coins, +2 tokens**. Boss: **+120 coins, +3 tokens**.
- Ember Vein: **+2 coins, +1 Mining XP** per strike, 1.5 s cooldown (`/function grove/mine`).
- Total tokens per playthrough: **5** → temper (2) or forge (4), not both.
- Coins / tokens / levels are scoreboard values; there is no physical coin item in the economy (Emerald Coin drops are trophies).

### Named weapons (vanilla items, renamed + retextured in the RP)

| Name | Vanilla item | Texture (RP override) | Effect |
| --- | --- | --- | --- |
| Orbis Blade | `diamond_sword` | `textures/items/diamond_sword.png` (cyan sword) | Starter weapon, Unbreaking III, unlocks **Orbis Slash** |
| Trork Club | `iron_axe` | `textures/items/iron_axe.png` (brown club) | Unbreaking III, unlocks **Trork Slam** |
| Kweebec Charm | `golden_sword` | `textures/items/gold_sword.png` (green leaf charm) | Unbreaking III, unlocks **Nature's Boon** |
| Warden's Edge | `netherite_sword` | `textures/items/netherite_sword.png` (teal-black blade) | Boss reward or token forge, Unbreaking III + Sharpness II |
| Emerald Coin | `gold_nugget` | `textures/items/gold_nugget.png` | Trophy drop / emerald-style gold coin |
| Ember Shard | `blaze_powder` | `textures/items/blaze_powder.png` | Trophy drop / orange crystal shard |
| Warden's Heart | `nether_star` | (vanilla nether star look) | Boss drop |

### Skills (chat buttons or commands; each checks its unlock tag and cooldown)

| Skill | Command | Unlocked by | Effect | Cooldown |
| --- | --- | --- | --- | --- |
| Orbis Slash | `/function grove/skills/slash` | Starter (Orbis Blade) | Instant Damage II to monsters (`family=monster`) within 6 blocks, crit particles, bite sound | 7 s (140 ticks) |
| Trork Slam | `/function grove/skills/slam` | Trork Club purchase | Instant Damage III to monsters within 5 blocks, Resistance I for 4 s, explosion particle, roar | 12 s (240 ticks) |
| Nature's Boon | `/function grove/skills/boon` | Kweebec Charm purchase | Instant Health II, Regeneration II for 6 s, Absorption II for 12 s, heart particle | 20 s (400 ticks) |

Only `family=monster` entities are hit: Trork, Wild Beasts and Varthen. Kweebec Guards, Kweebec NPCs and Trork Deserter are never hurt by skills.

### Levels

| Level | Starts at | XP source | Advance |
| --- | --- | --- | --- |
| Combat (`o_combat`, XP `o_cxp`) | Lv 1 | Trork Scout +1, Trork Brute +2, Varthen +3 | Every 5 XP → +1 level |
| Mining (`o_mining`, XP `o_mxp`) | Lv 1 | Ember Vein +1 (with +2 coins) | Every 4 XP → +1 level |

---

## 8. World settings / side effects of `/function grove/start`

- `gamerule sendCommandFeedback false` (silences command feedback spam; tellraw/title output still shows)
- `gamerule doMobSpawning false` (custom mobs are summoned by the function only)
- `gamerule keepInventory true`
- `gamerule doWeatherCycle false`
- `difficulty normal`, `time set day`, `weather clear`, `setworldspawn 0 101 7`
- Creates 29 dummy scoreboard objectives (`o_on`, `o_quest`, `o_coins`, `o_tokens`, `o_shards`, `o_combat`, `o_cxp`, `o_mining`, `o_mxp`, `o_cdslash`, `o_cdslam`, `o_cdboon`, `o_cdmine`, `o_hud`, `o_prompt`, `o_seen`, `o_cs`, `o_cb`, `o_cboss`, `o_ps`, `o_pb`, `o_ds`, `o_db`, `o_breq`, `o_bact`, `o_adds`, `o_addcd`, `o_slow`, `o_aoecd`).
- Clears and rebuilds the volume `x −48..49, z −16..16, y 100..114` with 4 `/fill` commands (each ≤ 12,375 blocks, under the 1.18 fill limit of 32,768).
- Kills and re-summons every `orbis:*` entity (one Grove Core, 3 NPCs, 5 Scouts, 2 Brutes, 2 Beasts, 2 Guards).
- `tick.json` runs `grove/tick` every game tick.

---

## 9. Full command list (23 functions, all under `/function`)

| Command | Who runs it | What it does |
| --- | --- | --- |
| `/function grove/start` | player | Builds camp + grove + bridge + Sunken Hall, sets gamerules/spawn, summons core/NPCs/mobs, gives a new player the starter kit (Orbis Blade, pickaxe, bread, 20 coins, levels 1/1, Slash), teleports to camp. Keeps existing progress |
| `/function grove/tick` | `tick.json` (server) | First-join guide, timers, rescue, slow clock (mob counts, quest credit, boss adds/defeat), quest 3→6 logic, boss trigger/AoE, level-ups, HUD, boss banner, proximity + zone prompts |
| `/function grove/menu` | player | Stats (coins, tokens, shards, Combat/Mining level + XP, quest step) and buttons: Skills, Field Guide, Return to Camp, Elder, Shop; **[Begin Adventure]** if not started |
| `/function grove/guide` | player | Field guide: story, quest steps, controls, skills/gear, coins/shards, command list |
| `/function grove/camp` | player | Teleports you back to camp `(0,101,7)` |
| `/function grove/skills` | player | Skills menu with buttons for the three skills |
| `/function grove/skills/slash` | player | Orbis Slash (needs tag `orbis_skill_slash`, 140-tick cooldown) |
| `/function grove/skills/slam` | player | Trork Slam (needs tag `orbis_skill_slam`, 240-tick cooldown) |
| `/function grove/skills/boon` | player | Nature's Boon (needs tag `orbis_skill_boon`, 400-tick cooldown) |
| `/function grove/mine` | player near `(-10,101,9)` | Ember Vein: +2 coins, +1 Mining XP, crit particles, stone sound, 30-tick cooldown |
| `/function grove/npc/elder` | player | Elder dialogue by quest step; offers **[Accept: Slay the Trork Scouts]** on step 1 |
| `/function grove/npc/elder_accept` | player | Accepts the quest (step 1 → 2), ensures Slash tag |
| `/function grove/npc/shop` | player | Trork Deserter shop menu with all buy/forge buttons and your coins/tokens |
| `/function grove/npc/scout` | player | Kweebec Scout tips by quest step |
| `/function grove/shop/buy_blade` | player, 80 coins | Orbis Blade to main hand (Unbreaking III) |
| `/function grove/shop/buy_club` | player, 60 coins | Trork Club to main hand (Unbreaking III), unlocks Trork Slam |
| `/function grove/shop/buy_charm` | player, 80 coins | Kweebec Charm to main hand (Unbreaking III), unlocks Nature's Boon |
| `/function grove/shop/buy_apple` | player, 15 coins | Golden Apple ×1 |
| `/function grove/shop/buy_beef` | player, 8 coins | Cooked Beef ×4 |
| `/function grove/shop/temper_blade` | player, 2 tokens | Tempered Orbis Blade (`diamond_sword`, Unbreaking III + Sharpness II) to main hand |
| `/function grove/shop/forge_edge` | player, 4 tokens | Warden's Edge (`netherite_sword`, Unbreaking III + Sharpness II) to main hand |
| `/function grove/restock` | player | Summons 2 Trork Scouts at `(-21,101,-6)`, `(-30,101,7)` and 1 Trork Brute at `(-43,101,-3)` |
| `/function grove/reset` | player | Clears your Orbis scores/tags and tells you to run `/function grove/start` again (does not reset the world or other players) |

---

## 10. 1.18.12 compatibility notes (what differs from the wish list, and why)

These are hard limits of pure-JSON Bedrock 1.18.12 that were checked against the 1.18 docs / 1.18.11 data before building:

- **`hasitem` selector:** added in Bedrock 1.18.30, so it does **not** exist in 1.18.12. Inventory and held-item detection are not possible without experiments or scripts. Result: skills and shop items are used through chat buttons/commands instead of right-click/hold detection, and weapons are placed directly into the main hand.
- **Boss bar:** `/bossbar` is Java Edition only and Bedrock 1.18 has no boss bar command. Result: the boss "bar" is an actionbar banner shown every tick while Varthen is alive, plus title cards.
- **Kill counters:** Bedrock 1.18 only has `dummy` scoreboard objectives (no `totalKillCount`, no stat criteria, no death events). Result: an invisible `orbis:core` entity counts the live `orbis:trork_scout`, `orbis:trork_brute` and `orbis:varthen` entities 5 times per second and turns decreases into Ember Shards / Combat XP / boss-defeat detection.
- **New execute syntax** (`execute as ... if ... run`) is 1.19.50+, so every command uses only the old `execute <selector> <x> <y> <z> <command>` form (nested where needed). No `hasitem`, no post-1.18 commands (the validator enforces this).
- **Custom items/blocks:** need Holiday Creator Features (experimental) or 1.20+ item JSON, so "custom" gear is vanilla items renamed in `texts/en_US.lang` with their vanilla textures overridden in the RP (`diamond_sword`, `iron_axe`, `gold_sword`, `netherite_sword`, `gold_nugget`, `blaze_powder`), plus enchantments for glint and functions for effects.
- **Clickable chat buttons:** use `tellraw` `clickEvent` with `run_command`. If a particular build ignores them, every prompt and menu prints the typed `/function` command right next to the button.
- **NPCs:** custom entities with proximity prompts on a tick function and tellraw menus — no world dialogue setup, works on a fresh world once cheats are on (needed for functions).
- **Physical drops vs. tally:** every Trork kill is credited to your quest/XP at kill time; the loot-table drops (Emerald Coins, Ember Shards) are separate trophy items.
- **Loot tables and entity JSON** use the 1.13–1.17 era format (`format_version "1.16.0"`, components, empty `component_groups`/`events`, no spawn events, no NBT in `/summon`).

---

## 11. What was validated before release

Static validation (`python3 mcpe-hytale/tools/build_orbis.py`, which runs `tools/validate_orbis.py`; result **ALL CHECKS PASSED**):

- **36 JSON files** parse; manifests are `format_version 2`, `min_engine_version [1,18,0]`, version `[1,0,0]`, modules only `data` / `resources` (no script modules), **4 unique UUIDs** (2 headers + 2 modules), BP depends on the RP header UUID.
- **No `experimental_` flags, no `hasitem`, no `bossbar`, no `@minecraft/server`** in any JSON or non-comment command line; every BP entity has `is_experimental: false`, `is_spawnable: false`, `is_summonable: true`.
- **23 functions / 535 command lines** checked line by line: only old-style `execute` (no `if/unless/as/at/run` etc.), commands limited to `difficulty, effect, enchant, execute, fill, gamerule, give, kill, particle, playsound, replaceitem, scoreboard, setblock, setworldspawn, summon, tag, tellraw, time, title, titleraw, tp, weather`; selectors validated (allowed keys, score ranges against declared objectives, duplicate keys rejected); every block id + data value checked against the 1.18.11 block list (`wool 0–15`, `planks 0–5`, `log/leaves 0–3`, `stonebrick 0–3`, `polished_blackstone_bricks`, `glowstone`, `fence`, `campfire`, `barrier`, `grass`, `cobblestone`, `air`); fill volumes ≤ 32,768; sound ids, particle ids, effect ids, enchantment names, item ids and slot types checked against verified whitelists; every `tellraw`/`titleraw` argument parses as rawtext JSON; every clickEvent `/function` target exists; `tick.json` references `grove/tick`.
- **BP ↔ RP consistency:** 9 BP entities with only whitelisted components, 9 RP client entities, 9 geometries (`format_version 1.12.0`, every UV box fits its 64×64/16×16 texture, bone names checked against animations), 2 animations, 1 render controller, **4 loot tables** (all referenced + item names whitelisted), **9 entity textures** (8× 64×64, core 16×16 RGBA), **6 item textures** (16×16, exact vanilla override paths), 2 pack icons (128×128), lang keys for every entity and all renamed items (legacy + modern key styles).
- **Zip:** `dist/OrbisGrove.mcaddon` — 77 entries, 50,335 bytes, CRC test passes, packs named `OrbisGrove_BP/` and `OrbisGrove_RP/` with manifests and pack icons at their roots.

Headless logic simulation (`python3 mcpe-hytale/tools/sim_orbis.py`; result **SIMULATION PASSED**, 5 simulated worlds, 0 failed checks). It is a Python model of the command subset the pack uses, **not** Minecraft. It covered:

- first-join guide before start (and only once), `/function grove/start` numbers (20 coins, kit, 5 scouts / 2 brutes / 2 beasts / 2 guards / 3 NPCs / 1 core), HUD text per quest;
- full quest run: accept → 5 scouts (shards +1, Combat XP +1 each, +30 coins at step 2→3, Combat Lv 2 at 5 XP) → 2 brutes (+2 shards/XP each → 9 shards, 8+ → step 4, +30 coins, +2 tokens);
- boss: trigger at the hall (step 5, gate opens, boss summoned, `o_bact 1`, `o_breq 0`), AoE timing (first slam after 5 s, then every 7 s, 6 damage within 5 blocks + warning), add waves (2 scouts every 14 s, capped at 4), boss death (step 6, +120 coins, +3 tokens, +3 Combat XP → Combat Lv 3, Warden's Edge with Unbreaking III + Sharpness II in main hand, leftover arena scouts removed, `o_bact 0`);
- boss re-arm after re-running `/function grove/start` on step 5; no duplicate bosses; two players sharing one quest/boss and both getting rewards;
- shop: prices and deductions (charm 80, club 60, apple 15, beef 8), refusal when short on coins/tokens, temper blade (2 tokens → Sharpness II + Unbreaking III), forge refusal at 3 tokens, weapon unlocks (tags `orbis_skill_slam`, `orbis_skill_boon`);
- skills: cooldown blocks, cooldown expiry, Slash does 12 damage to a 20 HP Trork Scout and kills it in 2 casts, reward/credit rules, Boon effects applied;
- mining: out-of-range refusal, +2 coins +1 Mining XP, 30-tick cooldown, Mining Lv 2 after 4 strikes;
- restock (2 scouts + 1 brute) with correct recount; reset (scores/tags cleared, no second welcome, fresh start works); pre-start world where only the tick function ran.

---

## 12. What is NOT validated (cannot run MCPE here)

**Nothing in this pack has been run inside Minecraft.** There is no Bedrock runtime in the build environment. In-game behaviour is untested, including:

- importing the `.mcaddon` on the iPad and activating both packs;
- how the custom entity models/textures render (UV layout, face directions, animations, scales, invisible core, name labels above NPCs);
- whether the item texture overrides and `en_US.lang` name keys show up on 1.18.12;
- mob AI and pathing (targeting, melee timing, guards staying neutral, adds reaching the player, boss following into the arena), loot drops appearing;
- chat-button taps (clickEvent), and whether prompts/HUD/boss banner look right and do not spam;
- sound and particle identifiers actually existing in 1.18.12, `enchant` with item names on the main-hand item, `/effect instant_damage` on custom entities;
- difficulty/balance (boss damage 4 + 6 AoE, 180 HP; scout/brute counts) and performance on the 2 GB iPad (the tick function is about 125 short command lines per tick, plus 2 `scoreboard objectives add` retries — this should be light, but it is unmeasured).

Most likely things to check first on device: (1) chat buttons respond, (2) the stats/quest text and item names appear, (3) NPC/mob textures look right, (4) `/function grove/skills/slash` hurts a Trork Scout.

---

## 13. Repo layout, rebuild and release

```
mcpe-hytale/
  README.md                  this file
  .gitignore                 ignores build/ and __pycache__/
  assets/                    build output (not committed): standalone original art generated by the build
    items/orbis_sword.png, trork_club.png, kweebec_leaf.png, emerald_coin.png,
          ember_shard.png, wardens_edge.png      (16x16)
    pack_icon.png            (128x128)
  dist/OrbisGrove.mcaddon    build output (not committed): built addon (BP + RP), uploaded to release orbis-v1
  tools/
    orbis_art.py             pure-Python PNG writer, item art, entity textures, geometry packing
    orbis_defs.py            manifests, UUIDs, entity table, loot tables, lang, animations, render controller
    orbis_funcs.py           rawtext/button helpers + tick generator (first-join guide, slow-clock quest/boss logic)
    orbis_funcs_world.py     start, menu, guide, camp, skills and mining function generators
    orbis_funcs_b.py         NPC, shop, reset and restock generators + build_functions() registry
    build_orbis.py           build: writes build/OrbisGrove_BP + build/OrbisGrove_RP, renders PNGs, zips dist/, validates
    validate_orbis.py        static validator part 1: constants, helpers, manifest/selector/command checks
    validate_orbis_b.py      static validator part 2: scoreboard, function, RP/BP, loot and zip checks + CLI
    sim_orbis.py             dev-only headless logic simulator (not shipped in the .mcaddon)
.github/workflows/orbis-grove.yml   workflow_dispatch-only: build, validate, simulate, upload asset to release orbis-v1
```

- Rebuild locally: `python3 mcpe-hytale/tools/build_orbis.py` (Python 3 standard library only, no pip packages). It regenerates `build/`, `assets/` and `dist/OrbisGrove.mcaddon` and runs the validator (standalone: `python3 mcpe-hytale/tools/validate_orbis_b.py`). Then optionally `python3 mcpe-hytale/tools/sim_orbis.py`. The committed repo holds source only; the built `.mcaddon` is produced by the workflow and attached to the `orbis-v1` release.
- Release: GitHub Actions workflow **"Orbis Grove addon release"** (`workflow_dispatch` only). It rebuilds the pack, runs the validator and simulator, creates release `orbis-v1` if missing (`--latest=false`) and uploads `mcpe-hytale/dist/OrbisGrove.mcaddon`. It does not modify `ios.yml` or any other workflow/release. The commits that added the addon used `[skip ci]` so `ios.yml` did not run.
- Art note: the originally attached art binaries (`assets/items/*.png`, `assets/pack_icon.png`, `assets/keyart.jpg`) were not present in the build environment, so all art in `assets/` and in the packs is regenerated as original code pixel art by `tools/orbis_art.py` in the same style (cyan Orbis sword, brown Trork club, green Kweebec leaf, gold Emerald Coin, cyan-sword navy pack icon), plus new Ember Shard and Warden's Edge icons. No ripped or copyrighted assets are used. The concept key art is reference only and is not shipped in the pack.
