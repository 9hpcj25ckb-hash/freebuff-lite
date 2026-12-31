"""Orbis Grove v1.4 - skills and their unlockable perks (old-style execute/effect/summon only).

Four skills, two perks each. A perk unlocks from a scoreboard counter of successful uses:
  * Orbis Slash   o_sl  -> o_pk1 Wide Slash (radius 6 -> 8), o_pk2 Keen Slash (Instant Damage II -> III)
  * Trork Slam    o_sm  -> o_pk3 Earthshaker (radius 5 -> 7), o_pk4 Quick Slam (cooldown 240 -> 160 ticks)
  * Nature's Boon o_bn  -> o_pk5 Deep Boon (regeneration 6 -> 10 s, absorption 12 -> 18 s), o_pk6 Quick Boon (400 -> 280)
  * Frost Rend    o_rd  -> o_pk7 Wide Rend (radius 6 -> 9), o_pk8 Bitter Rend (damage II -> III, cooldown 200 -> 150)

The perk unlock checks live in the slow-gated grove/deep/tick (1 of 4 ticks); this module only
reads the perk flags when a player casts a skill. Perk flags and use counters are kept by
/function grove/start.
"""
from orbis_funcs import rt, btn, ex1, sep

START_MSG = "§7Start the adventure first: §a/function grove/start"

# (flag objective, use counter objective, uses needed, skill, perk name, effect text)
PERKS = [
    ("o_pk1", "o_sl", 3, "Orbis Slash", "Wide Slash", "radius 6 -> 8 blocks"),
    ("o_pk2", "o_sl", 6, "Orbis Slash", "Keen Slash", "damage II -> III"),
    ("o_pk3", "o_sm", 3, "Trork Slam", "Earthshaker", "radius 5 -> 7 blocks"),
    ("o_pk4", "o_sm", 6, "Trork Slam", "Quick Slam", "cooldown 12 s -> 8 s"),
    ("o_pk5", "o_bn", 3, "Nature's Boon", "Deep Boon", "regeneration 6 -> 10 s, absorption 12 -> 18 s"),
    ("o_pk6", "o_bn", 6, "Nature's Boon", "Quick Boon", "cooldown 20 s -> 14 s"),
    ("o_pk7", "o_rd", 3, "Frost Rend", "Wide Rend", "radius 6 -> 9 blocks"),
    ("o_pk8", "o_rd", 6, "Frost Rend", "Bitter Rend", "damage II -> III, cooldown 10 s -> 7.5 s"),
]

SKILL_PERKS = {
    "Orbis Slash": ("o_pk1", "o_pk2"),
    "Trork Slam": ("o_pk3", "o_pk4"),
    "Nature's Boon": ("o_pk5", "o_pk6"),
    "Frost Rend": ("o_pk7", "o_pk8"),
}


def skills_fn():
    s = []
    A = s.append
    A("tellraw @s " + rt(sep("§6§lSkills"), "\n§7Tap a skill or type its command. Cooldowns apply. Each skill has 2 perks that unlock from uses (shown in the guide)."))
    skills = [
        ("§b[Orbis Slash]", "/function grove/skills/slash",
         " §7- Instant Damage II burst in 6 blocks, 7 s cooldown §8(Orbis Blade, starter)", "Orbis Slash"),
        ("§6[Trork Slam]", "/function grove/skills/slam",
         " §7- Instant Damage III burst in 5 blocks + Resistance, 12 s cooldown §8(Trork Club, shop)", "Trork Slam"),
        ("§a[Nature's Boon]", "/function grove/skills/boon",
         " §7- heal + regeneration + absorption, 20 s cooldown §8(Kweebec Charm, shop)", "Nature's Boon"),
        ("§b[Frost Rend]", "/function grove/skills/rend",
         " §7- Instant Damage II to ice wardens in 6 blocks and shatters their shield, 10 s cooldown §8(Rimecleaver, Skadi or workbench)", "Frost Rend"),
    ]
    perk_by_skill = {}
    for flag, use, at, skill, name, effect in PERKS:
        perk_by_skill.setdefault(skill, []).append((flag, use, at, name, effect))
    for label, cmd, desc, skill in skills:
        A("tellraw @s " + rt(btn(label, cmd), desc))
        for flag, use, at, name, effect in perk_by_skill[skill]:
            A(ex1("@s[scores={%s=0}]" % flag,
                   "tellraw @s " + rt("  §8- %s §7(locked: %d uses; %s)" % (name, at, effect))))
            A(ex1("@s[scores={%s=1}]" % flag,
                   "tellraw @s " + rt("  §a+ %s §7(unlocked: %s)" % (name, effect))))
    A("tellraw @s " + rt("§7Commands: §f/function grove/skills/slash §7| §f/function grove/skills/slam §7| §f/function grove/skills/boon §7| §f/function grove/skills/rend\n",
                         btn("§e[Menu]", "/function grove/menu"), " ", btn("§d[Field Guide]", "/function grove/guide")))
    return s


def _head(A, tag, locked_msg, cd_obj, recharge_msg):
    A(ex1("@s[scores={o_on=0}]", "tellraw @s " + rt(START_MSG)))
    A(ex1("@s[tag=!%s,scores={o_on=1}]" % tag, "tellraw @s " + rt(locked_msg)))
    A(ex1("@s[tag=%s,scores={o_on=1,%s=1..}]" % (tag, cd_obj), "tellraw @s " + rt(recharge_msg)))


def slash_fn():
    lines = []
    A = lines.append
    _head(A, "orbis_skill_slash", "§cYou have not learned Orbis Slash yet.", "o_cdslash", "§7Orbis Slash is still recharging.")
    ok = "@s[tag=orbis_skill_slash,scores={o_on=1,o_cdslash=..0}]"
    # damage and radius come from the two perk flags: 4 combinations (old-style execute + effect only)
    combos = ((0, 0, 6, 1, "Instant Damage II to monsters within 6 blocks"),
              (0, 1, 6, 2, "Keen Slash: Instant Damage III within 6 blocks"),
              (1, 0, 8, 1, "Wide Slash: Instant Damage II within 8 blocks"),
              (1, 1, 8, 2, "Wide + Keen Slash: Instant Damage III within 8 blocks"))
    for pk1, pk2, radius, amp, text in combos:
        sel = "@s[tag=orbis_skill_slash,scores={o_on=1,o_cdslash=..0,o_pk1=%d,o_pk2=%d}]" % (pk1, pk2)
        A(ex1(sel, "effect @e[family=monster,r=%d] instant_damage 1 %d true" % (radius, amp)))
    A(ex1(ok, "particle minecraft:critical_hit_emitter ~ ~1 ~"))
    A(ex1(ok, "playsound mob.ravager.bite @s ~ ~ ~ 1 1.2"))
    for pk1, pk2, radius, amp, text in combos:
        sel = "@s[tag=orbis_skill_slash,scores={o_on=1,o_cdslash=..0,o_pk1=%d,o_pk2=%d}]" % (pk1, pk2)
        A(ex1(sel, "tellraw @s " + rt("§b>> §fOrbis Slash! §7(" + text + ")")))
    A(ex1(ok, "scoreboard players add @s o_sl 1"))
    A(ex1(ok, "scoreboard players set @s o_cdslash 140"))
    return lines


def slam_fn():
    lines = []
    A = lines.append
    _head(A, "orbis_skill_slam",
          "§cYou have not learned Trork Slam. §7Buy the §6Trork Club §7from the Trork Deserter (60 coins).",
          "o_cdslam", "§7Trork Slam is still recharging.")
    ok = "@s[tag=orbis_skill_slam,scores={o_on=1,o_cdslam=..0}]"
    for pk3, radius, text in ((0, 5, "Instant Damage III in 5 blocks + brief Resistance"),
                              (1, 7, "Earthshaker: Instant Damage III in 7 blocks + brief Resistance")):
        sel = "@s[tag=orbis_skill_slam,scores={o_on=1,o_cdslam=..0,o_pk3=%d}]" % pk3
        A(ex1(sel, "effect @e[family=monster,r=%d] instant_damage 1 2 true" % radius))
    A(ex1(ok, "effect @s resistance 4 0 true"))
    A(ex1(ok, "particle minecraft:explosion_manual ~ ~ ~"))
    A(ex1(ok, "playsound mob.ravager.roar @s ~ ~ ~ 1 1.3"))
    for pk3, radius, text in ((0, 5, "Instant Damage III in 5 blocks + brief Resistance"),
                              (1, 7, "Earthshaker: Instant Damage III in 7 blocks + brief Resistance")):
        sel = "@s[tag=orbis_skill_slam,scores={o_on=1,o_cdslam=..0,o_pk3=%d}]" % pk3
        A(ex1(sel, "tellraw @s " + rt("§6>> §fTrork Slam! §7(" + text + ")")))
    A(ex1(ok, "scoreboard players add @s o_sm 1"))
    # cooldown last, per perk: 240 ticks (12 s) or 160 ticks (8 s) with Quick Slam
    A(ex1("@s[tag=orbis_skill_slam,scores={o_on=1,o_cdslam=..0,o_pk4=0}]", "scoreboard players set @s o_cdslam 240"))
    A(ex1("@s[tag=orbis_skill_slam,scores={o_on=1,o_cdslam=..0,o_pk4=1}]", "scoreboard players set @s o_cdslam 160"))
    return lines


def boon_fn():
    lines = []
    A = lines.append
    _head(A, "orbis_skill_boon",
          "§cYou have not learned Nature's Boon. §7Buy the §aKweebec Charm §7from the Trork Deserter (80 coins).",
          "o_cdboon", "§7Nature's Boon is still recharging.")
    ok = "@s[tag=orbis_skill_boon,scores={o_on=1,o_cdboon=..0}]"
    A(ex1(ok, "effect @s instant_health 1 1 true"))
    for pk5, regen, absorb in ((0, 6, 12), (1, 10, 18)):
        sel = "@s[tag=orbis_skill_boon,scores={o_on=1,o_cdboon=..0,o_pk5=%d}]" % pk5
        A(ex1(sel, "effect @s regeneration %d 1 true" % regen))
        A(ex1(sel, "effect @s absorption %d 1 true" % absorb))
    A(ex1(ok, "particle minecraft:heart_particle ~ ~1 ~"))
    A(ex1(ok, "playsound note.pling @s ~ ~ ~ 1 1.4"))
    for pk5, text in ((0, "Wounds healed, regeneration and absorption granted"),
                      (1, "Deep Boon: wounds healed, longer regeneration and absorption granted")):
        sel = "@s[tag=orbis_skill_boon,scores={o_on=1,o_cdboon=..0,o_pk5=%d}]" % pk5
        A(ex1(sel, "tellraw @s " + rt("§a>> §fNature's Boon! §7(" + text + ")")))
    A(ex1(ok, "scoreboard players add @s o_bn 1"))
    # cooldown last, per perk: 400 ticks (20 s) or 280 ticks (14 s) with Quick Boon
    A(ex1("@s[tag=orbis_skill_boon,scores={o_on=1,o_cdboon=..0,o_pk6=0}]", "scoreboard players set @s o_cdboon 400"))
    A(ex1("@s[tag=orbis_skill_boon,scores={o_on=1,o_cdboon=..0,o_pk6=1}]", "scoreboard players set @s o_cdboon 280"))
    return lines


def rend_fn():
    lines = []
    A = lines.append
    _head(A, "orbis_skill_rend",
          "§cYou have not learned Frost Rend. §7Buy the §bRimecleaver §7from §bFrost Trader Skadi §7in Borea (320 coins) or forge it at the Deepworks Workbench.",
          "o_cdrend", "§7Frost Rend is still recharging.")
    ok = "@s[tag=orbis_skill_rend,scores={o_on=1,o_cdrend=..0}]"
    combos = ((0, 0, 6, 1, "Instant Damage II to ice wardens within 6 blocks; their frost shields shatter"),
              (0, 1, 6, 2, "Bitter Rend: Instant Damage III within 6 blocks; shields shatter"),
              (1, 0, 9, 1, "Wide Rend: Instant Damage II within 9 blocks; shields shatter"),
              (1, 1, 9, 2, "Wide + Bitter Rend: Instant Damage III within 9 blocks; shields shatter"))
    for pk7, pk8, radius, amp, text in combos:
        sel = "@s[tag=orbis_skill_rend,scores={o_on=1,o_cdrend=..0,o_pk7=%d,o_pk8=%d}]" % (pk7, pk8)
        A(ex1(sel, "effect @e[type=orbis:ice_warden,r=%d] instant_damage 1 %d true" % (radius, amp)))
        A(ex1(sel, "execute @e[type=orbis:ice_warden,r=%d,tag=!orbis_shbroken] ~ ~ ~ tag @s add orbis_shbroken" % radius))
    A(ex1(ok, "particle minecraft:critical_hit_emitter ~ ~1 ~"))
    A(ex1(ok, "playsound mob.ravager.bite @s ~ ~ ~ 1 1.1"))
    for pk7, pk8, radius, amp, text in combos:
        sel = "@s[tag=orbis_skill_rend,scores={o_on=1,o_cdrend=..0,o_pk7=%d,o_pk8=%d}]" % (pk7, pk8)
        A(ex1(sel, "tellraw @s " + rt("§b>> §fFrost Rend! §7(" + text + ")")))
    A(ex1(ok, "scoreboard players add @s o_rd 1"))
    # cooldown last, per perk: 200 ticks (10 s) or 150 ticks (7.5 s) with Bitter Rend
    A(ex1("@s[tag=orbis_skill_rend,scores={o_on=1,o_cdrend=..0,o_pk8=0}]", "scoreboard players set @s o_cdrend 200"))
    A(ex1("@s[tag=orbis_skill_rend,scores={o_on=1,o_cdrend=..0,o_pk8=1}]", "scoreboard players set @s o_cdrend 150"))
    return lines
