Orbis Grove v1.1 "Camp Life" - Zone 1: Emerald Grove. A Hytale-inspired addon for Minecraft Bedrock (MCPE) 1.18.12.

Install: download OrbisGrove.mcaddon, open it with Minecraft on the iPad, activate the Orbis Grove Behavior Pack and Resource Pack (version 1.1.0) in the world settings (Activate Cheats ON, all Experiments OFF), then run /function grove/start. Updating from v1: import v1.1.0, make sure it is the active pack, then run /function grove/start once in the world - your quest, coins and gear are kept.

New in v1.1 "Camp Life":
- Performance audit and entity caps. tick.json still runs exactly 124 command lines per tick (70 run every tick, 54 are gated to 1 of every 4 ticks; v1 had 81 every-tick lines). Caps: 6 Trork Scouts, 3 Trork Brutes, 6 Wild Beasts, 4 boss adds. Grove Core self-score work now uses @s. Boss banner is refreshed with the HUD (every 10 ticks) instead of every tick.
- Wildlife: Grove Rabbit, Meadow Fowl and Sunscale Skink - 7 passive critters placed by /function grove/start. Each critter killed pays +1 coin to every started player and drops Emerald Coins plus Cottontail Pelt / Grove Plume / Speckled Egg.
- Kweebec Scout repeatable hunting quest: slay 3 Wild Beasts for 25 coins + 3 Combat XP. Progress shows on the actionbar, turn in at the Scout; accepting sends 3 fresh Wild Beasts when 3 or fewer live.
- Shop +5 goods: Groveborn Blade (120 coins, tier 2), Grove Stew (20, heals), Swiftroot Bite (15, Speed II 30 s), Campfire Kit (25), Grove Guide (free spare).
- Grove Guide: named book in the starter kit; /function grove/guide explains controls, zones, where to go, wildlife, the hunt and the shop.
- Shorter, clearer first-join welcome with [Begin Adventure] and [Field Guide].
- 30 functions, 48 JSON files, 12 entities, 7 loot tables, 13 item textures. Pure JSON, no scripts, no experiments, min_engine [1,18,0].

Validation: build + static validator passed (106 files, 612 command lines, tick 124 lines, zip 66,186 bytes, sha256 1ee3af951887218ea35819b0eb495f4d0192488633cc002c8949804475986323). Headless logic simulator passed (7 simulated worlds, 0 failed checks). Not run inside MCPE; in-game behaviour is untested.

Full details, performance audit and changelog: mcpe-hytale/README.md.
