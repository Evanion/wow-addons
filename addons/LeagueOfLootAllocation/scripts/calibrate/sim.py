"""Talks to a WoWSims Forever simulator running on this computer, and reads its presets (.siml and .json)."""
import copy
import json
import os
import re
import sys
import urllib.request
from concurrent.futures import ThreadPoolExecutor

from pb import P

VERSION = "v1.0.99"  # the simulator's release and the tag its presets are read from: change both together
HOST = os.environ.get("WOWSIMS_HOST", "http://127.0.0.1:3399")
REPO = "wowsims/forever"
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
CACHE = os.path.join(ROOT, ".cache", "wowsims", VERSION)
SPECS = os.path.join(CACHE, "ui", "specs")


def get(url):
    with urllib.request.urlopen(url, timeout=120) as r:
        return r.read()


def fetch():
    """The simulator's messages, presets and item data, downloaded once into .cache/."""
    done = os.path.join(CACHE, "fetched")
    if os.path.exists(done):
        return
    tree = json.loads(get(f"https://api.github.com/repos/{REPO}/git/trees/{VERSION}?recursive=1"))["tree"]
    want = [t["path"] for t in tree if re.match(r"proto/\w+\.proto$|ui/specs/.*\.(siml|json)$", t["path"])]

    def one(path):
        local = os.path.join(CACHE, *path.split("/"))
        if not os.path.exists(local):
            data = get(f"https://raw.githubusercontent.com/{REPO}/{VERSION}/{path}")
            os.makedirs(os.path.dirname(local), exist_ok=True)
            with open(local, "wb") as f:
                f.write(data)

    with ThreadPoolExecutor(6) as ex:
        list(ex.map(one, want))
    with open(os.path.join(CACHE, "db.json"), "wb") as f:
        f.write(get(HOST + "/forever/assets/database/db.json"))
    open(done, "w").close()
    print("fetched", len(want), "files of", REPO, VERSION, file=sys.stderr)


fetch()
proto = P(os.path.join(CACHE, "proto"))


def call(path, request, result, body):
    data = proto.enc(request, body)
    r = urllib.request.Request(HOST + path, data, {"Content-Type": "application/x-protobuf"})
    with urllib.request.urlopen(r, timeout=900) as x:
        out = proto.dec(result, x.read())
    if out.get("error"):
        raise RuntimeError(str(out["error"])[:600])
    return out


# --- item data --------------------------------------------------------------------------------------------------------
with open(os.path.join(CACHE, "db.json"), encoding="utf-8") as _f:
    DB = json.load(_f)
ITEMS = {i["id"]: i for i in DB["items"]}
ENCHANTS = {}
for _e in DB["enchants"]:
    ENCHANTS.setdefault(_e["effectId"], []).append(_e)


def ident(s):
    return re.sub(r"_+", "_", re.sub(r"[^a-z0-9]", "_", s.lower().replace("'", ""))).strip("_")


CONSUMABLES = {ident(c["name"]): c["id"] for c in DB["consumables"]}


def keep(message, row):
    fields = {k.replace("_", "").lower() for k in proto.msg[message]}
    return {k: v for k, v in row.items() if k.replace("_", "").lower() in fields}


def with_database(player):
    """The player with the item data its gear needs: the simulator's server holds none of its own."""
    rows = list(player["equipment"]["items"])
    items = {x["id"] for x in rows if x.get("id")}
    enchants = {x["enchant"] for x in rows if x.get("enchant")}
    suffixes = {x.get("random_suffix") or x.get("randomSuffix") for x in rows} - {None, 0}
    missing = [i for i in items if i not in ITEMS] + [f"enchant {e}" for e in enchants if e not in ENCHANTS]
    if missing:
        raise KeyError(missing)
    return dict(player, database=dict(
        items=[keep("SimItem", ITEMS[i]) for i in sorted(items)],
        enchants=[keep("SimEnchant", x) for e in sorted(enchants) for x in ENCHANTS[e]],
        randomSuffixes=[r for r in DB["randomSuffixes"] if r["id"] in suffixes],
        consumables=DB["consumables"],
        spellEffects=DB.get("spellEffects", []),
        itemEffectRandPropPoints=DB.get("itemEffectRandPropPoints", []),
    ))


# --- presets ----------------------------------------------------------------------------------------------------------
def load(path):
    with open(os.path.join(SPECS, path), encoding="utf-8") as f:
        return json.load(f)


def _blocks(text):
    out = []
    for line in text.splitlines():
        if not line.strip() or line.startswith("//"):
            continue
        if line[0].isspace() and out:
            out[-1] += "\n" + line
        else:
            out.append(line)
    return out


def _flatten(path, seen):
    """One .siml file with its `use` lines followed: the server's parser takes one text."""
    path = os.path.normpath(path)
    r = {"spec": None, "talents": None, "vars": {}, "defs": [], "sections": {}}
    if path in seen:
        return r
    seen.add(path)
    overrides, bare = [], []
    with open(path, encoding="utf-8") as f:
        blocks = _blocks(f.read())
    for b in blocks:
        word = b.split()[0]
        if word == "siml":
            continue
        if word in ("spec", "talents"):
            r[word] = b
        elif word == "var":
            n = re.match(r"var\s+(?:\$\{([^}]*)\}|\$(\w+))\s*=", b)
            r["vars"][ident(n.group(1) or n.group(2))] = b
        elif word == "def":
            r["defs"].append(b)
        elif word == "use":
            m = re.match(r'use\s+"([^"]+)"(?:\s+with\s+(.*))?$', b, re.S)
            u = _flatten(os.path.join(os.path.dirname(path), m.group(1)), seen)
            for k, v in u["vars"].items():
                r["vars"].setdefault(k, v)
            r["defs"] += u["defs"]
            for k, v in u["sections"].items():
                r["sections"].setdefault(k, v)
            for a in re.split(r",\s*(?=\$)", m.group(2) or ""):
                if a:
                    n, v = a.split("=", 1)
                    overrides.append((ident(n), v.strip()))
        elif re.match(r'^(group ".*?"|\w+):', b):
            r["sections"][re.match(r'^(group ".*?"|\w+):', b).group(1)] = b
        else:
            bare.append("  " + b)
    if bare:
        if not path.endswith(".gear.siml"):
            raise ValueError((path, bare[:3]))
        r["sections"]["gear"] = "gear:\n" + "\n".join(bare)
    for n, v in overrides:
        r["vars"][n] = re.sub(r"=.*", lambda _: "= " + v, r["vars"][n], count=1, flags=re.S)
    return r


def parse(path):
    r = _flatten(os.path.join(SPECS, path), set())
    parts = ["siml 1", r["spec"], r["talents"], *r["vars"].values(), *r["defs"], *r["sections"].values()]
    text = "\n".join(x for x in parts if x) + "\n"
    o = call("/simlParse", "SimlParseRequest", "SimlParseResult", {"path": "x.siml", "text": text})
    errors = [d for d in o.get("diagnostics", []) if not d.get("warning")]
    if errors or not o.get("settings"):
        raise RuntimeError((path, errors[:3]))
    return o["settings"]


def preset(defaults, build=None):
    """A spec's default settings, with one of its builds (talents, rotation, consumables) on top."""
    s = copy.deepcopy(parse(defaults))
    if build:
        def merge(a, b):
            for k, v in b.items():
                if isinstance(v, dict) and isinstance(a.get(k), dict):
                    merge(a[k], v)
                else:
                    a[k] = v

        mine = s["player"]
        for k, v in parse(build)["player"].items():
            if k in ("equipment", "consumables", "rotation", "talents_string"):
                mine[k] = v
            elif isinstance(v, dict) and isinstance(mine.get(k), dict):
                merge(mine[k], v)
            elif v:
                mine[k] = v
    return s


def talents(player):
    return player.get("talents_string") or player.get("talentsString")


def talent_spells(cls, string):
    """A talent string as {spell id: rank}, by the order in the class's talents message."""
    with open(os.path.join(CACHE, "proto", cls.lower() + ".proto"), encoding="utf-8") as f:
        text = f.read()
    text = text[text.index("message %sTalents" % cls.capitalize()):]
    tabs = []
    for line in text[:text.index("\n}")].splitlines()[1:]:
        if re.match(r"\s*//", line):
            tabs.append([])
        m = re.search(r"talent_spell_id\) = (\d+)", line)
        if m:
            tabs[-1].append(int(m.group(1)))
    out = {}
    for tab, ranks in zip([t for t in tabs if t], string.split("-")):
        out.update({spell: int(n) for spell, n in zip(tab, ranks) if int(n)})
    return out


# --- simulating -------------------------------------------------------------------------------------------------------
def equip(settings, gear):
    s = copy.deepcopy(settings)
    s["player"]["equipment"] = gear
    for k in ("item_swap", "itemSwap", "enableItemSwap", "enable_item_swap"):
        s["player"].pop(k, None)  # LOLA's sets have one set of weapons
    return s


def fight(settings, seconds):
    return dict(copy.deepcopy(settings["encounter"]), duration=seconds)


def dps(settings, seconds, iterations):
    raid = dict(
        parties=[dict(players=[with_database(settings["player"])], buffs=settings.get("party_buffs", {}))],
        numActiveParties=1,
        buffs=settings.get("raid_buffs", {}),
        debuffs=settings.get("debuffs", {}),
    )
    r = call("/raidSim", "RaidSimRequest", "RaidSimResult", dict(
        raid=raid, encounter=fight(settings, seconds), simOptions=dict(iterations=iterations, randomSeed=7)))
    return r["raid_metrics"]["dps"]["avg"]


def stat_weights(settings, seconds, iterations, stats, pseudo, reference, less_hit=0):
    """{stat: [dps a point, 95% margin]}; less_hit: measured with that much hit rating taken off first."""
    s = copy.deepcopy(settings)
    if less_hit:
        bonus = [0.0] * 40
        bonus[proto.enum["Stat"]["StatHitRating"]] = -less_hit
        s["player"]["bonus_stats"] = {"stats": bonus}
    r = call("/statWeights", "StatWeightsRequest", "StatWeightsResult", dict(
        player=with_database(s["player"]),
        raidBuffs=s.get("raid_buffs", {}),
        partyBuffs=s.get("party_buffs", {}),
        debuffs=s.get("debuffs", {}),
        encounter=fight(s, seconds),
        simOptions=dict(iterations=iterations, randomSeed=11),
        statsToWeigh=list(stats.values()),
        pseudoStatsToWeigh=list(pseudo.values()),
        epReferenceStat=reference,
        hpsReferenceStat=reference,
    ))["dps"]
    margin = 1.96 / (iterations / 2) ** 0.5
    out = {}
    for names, field, enum in ((stats, "stats", "Stat"), (pseudo, "pseudo_stats", "PseudoStat")):
        for k, v in names.items():
            i = proto.enum[enum][v]
            out[k] = [round(r["weights"][field][i], 4), round(r["weights_stdev"][field][i] * margin, 4)]
    return out
