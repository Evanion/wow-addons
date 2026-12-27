"""Reads the game's combat log (Logs/WoWCombatLog*.txt, advanced logging on) into anonymous fights.

  python scripts/read-combat-log.py LOG [OUT.json]

Per boss fight: players as P1..Pn with their stats, talents, gear [item, level, enchant] and buffs at the pull, and
every event as [ms, kind, source, target, spell, amount, over, crit]. An amount holds its overhealing or overkill.
"state" rows are a player's [ms, "state", player, "-", power type, health, power, max health]. No names, GUIDs or servers of players go out; creatures go out by
their number. The map from GUID to P-number lives only in memory."""
import csv, datetime as dt, json, re, sys, collections
DMG = {"SPELL_DAMAGE": 31, "SPELL_PERIODIC_DAMAGE": 31, "RANGE_DAMAGE": 31, "DAMAGE_SHIELD": 31, "SWING_DAMAGE": 28, "ENVIRONMENTAL_DAMAGE": 29}
HEAL = ("SPELL_HEAL", "SPELL_PERIODIC_HEAL")
STATS = "str agi sta int spi".split()
def when(s):
    d, _, r = s.partition(" ")
    h, m, x = r.split(":")
    mo, da, y = map(int, d.split("/"))
    return dt.date(y, mo, da).toordinal() * 86400000 + (int(h) * 3600 + int(m) * 60) * 1000 + round(float(x) * 1000)
def num(x):
    try: return int(float(x))
    except ValueError: return 0
def split(s):                                        # COMBATANT_INFO: commas at the top level only
    out, depth, cur, q = [], 0, "", False
    for ch in s:
        if ch == '"': q = not q
        if not q and ch in "([": depth += 1
        if not q and ch in ")]": depth -= 1
        if ch == "," and not depth and not q: out.append(cur); cur = ""
        else: cur += ch
    return out + [cur]
def combatant(s):
    f = split(s); t = [x for x in f if x.startswith("[")]
    tal = [[int(b), int(c)] for a, b, c in re.findall(r"\((\d+),(\d+),(\d+)\)", t[0])] if t else []
    gear = []
    for it in split(t[1][1:-1]) if len(t) > 1 else []:
        m = re.match(r"\((\d+),(\d+),\(([\d,]*)\)", it)
        if m: gear.append([int(m[1]), int(m[2]), int((m[3] or "0").split(",")[0] or 0)])
    auras = [int(x) for x in re.findall(r",(\d+),\d+(?=,|\])", t[2])] if len(t) > 2 else []
    return dict(stats=dict(zip(STATS, map(num, f[3:8]))), raw=[num(x) for x in f[2:f.index(t[0])]] if t else [], talents=tal, gear=gear, auras=auras)
def read(path):
    e, out = None, []
    for line in open(path, encoding="utf8", errors="replace"):
        a, _, b = line.rstrip("\r\n").partition("  "); ev = b.partition(",")[0]
        if ev == "ENCOUNTER_START":
            f = next(csv.reader([b])); ids = {}
            e = dict(id=int(f[1]), boss=f[2], size=int(f[4]), players={}, events=[], _t=when(a)); continue
        if not e: continue
        def who(g):
            if g.startswith("Player"): return ids.setdefault(g, "P%d" % (len(ids) + 1))
            if g.startswith(("Pet", "Creature", "Vehicle")): return g.split("-")[0][0] + g.split("-")[5]
            return "-"
        if ev == "ENCOUNTER_END":
            f = next(csv.reader([b])); e["won"] = f[5] == "1"; e["ms"] = int(f[6]); del e["_t"]; out.append(e); e = None; continue
        if ev == "COMBATANT_INFO":
            e["players"][who(b.split(",")[1])] = combatant(b); continue
        f = next(csv.reader([b])); t = when(a) - e["_t"]
        if len(f) < 9: continue
        s, d = who(f[1]), who(f[5]); sp = num(f[9]) if not ev.startswith(("SWING", "ENV")) and len(f) > 9 else 0
        pw = None  # where the advanced fields start, when they are a player's
        if ev in DMG and len(f) > DMG[ev]:
            k = DMG[ev]; e["events"].append([t, "dmg", s, d, sp, num(f[k]), max(0, num(f[k + 2])), 0])
            if ev != "SWING_DAMAGE" and ev != "ENVIRONMENTAL_DAMAGE": pw = 12
        elif ev in HEAL:
            # amount, base amount, overhealing, absorbed, critical. The amount is all of it, overhealing included.
            e["events"].append([t, "tick" if "PERIODIC" in ev else "heal", s, d, sp, num(f[31]), num(f[33]), int(f[35] == "1")]); pw = 12
        elif ev == "SPELL_CAST_SUCCESS": e["events"].append([t, "cast", s, d, sp, 0, 0, 0]); pw = 12
        elif ev in ("SPELL_ENERGIZE", "SPELL_PERIODIC_ENERGIZE"): e["events"].append([t, "gain", s, d, sp, num(f[31]), num(f[32]), num(f[33])]); pw = 12
        elif ev in ("SPELL_AURA_APPLIED", "SPELL_AURA_REFRESH", "SPELL_AURA_REMOVED") and d[0] == "P": e["events"].append([t, ev[11:].lower(), s, d, sp, 0, 0, 0])
        elif ev == "UNIT_DIED": e["events"].append([t, "died", s, d, 0, 0, 0, 0])
        if pw and len(f) > 25 and f[pw].startswith("Player"):
            e["events"].append([t, "state", who(f[pw]), "-", num(f[22].split("|")[0]), num(f[14]), num(f[23].split("|")[0]), num(f[15])])  # power type, health, power, max health
    return out
if __name__ == "__main__":
    r = read(sys.argv[1])
    if len(sys.argv) > 2: json.dump(r, open(sys.argv[2], "w"))
    for e in r: print(e["boss"], e["ms"], len(e["players"]), len(e["events"]))
