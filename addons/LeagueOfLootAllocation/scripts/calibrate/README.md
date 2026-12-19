# Measuring LOLA's scales

These scripts measure what each stat is worth to a build, and how much damage LOLA's best sets do, with
[WoWSims Forever](https://github.com/wowsims/forever) (MIT) running on your own computer. Run them again after a
balance patch, a new WoWSims release or a change to LOLA's scales.

## Run

1. Download the WoWSims Forever release named in `sim.py` (`VERSION`) and start it:
   `wowsimforever -nvc -launch=false -host 127.0.0.1:3399`
2. `python scripts/calibrate/measure.py` measures every build, with all cores busy for some minutes. Name some to measure only
   those: `python scripts/calibrate/measure.py "Shadow,Arcane"`.
3. Write what you conclude in `scripts/analysis/notes.json`.
4. `python scripts/calibrate/pages.py` writes the pages in `docs/research/scales/`.

It needs Lua 5.1 (on Windows: in WSL). The presets and item data are downloaded once, into `.cache/`.

## The data

`scripts/analysis/<class>/<build>.json`, one file a build, for the addon's build script to read:

| Field | What it is |
|---|---|
| `spec`, `tree`, `style` | What `Scales.DefaultRef` takes to choose the build's scale |
| `unit` | The stat the weights are compared in |
| `lola` | LOLA's scale for the build when it was measured: its name, weights with the talents counted, caps in rating |
| `gear` | LOLA's best set at five steps: average item level, score, `items` as `[slot, item, enchant]` (WoWSims' slot order, from 0) and damage per second by the fight's length in seconds |
| `weights` | By step and fight length: `stat: [damage per second a point, 95% margin]`. Divide by the unit's to compare with a scale |
| `hitShort` | Hit, measured with 40 hit rating taken off: what it is worth before the cap |

## What the numbers leave out

- One target that stands still, with full raid buffs and consumables. Movement, adds, deaths and fights alone are not
  in them.
- They depend on WoWSims' rotations and on its model of Forever, which still changes.
- A weight holds near the gear it was measured in: hit is worth nothing past its cap.
- The sets leave out what a build's rotation can't use (`usable` in `lola.lua`) and enchants WoWSims does not list.
- Warcraft Logs was read to check the results. Only conclusions are kept here, never players, guilds or reports.
