# Forever's ratings and caps at level 60

Read 2026-12-17 from community sources (numbers only; nothing copied). Level 63 is a raid boss.

| What | Value | Where from | How sure |
|---|---|---|---|
| Hit rating per 1% | 10 (melee, ranged and spell are one stat) | maxdps.com/forever/stat-caps, kovarel.com stat caps | medium-high |
| Crit rating per 1% | 14 | the same two | medium |
| Haste rating per 1% | 10 | the same two | medium |
| Expertise rating per 1% | 10 (1% fewer dodges and parries) | wowsims/forever issue 34 (client CombatRatings table) | high |
| Dodge, parry, block rating per 1% | 12, 15, 5 | WoWSims Forever (base_stats_auto_gen.go) | high |
| Defense | skill points, as items show it; 25 = 1% | maxdps, kovarel | medium-high |
| Melee hit cap | 8% (special attacks); 27% for dual-wield white hits | maxdps, kovarel | high |
| Spell hit cap | 17% | maxdps, kovarel | high |
| Expertise cap | 6.5% (dodge); parry from the front 14-16.5% (unresolved) | kovarel, maxdps, method.gg | medium-high |
| Crit immunity (tanks) | 440 defense (+140 over 300) | method.gg feral tank guide, kovarel | high |
| Druid caps after talents (model outputs) | cat hit 4%, bear hit 8%, balance spell hit 13%; expertise 6.5% | maxdps | medium |

Not found: per-talent hit for druids, a separate spell crit rating, a crushing-blow number.

ADA uses the conversions for set bonuses given in percent (scripts/build-data.py PER_PCT).

## Hit past 8% with two weapons

Simulated 2026-12-20 with [WoWSims Forever](https://github.com/wowsims/forever) (MIT), LOLA's raid sets, full raid
buffs, 3-minute fights. Hit never turns into crit, and special attacks gain nothing past 8%. A white swing is one
roll, though: misses, dodges and glancing blows (40%) come first, and crits only get what is left. With much crit, a
miss less is a crit more.

| Build | Crit over (+) or under (-) that limit | One crit rating, at this hit | With 4% more hit |
| --- | ---: | ---: | ---: |
| Fury | +1.4% | 0.75 | 0.89 |
| Subtlety | -0.4% | 0.54 | 0.69 |
| Assassination | -1.1% | 0.58 | 0.68 |
| Combat | -3.5% | 0.57 | 0.57 |

For rogues, one hit rating past the cap is worth 43 to 62% of what LOLA gives one before it. LOLA counted 35% and now
counts half.
LOLA's sets before and after, damage a second:

| Build | Pre-raid | Raid, item level 66 at most | Raid |
| --- | ---: | ---: | ---: |
| Fury | 947 to 958 | 971 to 1,014 | 1,122 to 1,133 |
| Survival hunter (melee) | 944 to 942 | 1,002 to 1,015 | the same |
| Combat | 942 to 944 | the same | 1,073 to 1,071 |
| Subtlety | 1,173 to 1,172 | the same | the same |
| Assassination, Enhancement | the same | the same | the same |

At 65% or more, Fury and the rogues' raid sets do worse.
