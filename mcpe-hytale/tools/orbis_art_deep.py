"""Orbis Grove v1.4 - Deepworks original item art (16x16 ASCII pixel maps, pure Python).

Imported by build_orbis.py next to orbis_art.py; registers the six new item icons into
orbis_art.ITEM_PALETTES / ITEM_ROWS so orbis_art.item_image() paints them like the rest.
"""

import orbis_art as _A

DEEP_PALETTES = {
    # raw_iron -> Duskiron Ore (dark iron chunk with blue glints)
    "duskiron": {"o": "#161d28", "d": "#2c3a4d", "m": "#465a75", "l": "#7d9ab8", "h": "#cfe3f7"},
    # raw_gold -> Gildstone Ore (amber gold chunk)
    "gildstone": {"o": "#4a3008", "g": "#d99a1e", "h": "#ffe27a", "y": "#ffc23a", "d": "#9c6a12"},
    # diamond -> Starstone (bright cyan crystal)
    "starstone": {"o": "#0a3a4a", "h": "#e6fdff", "w": "#ffffff", "l": "#5fe6f0", "c": "#b8f7fb", "m": "#2aa6b8"},
    # diamond_chestplate -> Deepforge Cuirass (dark steel with copper trim)
    "deepforge_cuirass": {"o": "#141c26", "d": "#2f3d4f", "l": "#8fa8c2", "h": "#d9e8f6", "c": "#e08a2e", "m": "#a85f18"},
    # diamond_pickaxe -> Deepcore Pickaxe (steel head, star gem, wood handle)
    "deepcore_pickaxe": {"o": "#101820", "s": "#8fa8c2", "h": "#d9e8f6", "c": "#5fe6f0", "w": "#8a5a2b", "m": "#5d3a1a"},
    # gold_ingot -> Deepworks Seal (achievement trophy seal with a rune emblem)
    "deepworks_seal": {"o": "#4a3408", "g": "#d9a52a", "h": "#ffe89a", "d": "#a8781c", "e": "#2f3d4f"},
}

DEEP_ROWS = {
    "duskiron": [
        "................",
        "................",
        "................",
        "......oooo......",
        ".....odddoo.....",
        "....oddmmddo....",
        "...oddmlmmddo...",
        "...odmmlhmmdo...",
        "..oddmlhmlmddo..",
        "..odmmhhmlmddo..",
        "..oddmlhmlmddo..",
        "...odmmlmmddo...",
        "...oddmmmddo....",
        "....ooddddoo....",
        ".....oooooo.....",
        "................",
    ],
    "gildstone": [
        "................",
        "................",
        "......oooo......",
        ".....oggggo.....",
        "....ogghhggo....",
        "...ogghyyhggo...",
        "...oghyyyyggo...",
        "..ogghyyyygggo..",
        "..oggyyyyygggo..",
        "..oggghyyggggo..",
        "...oggggggggo...",
        "...ogggggggdo...",
        "....ogggdddo....",
        ".....oddddoo....",
        "......oooo......",
        "................",
    ],
    "starstone": [
        "................",
        ".......oo.......",
        "......ohho......",
        ".....ohwhho.....",
        "....ohwllllho...",
        "...ohwllcllllo..",
        "...ohllcclllmo..",
        "..ohllccllclmo..",
        "..ohllllccllmo..",
        "..ohlllcclllmo..",
        "...ohllccllmo...",
        "...ohllllllmo...",
        "....ohllllmo....",
        ".....ohllmo.....",
        "......ommo......",
        ".......oo.......",
    ],
    "deepforge_cuirass": [
        "................",
        "..oooo....oooo..",
        ".odddo....odddo.",
        ".oddddooooodddo.",
        ".oddddddddddddo.",
        "..oddccccccddo..",
        "..oddcllllcddo..",
        "..oddclhhlcddo..",
        "..oddclhhlcddo..",
        "..oddcllllcddo..",
        "..odddccccdddo..",
        "..oddddddddddo..",
        "...oddddddddo...",
        "...oddddddddo...",
        "....oooooooo....",
        "................",
    ],
    "deepcore_pickaxe": [
        "................",
        "....oooooooo....",
        "...ohhhhhhhho...",
        "..ohhsssssssho..",
        "..ohsoooooosho..",
        "..osso....osso..",
        "..ooo.....osso..",
        "..........oswo..",
        ".........oswo...",
        "........oswo....",
        ".......oswo.....",
        "......oswo......",
        ".....oswo.......",
        "....omwo........",
        "...omwo.........",
        "...oo...........",
    ],
    "deepworks_seal": [
        "................",
        "....oooooooo....",
        "...ohhhhhhhho...",
        "..ohhgggggghho..",
        "..ohgddeedggho..",
        "..ohgdeeeedgho..",
        "..ohgdeooedgho..",
        "..ohgdeooedgho..",
        "..ohgdeeeedgho..",
        "..ohgddeedggho..",
        "..ohhgggggghho..",
        "...ohhhhhhhho...",
        "....oooooooo....",
        "................",
        "................",
        "................",
    ],
}

_A.ITEM_PALETTES.update(DEEP_PALETTES)
_A.ITEM_ROWS.update(DEEP_ROWS)
