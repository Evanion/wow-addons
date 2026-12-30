"""Writes Generated/Consumables.lua: which item a buff or a weapon's temporary enchant comes from.

  python3 scripts/build-consumables.py      (scripts/generate.sh runs it)

From the WoWSims "forever" data (MIT, https://github.com/wowsims/forever), one commit of it; ids only, the game has the
names. Eating a dish casts a spell that, after ten seconds, puts "Well Fed" on you: many dishes share one such buff, so
each buff lists all of them, by the strength the game gives with it."""
import collections, json, os, re, urllib.request

REF = "453ed0895afbaaad7c5c83fc7606333c423c56fe"  # v1.0.99, 2026-12-19
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FLASK, FOOD, IMBUE, ELIXIR, WEAPON_IMBUE = 2, 3, 6, 11, 13  # their ConsumableType


def fetch(path):
    local = os.path.join(HERE, ".cache", REF, os.path.basename(path))
    if not os.path.exists(local):
        os.makedirs(os.path.dirname(local), exist_ok=True)
        url = f"https://raw.githubusercontent.com/wowsims/forever/{REF}/{path}"
        with urllib.request.urlopen(url, timeout=60) as r:
            data = r.read()
        with open(local, "wb") as f:
            f.write(data)
    with open(local, encoding="utf-8") as f:
        return f.read()


def ids(items):
    return "{ " + ", ".join(map(str, sorted(items))) + " }"


items = json.loads(fetch("assets/database/db.json"))["consumables"]
go = fetch("sim/core/spelldata/spells_auto_gen.go")
well_fed = {int(i) for i in re.findall(r'^\t\{ID: (\d+), Name: "Well Fed"', go, re.M)}
eating = collections.defaultdict(list)  # the spell a dish casts -> (the buff, its strength)
for spell, rest in re.findall(r"\{ID: \d+, SpellID: (\d+), (.*)\},?$", go, re.M):
    trigger = re.search(r"TriggerID: (\d+)", rest)
    if trigger and int(trigger[1]) in well_fed:
        points = re.search(r"BasePoints: (-?\d+)", rest)
        eating[int(spell)].append((int(trigger[1]), int(points[1]) if points else 0))

drinks, food, weapon = (collections.defaultdict(set) for _ in range(3))
dishes = collections.defaultdict(lambda: collections.defaultdict(set))
for x in items:
    buffs = [e["buffId"] for e in x.get("itemEffects", []) if e.get("buffId")]
    kind = x.get("type")
    if kind in (FLASK, ELIXIR) or x.get("countsWithElixirs"):
        for b in buffs:
            drinks[b].add(x["id"])
    elif kind == FOOD:
        for b in buffs:
            for fed, points in [(b, 0)] if b in well_fed else eating[b]:
                dishes[fed][points].add(x["id"])
    elif kind in (IMBUE, WEAPON_IMBUE) and x.get("temporaryEnchant"):
        weapon[x["temporaryEnchant"]["effectId"]].add(x["id"])
assert len(drinks) > 50 and len(dishes) > 8 and len(weapon) > 30, (len(drinks), len(dishes), len(weapon))

out = ["-- Written by scripts/build-consumables.py: do not edit. WoWSims forever " + REF[:12] + " (MIT).",
       "local _, ns = ...", "ns.Consumables = {", "  drinks = { -- [buff] = the flasks or elixirs that give it"]
out += [f"    [{b}] = {ids(v)}," for b, v in sorted(drinks.items())]
out += ["  },", "  food = { -- [buff] = { [its strength] = the dishes that give it }"]
out += [f"    [{b}] = {{ " + ", ".join(f"[{p}] = {ids(v)}" for p, v in sorted(by.items())) + " }," for b, by in sorted(dishes.items())]
out += ["  },", "  weapon = { -- [temporary enchant] = the oils, stones, poisons and scrolls that give it"]
out += [f"    [{e}] = {ids(v)}," for e, v in sorted(weapon.items())]
out += ["  },", "}", ""]
os.makedirs(os.path.join(HERE, "Generated"), exist_ok=True)
with open(os.path.join(HERE, "Generated", "Consumables.lua"), "w", encoding="utf-8", newline="\n") as f:
    f.write("\n".join(out))
print(f"Generated/Consumables.lua: {len(drinks)} flasks and elixirs, {len(dishes)} food buffs, {len(weapon)} weapon enchants")
