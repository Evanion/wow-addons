#!/usr/bin/env python3
"""Writes docs/research/scales/*.md from scripts/analysis/: the measured numbers and the conclusions in notes.json.

    python scripts/calibrate/pages.py
"""
import glob
import json
import os

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
DATA = os.path.join(ROOT, "scripts", "analysis")
OUT = os.path.join(ROOT, "docs", "research", "scales")
LABELS = {
    "spellDamage": "Spell damage", "attackPower": "Attack power", "rangedAttackPower": "Ranged attack power",
    "agility": "Agility", "strength": "Strength", "intellect": "Intellect", "spirit": "Spirit", "mp5": "Mana per 5",
    "hit": "Hit, in this gear", "hitShort": "Hit, 40 rating short of it", "crit": "Crit", "haste": "Haste",
    "expertise": "Expertise", "armorPenetration": "Armor penetration", "mainHandDps": "Main hand DPS",
    "offHandDps": "Off hand DPS", "rangedDps": "Ranged DPS",
}
LABELS.update({s + "Damage": s.capitalize() + " damage" for s in ("arcane", "fire", "frost", "nature", "shadow", "holy")})
STEPS = {"ilvl50": "Item level 50 at most", "ilvl56": "Item level 56 at most", "preRaid": "Pre-raid",
         "raid66": "Raid, item level 66 at most", "raid": "Raid"}
SMALL = 0.06  # weights below this, in both, are left out of a page


def table(head, rows):
    line = "|" + "|".join(["---"] + ["---:"] * (len(head) - 1)) + "|"
    return "\n".join(["| " + " | ".join(head) + " |", line, *("| " + " | ".join(r) + " |" for r in rows)])


def weights(d):
    unit, mine = d["unit"], d["lola"]["weights"]
    columns = [(step, t) for step in d["weights"] for t in d["weights"][step]]
    rows = []
    for stat in d["weights"][columns[0][0]][columns[0][1]]:
        lola = mine.get("hit" if stat == "hitShort" else stat, 0) / mine[unit]
        cells, biggest = [], 0
        for step, t in columns:
            at = d["weights"][step][t]
            value, margin = (x / at[unit][0] for x in at[stat])
            biggest = max(biggest, abs(value))
            cells.append(f"{value:.2f} ± {margin:.2f}")
        if max(lola, biggest) >= SMALL:
            rows.append([LABELS[stat], f"{lola:.2f}", *cells])
    return table(["Stat", "LOLA", *(f"{STEPS[s]}, {int(t) // 60} min" for s, t in columns)], rows)


def gear(d):
    return table(["LOLA's best set", "Item level", "3 min", "5 min"],
                 [[STEPS[g["step"]], f"{g['ilvl']:.0f}", *(f"{g['dps'][t]:,.0f}" for t in ("180", "300"))] for g in d["gear"]])


def main():
    with open(os.path.join(DATA, "notes.json"), encoding="utf-8") as f:
        notes = json.load(f)
    classes = {}
    for file in sorted(glob.glob(os.path.join(DATA, "*", "*.json"))):
        with open(file, encoding="utf-8") as f:
            d = json.load(f)
        classes.setdefault(d["class"], []).append(d)
    os.makedirs(OUT, exist_ok=True)
    index = []
    for cls, found in sorted(classes.items()):
        found.sort(key=lambda d: (d["spec"], d["tree"] or 0, notes["order"].index(d["build"])))
        page = [f"# {cls.capitalize()}", "", "Written by `scripts/calibrate/pages.py`: do not edit. Conclusions are in "
                "`scripts/analysis/notes.json`."]
        for d in found:
            note = notes["builds"][d["build"]]
            m = d["measured"]
            page += ["", f"## {d['build']}", "", f"**{note['status']}.** " + note["text"], "", gear(d), "",
                     f"What one point is worth, next to LOLA's scale (`{d['lola']['ref']}`); {LABELS[d['unit']].lower()} is 1:", "",
                     weights(d), "", f"{m['with']}, {m['date']}, talents `{m['talents']}`."]
            last = d["gear"][-1]["dps"]["180"]
            index.append([f"[{d['build']}]({cls}.md)", cls.capitalize(), f"{last:,.0f}", note["status"]])
        with open(os.path.join(OUT, cls + ".md"), "w", encoding="utf-8", newline="\n") as f:
            f.write("\n".join(page) + "\n")
    with open(os.path.join(OUT, "README.md"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join([
            "# How good are LOLA's scales?", "",
            "Written by `scripts/calibrate/pages.py`: do not edit.", "",
            "Each build is simulated with [WoWSims Forever](https://github.com/wowsims/forever) (MIT) in LOLA's own best "
            "sets, against one raid boss with full raid buffs. `scripts/calibrate/README.md` says how, and what the "
            "numbers leave out.", "",
            table(["Build", "Class", "Raid set, 3 min", "Scale"], index), "",
            "Not on these pages: " + notes["missing"],
        ]) + "\n")
    print("wrote", len(classes) + 1, "pages")


if __name__ == "__main__":
    main()
