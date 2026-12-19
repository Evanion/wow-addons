#!/usr/bin/env python3
"""Measures builds with WoWSims Forever and writes scripts/analysis/<class>/<build>.json. See README.md.

    python scripts/calibrate/measure.py                      # every build, some minutes
    python scripts/calibrate/measure.py "Shadow,Arcane"      # some of them
"""
import datetime
import json
import os
import re
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

import builds
import sim

OUT = os.path.join(sim.ROOT, "scripts", "analysis")
SECONDS = (180, 300)
WEIGHED_AT = ("preRaid", "raid")
RUNS_DPS, RUNS_WEIGHTS = 1200, 6000
SHORT = 40  # hit rating taken off for hitShort: what hit is worth before the cap


def slug(name):
    return re.sub(r"[^a-z]+", "-", name.lower()).strip("-")


def path(name):
    return os.path.join(OUT, builds.BUILDS[name].cls, slug(name) + ".json")


def lola(names, settings):
    """LOLA's scale and best sets for each build, from the addon's own code."""
    lines = [" ".join(str(e) for e in sorted(sim.ENCHANTS))]
    for n in names:
        b = builds.BUILDS[n]
        spells = sim.talent_spells(b.cls, sim.talents(settings[n]["player"]))
        ranks = " ".join(f"{k}={v}" for k, v in spells.items())
        lines.append(f"{n}|{b.spec}|{b.tree or ''}|{b.build or ''}|{ranks}")
    with open(os.path.join(sim.ROOT, ".cache", "calibrate.txt"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    lua = ["lua5.1"] if shutil.which("lua5.1") else ["wsl", "lua5.1"]
    r = subprocess.run([*lua, "scripts/calibrate/lola.lua", ".cache/calibrate.txt"], cwd=sim.ROOT,
                       capture_output=True, encoding="utf-8")
    if r.returncode:
        raise RuntimeError(r.stderr)
    return json.loads(r.stdout)


def gear(step):
    rows = [{} for _ in range(17)]
    for slot, item, enchant in step["items"]:
        rows[slot] = {"id": item, "enchant": enchant} if enchant else {"id": item}
    return {"items": rows}


def record(name, settings, own, dps, weights, date=None):
    """The file of one build. dps: {step: {seconds: number}}; weights: {step: {seconds: {stat: [dps, margin]}}}"""
    b = builds.BUILDS[name]
    return {
        "build": name,
        "class": b.cls,
        "spec": b.spec,
        "tree": b.tree,
        "style": b.build,
        "measured": {
            "with": "WoWSims Forever " + sim.VERSION,
            "date": date or datetime.date.today().isoformat(),
            "talents": sim.talents(settings["player"]),
            "runs": {"dps": RUNS_DPS, "weights": RUNS_WEIGHTS},
        },
        "unit": builds.reference(b),
        "lola": {k: own[k] for k in ("ref", "weights", "caps")},
        "gear": [dict(step, dps={str(s): round(dps[step["step"]][str(s)], 1) for s in SECONDS}) for step in own["gear"]],
        "weights": weights,
    }


def measure(name, settings, own):
    stats, weapons = builds.stats(builds.BUILDS[name])
    ref = stats[builds.reference(builds.BUILDS[name])]
    dps, weights = {}, {}
    for step in own["gear"]:
        s = sim.equip(settings, gear(step))
        dps[step["step"]] = {str(t): sim.dps(s, t, RUNS_DPS) for t in SECONDS}
        if step["step"] in WEIGHED_AT:
            at = weights[step["step"]] = {}
            for t in SECONDS:
                at[str(t)] = sim.stat_weights(s, t, RUNS_WEIGHTS, stats, weapons, ref)
                short = sim.stat_weights(s, t, RUNS_WEIGHTS // 2, {"hit": stats["hit"]}, {}, ref, SHORT)
                at[str(t)]["hitShort"] = short["hit"]
    return record(name, settings, own, dps, weights)


def dump(data):
    """JSON with one line per stat and set: a new measurement shows as a readable diff."""
    text = json.dumps(data, indent=1, ensure_ascii=False)
    flat = re.compile(r"\[(?:[^\[\]{}]|\[[^\[\]{}]*\])*\]")  # lists of numbers, and lists of those
    return flat.sub(lambda m: json.dumps(json.loads(m.group(0))), text) + "\n"


def save(name, data):
    os.makedirs(os.path.dirname(path(name)), exist_ok=True)
    with open(path(name), "w", encoding="utf-8", newline="\n") as f:
        f.write(dump(data))


def main():
    names = sys.argv[1].split(",") if len(sys.argv) > 1 else list(builds.BUILDS)
    settings = {n: builds.settings(n) for n in names}
    own = lola(names, settings)

    def job(n):
        save(n, measure(n, settings[n], own[n]))
        return n

    with ThreadPoolExecutor(3) as ex:
        for n in ex.map(job, names):
            print("measured", n, flush=True)


if __name__ == "__main__":
    main()
