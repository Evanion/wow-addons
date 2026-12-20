# Mage

Written by `scripts/calibrate/pages.py`: do not edit. Conclusions are in `scripts/analysis/notes.json`.

## Arcane

**Kept.** LOLA was right about 93% of simulated gear swaps. In long fights mana runs out: at 5 minutes spirit and mana are worth 3 to 6 times as much as LOLA counts, and haste next to nothing. Hit is worth more before its cap (1.5 to 1.8) than LOLA counts (1.2).

| LOLA's best set | Item level | 3 min | 5 min |
|---|---:|---:|---:|
| Item level 50 at most | 45 | 620 | 585 |
| Item level 56 at most | 52 | 687 | 672 |
| Pre-raid | 62 | 770 | 751 |
| Raid, item level 66 at most | 62 | 797 | 778 |
| Raid | 68 | 866 | 824 |

What one point is worth, next to LOLA's scale (`preset:6:arcane`); spell damage is 1:

| Stat | LOLA | Pre-raid, 3 min | Pre-raid, 5 min | Raid, 3 min | Raid, 5 min |
|---|---:|---:|---:|---:|---:|
| Spell damage | 1.00 | 1.00 ± 0.00 | 1.00 ± 0.00 | 1.00 ± 0.00 | 1.00 ± 0.00 |
| Arcane damage | 1.00 | 0.89 ± 0.00 | 0.88 ± 0.00 | 0.89 ± 0.00 | 0.88 ± 0.00 |
| Hit, in this gear | 1.20 | 1.47 ± 0.13 | 1.39 ± 0.15 | 0.00 ± 0.00 | 0.00 ± 0.00 |
| Crit | 0.64 | 0.81 ± 0.03 | 0.81 ± 0.02 | 0.86 ± 0.03 | 0.86 ± 0.02 |
| Haste | 1.00 | 0.79 ± 0.12 | 0.29 ± 0.16 | 0.82 ± 0.12 | -0.01 ± 0.19 |
| Intellect | 0.95 | 1.02 ± 0.07 | 1.13 ± 0.12 | 1.07 ± 0.08 | 1.27 ± 0.15 |
| Spirit | 0.20 | 0.21 ± 0.07 | 0.83 ± 0.13 | 0.26 ± 0.08 | 1.25 ± 0.16 |
| Mana per 5 | 0.30 | 0.28 ± 0.08 | 0.79 ± 0.13 | 0.27 ± 0.09 | 1.20 ± 0.17 |
| Hit, 40 rating short of it | 1.20 | 1.66 ± 0.17 | 1.82 ± 0.20 | 1.06 ± 0.21 | 1.26 ± 0.26 |

WoWSims Forever v1.0.99, 2026-12-19, talents `050205223101311531-5500003-003`.

## Fire

**To change.** Hit is worth 1.6 to 2.0 before its cap; LOLA counts 1.2. Spirit (0.3 to 0.7) and mana per 5 (0.5 to 0.9) are worth far more than LOLA counts (0.05 and 0.1). The rest is close.

| LOLA's best set | Item level | 3 min | 5 min |
|---|---:|---:|---:|
| Item level 50 at most | 43 | 685 | 671 |
| Item level 56 at most | 52 | 758 | 746 |
| Pre-raid | 62 | 871 | 867 |
| Raid, item level 66 at most | 63 | 907 | 898 |
| Raid | 68 | 991 | 980 |

What one point is worth, next to LOLA's scale (`preset:6:fire`); spell damage is 1:

| Stat | LOLA | Pre-raid, 3 min | Pre-raid, 5 min | Raid, 3 min | Raid, 5 min |
|---|---:|---:|---:|---:|---:|
| Spell damage | 1.00 | 1.00 ± 0.00 | 1.00 ± 0.00 | 1.00 ± 0.00 | 1.00 ± 0.00 |
| Fire damage | 1.00 | 0.87 ± 0.00 | 0.87 ± 0.00 | 0.88 ± 0.00 | 0.87 ± 0.00 |
| Hit, in this gear | 1.20 | 1.55 ± 0.19 | 1.70 ± 0.18 | 0.00 ± 0.00 | 0.00 ± 0.00 |
| Crit | 0.86 | 0.89 ± 0.09 | 0.88 ± 0.09 | 0.92 ± 0.09 | 0.92 ± 0.09 |
| Haste | 0.90 | 0.73 ± 0.27 | 0.79 ± 0.22 | 0.92 ± 0.26 | 0.90 ± 0.22 |
| Intellect | 0.76 | 0.66 ± 0.09 | 0.63 ± 0.14 | 0.68 ± 0.08 | 0.64 ± 0.13 |
| Spirit | 0.05 | 0.32 ± 0.08 | 0.69 ± 0.13 | 0.31 ± 0.06 | 0.75 ± 0.13 |
| Mana per 5 | 0.10 | 0.54 ± 0.09 | 0.85 ± 0.15 | 0.58 ± 0.08 | 0.89 ± 0.14 |
| Hit, 40 rating short of it | 1.20 | 2.04 ± 0.27 | 2.01 ± 0.26 | 1.87 ± 0.28 | 2.04 ± 0.25 |

WoWSims Forever v1.0.99, 2026-12-19, talents `0502052001001-55500001230133031-003`.

## Frost

**Kept.** Crit, haste and intellect are close. Hit is worth a little more before its cap (1.5 to 1.7) than LOLA counts (1.3). In raid gear, mana runs out in a 5 minute fight: spirit and mana per 5 are then worth 1.5 to 2, and haste little. Spell penetration, which these tables leave out, is worth 2.3 to 3.5 spell damage (LOLA: 2.7). Players see Frost as a PvP spec; these are raid fights.

| LOLA's best set | Item level | 3 min | 5 min |
|---|---:|---:|---:|
| Item level 50 at most | 45 | 674 | 630 |
| Item level 56 at most | 52 | 714 | 702 |
| Pre-raid | 62 | 863 | 848 |
| Raid, item level 66 at most | 63 | 850 | 837 |
| Raid | 69 | 945 | 916 |

What one point is worth, next to LOLA's scale (`preset:6:frost`); spell damage is 1:

| Stat | LOLA | Pre-raid, 3 min | Pre-raid, 5 min | Raid, 3 min | Raid, 5 min |
|---|---:|---:|---:|---:|---:|
| Spell damage | 1.00 | 1.00 ± 0.00 | 1.00 ± 0.00 | 1.00 ± 0.00 | 1.00 ± 0.00 |
| Frost damage | 1.00 | 1.00 ± 0.00 | 1.00 ± 0.00 | 1.00 ± 0.00 | 1.00 ± 0.00 |
| Hit, in this gear | 1.30 | 1.16 ± 0.08 | 1.11 ± 0.07 | 0.01 ± 0.03 | 0.02 ± 0.03 |
| Crit | 0.67 | 0.70 ± 0.03 | 0.71 ± 0.02 | 0.73 ± 0.03 | 0.72 ± 0.02 |
| Haste | 0.90 | 0.82 ± 0.08 | 0.95 ± 0.07 | 0.81 ± 0.09 | 0.24 ± 0.09 |
| Intellect | 0.45 | 0.54 ± 0.05 | 0.30 ± 0.05 | 0.53 ± 0.06 | 0.83 ± 0.08 |
| Spirit | 0.20 | 0.29 ± 0.05 | 0.27 ± 0.05 | 0.27 ± 0.06 | 1.48 ± 0.08 |
| Mana per 5 | 0.40 | 0.73 ± 0.07 | 0.36 ± 0.06 | 0.69 ± 0.08 | 2.02 ± 0.10 |
| Hit, 40 rating short of it | 1.30 | 1.66 ± 0.14 | 1.50 ± 0.11 | -0.01 ± 0.03 | 0.01 ± 0.03 |

WoWSims Forever v1.0.99, 2026-12-20, talents `203205-5-053500011121331251`.
