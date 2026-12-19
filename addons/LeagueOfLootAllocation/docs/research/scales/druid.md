# Druid

Written by `scripts/calibrate/pages.py`: do not edit. Conclusions are in `scripts/analysis/notes.json`.

## Balance

**Kept.** Every weight is close to the simulator's.

| LOLA's best set | Item level | 3 min | 5 min |
|---|---:|---:|---:|
| Item level 50 at most | 43 | 663 | 657 |
| Item level 56 at most | 49 | 733 | 729 |
| Pre-raid | 62 | 859 | 855 |
| Raid, item level 66 at most | 64 | 924 | 918 |
| Raid | 67 | 969 | 962 |

What one point is worth, next to LOLA's scale (`preset:1`); spell damage is 1:

| Stat | LOLA | Pre-raid, 3 min | Pre-raid, 5 min | Raid, 3 min | Raid, 5 min |
|---|---:|---:|---:|---:|---:|
| Spell damage | 1.00 | 1.00 ± 0.00 | 1.00 ± 0.00 | 1.00 ± 0.00 | 1.00 ± 0.00 |
| Arcane damage | 0.62 | 0.65 ± 0.00 | 0.65 ± 0.00 | 0.66 ± 0.00 | 0.66 ± 0.00 |
| Nature damage | 0.38 | 0.35 ± 0.00 | 0.35 ± 0.00 | 0.34 ± 0.00 | 0.34 ± 0.00 |
| Hit, in this gear | 1.15 | 1.13 ± 0.10 | 1.04 ± 0.09 | 0.00 ± 0.00 | 0.00 ± 0.00 |
| Crit | 0.71 | 0.71 ± 0.04 | 0.71 ± 0.04 | 0.72 ± 0.04 | 0.73 ± 0.04 |
| Haste | 1.00 | 0.92 ± 0.10 | 0.94 ± 0.09 | 0.89 ± 0.11 | 0.90 ± 0.10 |
| Intellect | 0.23 | 0.22 ± 0.05 | 0.19 ± 0.05 | 0.24 ± 0.05 | 0.24 ± 0.06 |
| Mana per 5 | 0.08 | 0.07 ± 0.06 | 0.08 ± 0.06 | 0.03 ± 0.06 | 0.09 ± 0.06 |
| Hit, 40 rating short of it | 1.15 | 1.17 ± 0.14 | 1.22 ± 0.13 | 0.86 ± 0.20 | 0.93 ± 0.16 |

WoWSims Forever v1.0.99, 2026-12-19, talents `5532220115001321--5553`.

## Feral

**Kept.** Every weight is close. Haste is worth a little more (1.1) than LOLA counts (0.85), hit and expertise a little less.

| LOLA's best set | Item level | 3 min | 5 min |
|---|---:|---:|---:|
| Item level 50 at most | 43 | 800 | 792 |
| Item level 56 at most | 50 | 850 | 844 |
| Pre-raid | 62 | 997 | 988 |
| Raid, item level 66 at most | 64 | 1,018 | 1,009 |
| Raid | 68 | 1,097 | 1,088 |

What one point is worth, next to LOLA's scale (`preset:2`); attack power is 1:

| Stat | LOLA | Pre-raid, 3 min | Pre-raid, 5 min | Raid, 3 min | Raid, 5 min |
|---|---:|---:|---:|---:|---:|
| Strength | 2.64 | 2.40 ± 0.00 | 2.40 ± 0.00 | 2.40 ± 0.00 | 2.40 ± 0.00 |
| Agility | 2.70 | 2.61 ± 0.07 | 2.64 ± 0.06 | 2.53 ± 0.06 | 2.52 ± 0.05 |
| Attack power | 1.00 | 1.00 ± 0.00 | 1.00 ± 0.00 | 1.00 ± 0.00 | 1.00 ± 0.00 |
| Hit, in this gear | 2.35 | 1.99 ± 0.21 | 1.95 ± 0.17 | 1.73 ± 0.19 | 1.82 ± 0.16 |
| Crit | 2.14 | 1.95 ± 0.06 | 1.98 ± 0.06 | 1.89 ± 0.06 | 1.88 ± 0.05 |
| Haste | 0.85 | 1.09 ± 0.23 | 1.08 ± 0.18 | 1.10 ± 0.21 | 1.08 ± 0.17 |
| Expertise | 2.25 | 1.91 ± 0.21 | 1.91 ± 0.17 | 1.68 ± 0.19 | 1.77 ± 0.16 |
| Armor penetration | 0.34 | 0.33 ± 0.00 | 0.32 ± 0.00 | 0.34 ± 0.00 | 0.34 ± 0.00 |
| Intellect | 0.22 | 0.11 ± 0.04 | 0.18 ± 0.07 | 0.01 ± 0.01 | 0.05 ± 0.03 |
| Spirit | 0.08 | 0.03 ± 0.03 | 0.12 ± 0.06 | 0.00 ± 0.01 | 0.02 ± 0.03 |
| Mana per 5 | 0.00 | 0.19 ± 0.05 | 0.38 ± 0.09 | 0.02 ± 0.01 | 0.13 ± 0.05 |
| Main hand DPS | 9.00 | 8.76 ± 0.01 | 8.73 ± 0.01 | 8.88 ± 0.01 | 8.86 ± 0.01 |
| Hit, 40 rating short of it | 2.35 | 2.24 ± 0.30 | 2.32 ± 0.25 | 1.84 ± 0.28 | 1.93 ± 0.23 |

WoWSims Forever v1.0.99, 2026-12-19, talents `050021-53200032123012125001-055`.
