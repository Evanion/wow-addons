# Shaman

Written by `scripts/calibrate/pages.py`: do not edit. Conclusions are in `scripts/analysis/notes.json`.

## Elemental

**To change.** Hit before its cap (1.5 against 1.2), crit (0.8 against 0.6) and nature damage (0.9 against 0.7) are worth more than LOLA counts, haste less (0.85 to 1.0 against 1.2).

| LOLA's best set | Item level | 3 min | 5 min |
|---|---:|---:|---:|
| Item level 50 at most | 44 | 660 | 654 |
| Item level 56 at most | 50 | 728 | 721 |
| Pre-raid | 63 | 838 | 830 |
| Raid, item level 66 at most | 64 | 925 | 918 |
| Raid | 68 | 969 | 957 |

What one point is worth, next to LOLA's scale (`wowsims:shaman/elemental/Default`); spell damage is 1:

| Stat | LOLA | Pre-raid, 3 min | Pre-raid, 5 min | Raid, 3 min | Raid, 5 min |
|---|---:|---:|---:|---:|---:|
| Spell damage | 1.00 | 1.00 ± 0.00 | 1.00 ± 0.00 | 1.00 ± 0.00 | 1.00 ± 0.00 |
| Nature damage | 0.69 | 0.88 ± 0.00 | 0.88 ± 0.00 | 0.89 ± 0.00 | 0.89 ± 0.00 |
| Hit, in this gear | 1.18 | 1.53 ± 0.13 | 1.54 ± 0.11 | 0.00 ± 0.00 | 0.00 ± 0.00 |
| Crit | 0.61 | 0.78 ± 0.02 | 0.77 ± 0.02 | 0.81 ± 0.03 | 0.81 ± 0.02 |
| Haste | 1.23 | 0.85 ± 0.14 | 1.00 ± 0.12 | 0.96 ± 0.12 | 1.03 ± 0.10 |
| Intellect | 0.19 | 0.23 ± 0.04 | 0.23 ± 0.04 | 0.23 ± 0.03 | 0.25 ± 0.04 |
| Spirit | 0.02 | 0.04 ± 0.03 | 0.04 ± 0.04 | 0.04 ± 0.03 | 0.08 ± 0.04 |
| Mana per 5 | 0.04 | 0.14 ± 0.05 | 0.15 ± 0.05 | 0.12 ± 0.05 | 0.19 ± 0.05 |
| Hit, 40 rating short of it | 1.18 | 1.55 ± 0.19 | 1.63 ± 0.16 | 1.53 ± 0.19 | 1.53 ± 0.16 |

WoWSims Forever v1.0.99, 2026-12-19, talents `3500331023101351-04-053150001001`.

## Enhancement

**Changed.** Intellect was counted twice and is corrected (2.4). Spell damage went from 1.38 to 1.9 on 29 December 2026: LOLA's best sets, simulated again that day, do 0 to 12 damage per second more than with 1.38. The points below were measured on 19 December, in the sets of that day. In pre-raid gear haste and crit are worth more than LOLA counts.

| LOLA's best set | Item level | 3 min | 5 min |
|---|---:|---:|---:|
| Item level 50 at most | 42 | 828 | 801 |
| Item level 56 at most | 51 | 891 | 869 |
| Pre-raid | 63 | 1,027 | 1,013 |
| Raid, item level 66 at most | 64 | 1,058 | 1,042 |
| Raid | 69 | 1,131 | 1,110 |

What one point is worth, next to LOLA's scale (`preset:13`); attack power is 1:

| Stat | LOLA | Pre-raid, 3 min | Pre-raid, 5 min | Raid, 3 min | Raid, 5 min |
|---|---:|---:|---:|---:|---:|
| Strength | 2.20 | 2.20 ± 0.01 | 2.20 ± 0.00 | 2.20 ± 0.01 | 2.20 ± 0.00 |
| Agility | 1.54 | 1.64 ± 0.19 | 1.78 ± 0.20 | 1.47 ± 0.15 | 1.51 ± 0.15 |
| Attack power | 1.00 | 1.00 ± 0.00 | 1.00 ± 0.00 | 1.00 ± 0.00 | 1.00 ± 0.00 |
| Spell damage | 1.90 | 2.08 ± 0.00 | 2.05 ± 0.00 | 1.82 ± 0.00 | 1.78 ± 0.00 |
| Nature damage | 0.95 | 1.03 ± 0.00 | 1.03 ± 0.00 | 0.93 ± 0.00 | 0.93 ± 0.00 |
| Hit, in this gear | 7.70 | 0.00 ± 0.00 | 0.00 ± 0.00 | 0.00 ± 0.00 | 0.00 ± 0.00 |
| Crit | 2.91 | 3.33 ± 0.19 | 3.44 ± 0.19 | 2.92 ± 0.15 | 2.95 ± 0.15 |
| Haste | 2.52 | 3.65 ± 0.44 | 3.87 ± 0.39 | 2.55 ± 0.39 | 2.71 ± 0.34 |
| Expertise | 5.02 | 5.55 ± 0.44 | 5.88 ± 0.39 | 2.56 ± 0.30 | 2.84 ± 0.29 |
| Armor penetration | 0.39 | 0.38 ± 0.00 | 0.38 ± 0.00 | 0.41 ± 0.00 | 0.41 ± 0.00 |
| Intellect | 2.40 | 2.37 ± 0.12 | 2.87 ± 0.21 | 2.51 ± 0.14 | 2.80 ± 0.23 |
| Spirit | 0.28 | 0.04 ± 0.05 | 0.54 ± 0.18 | 0.11 ± 0.09 | 0.38 ± 0.21 |
| Mana per 5 | 0.00 | 0.04 ± 0.11 | 1.66 ± 0.22 | 0.38 ± 0.14 | 1.80 ± 0.23 |
| Main hand DPS | 14.44 | 13.60 ± 0.04 | 13.60 ± 0.03 | 14.00 ± 0.04 | 14.00 ± 0.03 |
| Hit, 40 rating short of it | 7.70 | 7.46 ± 0.67 | 7.95 ± 0.60 | 7.27 ± 0.61 | 7.50 ± 0.53 |

WoWSims Forever v1.0.99, 2026-12-19, talents `053303102-055030110051212151-01`.
