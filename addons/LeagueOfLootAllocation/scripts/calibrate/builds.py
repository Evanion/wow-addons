"""The builds LOLA measures: WoWSims' own talents, rotation, consumables and raid buffs for each.

`spec`, `tree` and `build` choose LOLA's scale as the game does (Scales.DefaultRef)."""
import copy

from sim import CONSUMABLES, load, parse, preset


class Build:
    def __init__(self, cls, spec, tree, settings, school=(), build=None, caster=False, mana=False, ranged=False):
        self.cls, self.spec, self.tree, self.build = cls, spec, tree, build
        self.settings, self.school = settings, school
        self.caster, self.mana, self.ranged = caster, mana, ranged


def ids(*names):
    return [CONSUMABLES[n] for n in names]


def melee(cls, race, key, options, talents, rotation, consumables):
    """A melee player in the raid of WoWSims' Enhancement preset (its buffs and debuffs)."""
    s = preset("shaman/enhancement/defaults.siml")
    s["player"] = dict(
        name="P", race=race, equipment={"items": []}, consumables=consumables, buffs=s["player"]["buffs"],
        talentsString=talents, profession1="Engineering", profession2="Blacksmithing", rotation=rotation,
        reactionTimeMs=150, reactionTimeMaxMs=350, distanceFromTarget=5, **{"class": cls, key: dict(options=options)})
    return s


def rogue(talents, deadly_main):
    stone = ids("elemental_sharpening_stone")[0]
    c = dict(flaskId=ids("flask_of_natural_precision")[0], foodId=ids("swiftstrike_steak")[0],
             elixirIds=ids("elixir_of_the_mongoose", "elixir_of_greater_fortitude", "elixir_of_minor_force"),
             extraIds=ids("juju_might", "juju_power", "ground_scorpok_assay", "dragonbreath_chili"),
             mhImbueId=stone, ohImbueId=stone)
    for k, n in (("offensivePotId", "major_frenzy_potion"), ("conjuredId", "thistle_tea")):
        if n in CONSUMABLES:
            c[k] = CONSUMABLES[n]
    poisons = [CONSUMABLES.get("instant_poison_vi", 0), CONSUMABLES.get("deadly_poison_iv", 0)]
    c["mhWeaponImbueId"], c["ohWeaponImbueId"] = poisons[::-1] if deadly_main else poisons
    return melee("ClassRogue", "RaceHuman", "rogue", dict(classOptions={}), talents,
                 load("rogue/dps/apls/default.apl.json"), c)


def warrior(talents, rotation, two_weapons):
    stone = ids("elemental_sharpening_stone")[0]
    c = dict(flaskId=ids("flask_of_natural_aggression")[0], foodId=ids("smoked_desert_dumplings")[0], mhImbueId=stone,
             extraIds=ids("goblin_sapper_charge", "juju_power", "juju_might", "r_o_i_d_s", "dragonbreath_chili"),
             elixirIds=ids("elixir_of_the_mongoose"), resourcePotId=ids("mighty_rage_potion")[0])
    if two_weapons:
        c["ohImbueId"] = stone
    options = dict(classOptions=dict(queueDelay=250, startingRage=50, useBattleShout=True,
                                     defaultStance="WarriorStanceBerserker", stanceSnapshot=True))
    return melee("ClassWarrior", "RaceOrc", "dpsWarrior", options, talents,
                 load(f"warrior/dps/apls/{rotation}.apl.json"), c)


def cat():
    c = dict(flaskId=ids("flask_of_natural_aggression")[0], foodId=ids("swiftstrike_steak")[0],
             conjuredId=ids("demonic_rune")[0], mhImbueId=ids("dense_weightstone")[0],
             extraIds=ids("juju_might", "ground_scorpok_assay", "juju_power", "dragonbreath_chili"),
             elixirIds=ids("elixir_of_the_mongoose", "greater_mageblood_elixir"),
             resourcePotId=ids("major_mana_potion")[0], offensivePotId=ids("mighty_rage_potion")[0])
    rotation = parse("druid/feralcat/apls/adaptive.apl.siml")["player"]["rotation"]
    return melee("ClassDruid", "RaceTauren", "feralCatDruid", dict(assumeBleedActive=True),
                 "050021-53200032123012125001-055", rotation, c)


def retribution():
    s = preset("paladin/retribution/defaults.siml", "paladin/retribution/builds/holy_shock.siml")
    s["player"]["rotation"] = parse("paladin/retribution/apls/holy_shock.apl.siml")["player"]["rotation"]
    return s


def warlock(build):
    b = load(f"warlock/dps/builds/{build}.build.json")
    s = preset("priest/dps/defaults.siml")  # its fight
    b["player"].pop("database", None)
    return dict(s, player=b["player"], raid_buffs=b.get("raidBuffs", {}), party_buffs=b.get("partyBuffs", {}),
                debuffs=b.get("debuffs", {}))


def mage(talents, rotation):
    s = preset("priest/dps/defaults.siml")  # its fight
    s["raid_buffs"] = dict(prayerOfSpirit=True, arcaneIntellect=True, markOfTheWild=True, powerWordFortitude=True,
                           moonkinAura=True)
    s["party_buffs"] = dict(manaSpringTotem=2, manaTideTotems=1, darkInspiration=5)
    s["debuffs"] = dict(curseOfElements=True, judgementOfWisdom=True)
    s["player"] = dict(
        name="Mage", race="RaceGnome", equipment={"items": []}, talentsString=talents,
        consumables=dict(flaskId=13512, elixirIds=[13454, 250348, 250341, 250329], foodId=13933, mhImbueId=20750,
                         mhWeaponImbueId=277502, resourcePotId=13444),
        buffs=dict(greaterBlessingOfKings=True, greaterBlessingOfWisdom=1),
        mage=dict(options=dict(classOptions=dict(defaultMageArmor="MageArmorMageArmor"))),
        profession1="Engineering", profession2="Tailoring", rotation=load(f"mage/dps/apls/{rotation}.apl.json"),
        reactionTimeMs=150, reactionTimeMaxMs=350, channelClipDelayMs=100, channelClipDelayMaxMs=250,
        distanceFromTarget=20, **{"class": "ClassMage"})
    return s


def hunter(build):
    return lambda: preset("hunter/dps/defaults.siml", f"hunter/dps/builds/{build}.siml")


def spec(path):
    return lambda: preset(path + "/defaults.siml")


CASTER = dict(caster=True, mana=True)
ARCANE, FIRE = "050205223101311531-5500003-003", "0502052001001-55500001230133031-003"
FROST = "203205-5-053500011121331251"
BUILDS = {  # in the order of each class's talent trees: a graph's colours follow it
    "Balance": Build("druid", 1, None, spec("druid/balance"), ("arcane", "nature"), **CASTER),
    "Feral": Build("druid", 2, None, cat, mana=True),
    "Beast Mastery": Build("hunter", 5, 1, hunter("bm"), mana=True, ranged=True),
    "Marksmanship": Build("hunter", 5, 2, hunter("mm"), mana=True, ranged=True),
    "Survival (ranged)": Build("hunter", 5, 3, hunter("sv"), build="ranged", mana=True, ranged=True),
    "Survival (melee)": Build("hunter", 5, 3, hunter("sv_melee"), mana=True),
    "Survival (weave)": Build("hunter", 5, 3, hunter("sv_weave"), build="weave", mana=True),
    "Arcane": Build("mage", 6, 1, lambda: mage(ARCANE, "arcane"), ("arcane",), **CASTER),
    "Fire": Build("mage", 6, 2, lambda: mage(FIRE, "deepFire"), ("fire",), **CASTER),
    "Frost": Build("mage", 6, 3, lambda: mage(FROST, "frost"), ("frost",), **CASTER),
    "Retribution": Build("paladin", 9, None, retribution, ("holy",), mana=True),
    "Shadow": Build("priest", 10, None, spec("priest/dps"), ("shadow",), **CASTER),
    "Assassination": Build("rogue", 11, 1, lambda: rogue("00530311231251031-32030302020103-001", False)),
    "Combat": Build("rogue", 11, 2, lambda: rogue("00530320201-3200132202012321551", True)),
    "Subtlety": Build("rogue", 11, 3, lambda: rogue("005320012-320002-025210231321101151", True)),
    "Elemental": Build("shaman", 12, None, spec("shaman/elemental"), ("nature",), **CASTER),
    "Enhancement": Build("shaman", 13, None, spec("shaman/enhancement"), ("nature",), mana=True),
    "Affliction": Build("warlock", 15, 1, lambda: warlock("sm_ruin"), ("shadow",), **CASTER),
    "Demonology": Build("warlock", 15, 2, lambda: warlock("demo_shadow_brand"), ("shadow", "fire"), **CASTER),
    "Destruction": Build("warlock", 15, 3, lambda: warlock("destro"), ("fire", "shadow"), **CASTER),
    "Arms": Build("warrior", 16, 1, lambda: warrior("30303213132215201-05050005012-1", "arms", False)),
    "Fury": Build("warrior", 16, 2, lambda: warrior("30303213102-050530035122100231", "fury", True)),
}


def stats(b):
    """LOLA's stat names -> WoWSims', for the stats that can matter to a build; and the weapon stats."""
    out = {}
    if b.caster:
        out["spellDamage"] = "StatSpellDamage"
    else:
        out.update(strength="StatStrength", agility="StatAgility", attackPower="StatAttackPower")
        if b.cls == "hunter":
            out["rangedAttackPower"] = "StatRangedAttackPower"
        elif b.school:
            out["spellDamage"] = "StatSpellDamage"
    for s in b.school:
        out[s + "Damage"] = f"Stat{s.capitalize()}Damage"
    out.update(hit="StatHitRating", crit="StatCritRating", haste="StatHasteRating")
    if not b.caster:
        out.update(expertise="StatExpertiseRating", armorPenetration="StatArmorPenetration")
    if b.mana:
        out.update(intellect="StatIntellect", spirit="StatSpirit", mp5="StatMP5")
    weapons = {} if b.caster else {"mainHandDps": "PseudoStatMainHandDps", "offHandDps": "PseudoStatOffHandDps"}
    if b.cls == "hunter":
        weapons["rangedDps"] = "PseudoStatRangedDps"
    return out, weapons


def reference(b):
    """The stat the weights are compared in: its weight is 1."""
    return "spellDamage" if b.caster else "agility" if b.cls == "hunter" else "attackPower"


def settings(name):
    return copy.deepcopy(BUILDS[name].settings())
