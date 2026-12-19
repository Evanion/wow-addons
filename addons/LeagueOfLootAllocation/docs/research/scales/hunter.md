# Hunter

Written by `scripts/calibrate/pages.py`: do not edit. Conclusions are in `scripts/analysis/notes.json`.

## Beast Mastery

**Kept.** Intellect was counted twice (3.4; measured 1.1 to 1.7 in ranged attack power) and is corrected. Agility, crit, haste and weapon damage are close. Melee weapon damage and expertise matter a little (Raptor Strike, the pet), which the scale leaves out.

| LOLA's best set | Item level | 3 min | 5 min |
|---|---:|---:|---:|
| Item level 50 at most | 44 | 772 | 759 |
| Item level 56 at most | 53 | 825 | 813 |
| Pre-raid | 61 | 929 | 908 |
| Raid, item level 66 at most | 64 | 980 | 959 |
| Raid | 68 | 1,072 | 1,052 |

What one point is worth, next to LOLA's scale (`wowsims:hunter/dps/Turret`); agility is 1:

| Stat | LOLA | Pre-raid, 3 min | Pre-raid, 5 min | Raid, 3 min | Raid, 5 min |
|---|---:|---:|---:|---:|---:|
| Agility | 1.00 | 1.00 ± 0.02 | 1.00 ± 0.02 | 1.00 ± 0.02 | 1.00 ± 0.02 |
| Ranged attack power | 0.34 | 0.33 ± 0.00 | 0.33 ± 0.00 | 0.33 ± 0.00 | 0.33 ± 0.00 |
| Hit, in this gear | 1.32 | 0.24 ± 0.05 | 0.26 ± 0.05 | 0.03 ± 0.04 | 0.02 ± 0.04 |
| Crit | 0.87 | 0.95 ± 0.03 | 0.94 ± 0.03 | 0.97 ± 0.03 | 0.96 ± 0.02 |
| Haste | 0.71 | 0.60 ± 0.10 | 0.58 ± 0.08 | 0.60 ± 0.11 | 0.60 ± 0.09 |
| Expertise | 0.00 | 0.47 ± 0.07 | 0.50 ± 0.07 | 0.43 ± 0.08 | 0.39 ± 0.07 |
| Armor penetration | 0.12 | 0.11 ± 0.00 | 0.11 ± 0.00 | 0.12 ± 0.00 | 0.12 ± 0.00 |
| Intellect | 0.50 | 0.43 ± 0.01 | 0.59 ± 0.03 | 0.36 ± 0.00 | 0.48 ± 0.03 |
| Spirit | 0.21 | 0.03 ± 0.01 | 0.10 ± 0.03 | 0.00 ± 0.00 | 0.13 ± 0.03 |
| Mana per 5 | 0.66 | 0.07 ± 0.01 | 0.31 ± 0.03 | 0.00 ± 0.00 | 0.33 ± 0.03 |
| Main hand DPS | 0.00 | 0.40 ± 0.00 | 0.41 ± 0.00 | 0.37 ± 0.00 | 0.38 ± 0.00 |
| Ranged DPS | 3.29 | 3.00 ± 0.01 | 3.03 ± 0.00 | 3.05 ± 0.01 | 3.05 ± 0.00 |
| Hit, 40 rating short of it | 1.32 | 1.28 ± 0.13 | 1.33 ± 0.12 | 1.41 ± 0.14 | 1.46 ± 0.12 |

WoWSims Forever v1.0.99, 2026-12-19, talents `5320001505101251-00530502014`.

## Marksmanship

**Kept.** Intellect is corrected, as for Beast Mastery: LOLA's order of 40 gear swaps went from a 0.40 to a 0.86 correlation with simulated damage. Haste is worth more in raid gear (1.0) than LOLA counts (0.71).

| LOLA's best set | Item level | 3 min | 5 min |
|---|---:|---:|---:|
| Item level 50 at most | 44 | 777 | 771 |
| Item level 56 at most | 53 | 833 | 828 |
| Pre-raid | 61 | 944 | 930 |
| Raid, item level 66 at most | 64 | 1,002 | 987 |
| Raid | 68 | 1,067 | 1,064 |

What one point is worth, next to LOLA's scale (`wowsims:hunter/dps/Turret`); agility is 1:

| Stat | LOLA | Pre-raid, 3 min | Pre-raid, 5 min | Raid, 3 min | Raid, 5 min |
|---|---:|---:|---:|---:|---:|
| Agility | 1.00 | 1.00 ± 0.01 | 1.00 ± 0.01 | 1.00 ± 0.01 | 1.00 ± 0.01 |
| Ranged attack power | 0.34 | 0.33 ± 0.00 | 0.33 ± 0.00 | 0.33 ± 0.00 | 0.33 ± 0.00 |
| Hit, in this gear | 1.32 | 0.23 ± 0.06 | 0.24 ± 0.05 | 0.01 ± 0.04 | -0.00 ± 0.04 |
| Crit | 0.87 | 0.92 ± 0.02 | 0.92 ± 0.02 | 0.93 ± 0.02 | 0.92 ± 0.02 |
| Haste | 0.71 | 0.69 ± 0.10 | 0.66 ± 0.08 | 1.00 ± 0.13 | 1.02 ± 0.10 |
| Expertise | 0.00 | 0.19 ± 0.07 | 0.17 ± 0.07 | 0.17 ± 0.08 | 0.21 ± 0.07 |
| Armor penetration | 0.12 | 0.12 ± 0.00 | 0.12 ± 0.00 | 0.13 ± 0.00 | 0.13 ± 0.00 |
| Intellect | 0.50 | 0.52 ± 0.01 | 0.59 ± 0.04 | 0.37 ± 0.00 | 0.43 ± 0.02 |
| Spirit | 0.21 | 0.08 ± 0.01 | 0.18 ± 0.04 | 0.00 ± 0.00 | 0.05 ± 0.02 |
| Mana per 5 | 0.66 | 0.24 ± 0.01 | 0.53 ± 0.04 | 0.00 ± 0.00 | 0.18 ± 0.03 |
| Ranged DPS | 3.29 | 3.20 ± 0.01 | 3.23 ± 0.00 | 3.35 ± 0.01 | 3.32 ± 0.00 |
| Hit, 40 rating short of it | 1.32 | 1.23 ± 0.13 | 1.26 ± 0.12 | 1.37 ± 0.16 | 1.37 ± 0.13 |

WoWSims Forever v1.0.99, 2026-12-19, talents `502-0053552501520051-5`.

## Survival (ranged)

**Kept.** Uses the ranged scale now, not the melee one: correlation with simulated gear swaps went from 0.01 to 0.58. Crit is worth a little less than LOLA counts.

| LOLA's best set | Item level | 3 min | 5 min |
|---|---:|---:|---:|
| Item level 50 at most | 44 | 652 | 640 |
| Item level 56 at most | 53 | 682 | 671 |
| Pre-raid | 61 | 793 | 773 |
| Raid, item level 66 at most | 64 | 842 | 820 |
| Raid | 68 | 924 | 904 |

What one point is worth, next to LOLA's scale (`wowsims:hunter/dps/Turret`); agility is 1:

| Stat | LOLA | Pre-raid, 3 min | Pre-raid, 5 min | Raid, 3 min | Raid, 5 min |
|---|---:|---:|---:|---:|---:|
| Agility | 1.00 | 1.00 ± 0.01 | 1.00 ± 0.01 | 1.00 ± 0.01 | 1.00 ± 0.01 |
| Ranged attack power | 0.34 | 0.32 ± 0.00 | 0.32 ± 0.00 | 0.31 ± 0.00 | 0.30 ± 0.00 |
| Hit, in this gear | 1.32 | 0.01 ± 0.00 | 0.01 ± 0.00 | 0.02 ± 0.03 | 0.01 ± 0.03 |
| Crit | 0.87 | 0.74 ± 0.02 | 0.74 ± 0.02 | 0.73 ± 0.02 | 0.73 ± 0.02 |
| Haste | 0.71 | 0.66 ± 0.05 | 0.66 ± 0.04 | 0.54 ± 0.07 | 0.57 ± 0.06 |
| Armor penetration | 0.12 | 0.12 ± 0.00 | 0.11 ± 0.00 | 0.12 ± 0.00 | 0.12 ± 0.00 |
| Intellect | 0.50 | 0.51 ± 0.01 | 0.57 ± 0.02 | 0.34 ± 0.00 | 0.46 ± 0.02 |
| Spirit | 0.21 | 0.07 ± 0.01 | 0.16 ± 0.02 | 0.00 ± 0.00 | 0.11 ± 0.02 |
| Mana per 5 | 0.66 | 0.23 ± 0.01 | 0.52 ± 0.02 | 0.01 ± 0.00 | 0.34 ± 0.02 |
| Ranged DPS | 3.29 | 3.19 ± 0.01 | 3.19 ± 0.00 | 3.08 ± 0.01 | 3.05 ± 0.00 |
| Hit, 40 rating short of it | 1.32 | 1.00 ± 0.08 | 1.02 ± 0.07 | 0.76 ± 0.09 | 0.81 ± 0.08 |

WoWSims Forever v1.0.99, 2026-12-19, talents `3-00510503113-52225303000021004`.

## Survival (melee)

**Kept.** Intellect is corrected. Hit past the special attacks' cap still counts for the off hand (0.8).

| LOLA's best set | Item level | 3 min | 5 min |
|---|---:|---:|---:|
| Item level 50 at most | 44 | 766 | 736 |
| Item level 56 at most | 52 | 829 | 813 |
| Pre-raid | 61 | 882 | 873 |
| Raid, item level 66 at most | 62 | 981 | 958 |
| Raid | 68 | 1,026 | 1,012 |

What one point is worth, next to LOLA's scale (`wowsims:hunter/dps/Melee`); agility is 1:

| Stat | LOLA | Pre-raid, 3 min | Pre-raid, 5 min | Raid, 3 min | Raid, 5 min |
|---|---:|---:|---:|---:|---:|
| Strength | 0.38 | 0.36 ± 0.00 | 0.37 ± 0.00 | 0.39 ± 0.00 | 0.41 ± 0.00 |
| Agility | 1.00 | 1.00 ± 0.01 | 1.00 ± 0.01 | 1.00 ± 0.01 | 1.00 ± 0.01 |
| Attack power | 0.34 | 0.33 ± 0.00 | 0.34 ± 0.00 | 0.36 ± 0.00 | 0.37 ± 0.00 |
| Ranged attack power | 0.14 | 0.14 ± 0.00 | 0.14 ± 0.00 | 0.14 ± 0.00 | 0.13 ± 0.00 |
| Hit, in this gear | 2.32 | 0.77 ± 0.11 | 0.86 ± 0.10 | 0.71 ± 0.10 | 0.83 ± 0.10 |
| Crit | 1.13 | 1.16 ± 0.02 | 1.17 ± 0.01 | 1.10 ± 0.02 | 1.11 ± 0.01 |
| Haste | 0.83 | 0.76 ± 0.14 | 0.78 ± 0.12 | 0.78 ± 0.15 | 0.87 ± 0.13 |
| Expertise | 1.84 | 1.64 ± 0.12 | 1.72 ± 0.11 | 1.53 ± 0.12 | 1.79 ± 0.12 |
| Armor penetration | 0.15 | 0.15 ± 0.00 | 0.15 ± 0.00 | 0.16 ± 0.00 | 0.16 ± 0.00 |
| Intellect | 0.69 | 0.55 ± 0.02 | 0.62 ± 0.04 | 0.59 ± 0.03 | 0.74 ± 0.06 |
| Mana per 5 | 0.22 | 0.07 ± 0.03 | 0.27 ± 0.06 | 0.04 ± 0.04 | 0.60 ± 0.08 |
| Main hand DPS | 4.50 | 3.75 ± 0.01 | 3.83 ± 0.01 | 3.95 ± 0.01 | 4.10 ± 0.01 |
| Off hand DPS | 1.08 | 1.18 ± 0.00 | 1.20 ± 0.00 | 1.18 ± 0.00 | 1.25 ± 0.00 |
| Ranged DPS | 0.23 | 0.34 ± 0.00 | 0.31 ± 0.00 | 0.36 ± 0.00 | 0.28 ± 0.00 |
| Hit, 40 rating short of it | 2.32 | 2.14 ± 0.18 | 2.13 ± 0.17 | 0.64 ± 0.14 | 0.79 ± 0.15 |

WoWSims Forever v1.0.99, 2026-12-19, talents `53200005001-005005-5002302300500221`.

## Survival (weave)

**Kept.** Has its own scale now: correlation with simulated gear swaps went from 0.40 to 0.70. It still misses some upgrades: main hand damage is worth less (2.1) than LOLA counts (2.9), ranged damage more (1.9 against 1.6).

| LOLA's best set | Item level | 3 min | 5 min |
|---|---:|---:|---:|
| Item level 50 at most | 45 | 770 | 766 |
| Item level 56 at most | 51 | 833 | 826 |
| Pre-raid | 61 | 981 | 968 |
| Raid, item level 66 at most | 64 | 1,031 | 1,020 |
| Raid | 69 | 1,130 | 1,118 |

What one point is worth, next to LOLA's scale (`wowsims:hunter/dps/Weave`); agility is 1:

| Stat | LOLA | Pre-raid, 3 min | Pre-raid, 5 min | Raid, 3 min | Raid, 5 min |
|---|---:|---:|---:|---:|---:|
| Strength | 0.22 | 0.16 ± 0.00 | 0.17 ± 0.00 | 0.17 ± 0.00 | 0.17 ± 0.00 |
| Agility | 1.00 | 1.00 ± 0.01 | 1.00 ± 0.01 | 1.00 ± 0.01 | 1.00 ± 0.01 |
| Attack power | 0.20 | 0.15 ± 0.00 | 0.15 ± 0.00 | 0.15 ± 0.00 | 0.16 ± 0.00 |
| Ranged attack power | 0.19 | 0.22 ± 0.00 | 0.22 ± 0.00 | 0.22 ± 0.00 | 0.22 ± 0.00 |
| Hit, in this gear | 1.43 | 0.10 ± 0.01 | 0.10 ± 0.01 | 0.10 ± 0.03 | 0.09 ± 0.03 |
| Crit | 0.83 | 0.82 ± 0.02 | 0.82 ± 0.02 | 0.85 ± 0.02 | 0.84 ± 0.02 |
| Haste | 0.52 | 0.54 ± 0.11 | 0.54 ± 0.10 | 0.68 ± 0.12 | 0.71 ± 0.10 |
| Expertise | 0.64 | 0.44 ± 0.07 | 0.50 ± 0.06 | 0.53 ± 0.08 | 0.51 ± 0.07 |
| Armor penetration | 0.14 | 0.13 ± 0.00 | 0.13 ± 0.00 | 0.14 ± 0.00 | 0.14 ± 0.00 |
| Intellect | 0.44 | 0.43 ± 0.01 | 0.51 ± 0.03 | 0.41 ± 0.00 | 0.43 ± 0.01 |
| Mana per 5 | 0.10 | 0.11 ± 0.01 | 0.13 ± 0.04 | 0.07 ± 0.01 | 0.07 ± 0.01 |
| Main hand DPS | 2.93 | 2.06 ± 0.01 | 2.07 ± 0.01 | 2.12 ± 0.01 | 2.14 ± 0.01 |
| Ranged DPS | 1.63 | 1.96 ± 0.00 | 1.95 ± 0.00 | 1.90 ± 0.00 | 1.89 ± 0.00 |
| Hit, 40 rating short of it | 1.43 | 1.31 ± 0.13 | 1.18 ± 0.12 | 1.08 ± 0.13 | 1.10 ± 0.13 |

WoWSims Forever v1.0.99, 2026-12-19, talents `-00530501114-500230230050221051`.
