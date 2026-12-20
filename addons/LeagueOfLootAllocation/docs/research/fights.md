# Fights from the logs

LOLA's scales were measured on one boss that stands still and only swings. On 20 December 2026 they were checked
against fights like the raids': 171 public kills of 22 bosses on Warcraft Logs, read as anonymous numbers. The logs
stay out of the repo; this page has the conclusions.

## Damage dealers

**Movement costs little.** Raiders are active 95 to 98% of the fight, by spec (the median boss; 90% for mages the logs
give no spec). A simulated fight with a 10 yard move every 10 seconds costs most casters 3 to 12%, so standing still
is the better model.

**Adds take about a fifth of the damage** on the median boss, and nothing on six of the 22. So each build was measured
with two adds that are up a third of the time, and its scale was changed to fit. The sets from those scales:

| Build | Items changed | Damage, standing still | Damage, with adds |
| --- | ---: | ---: | ---: |
| Beast Mastery | 5 | -2.5% | -2.2% |
| Survival, ranged | 5 | -3.4% | -2.6% |
| Frost | 5 | -3.8% | -2.4% |
| Retribution | 9 | -0.5% | -0.3% |
| Enhancement | 7 | +0.7% | +1.5% |
| Marksmanship, Survival (melee and weaving), Destruction | 0 | | |

For the other builds no stat's worth changes for sure with adds. Enhancement's gain does not hold at other steps of
gear (1.4% worse to 2.5% better), so no scale changes.

## Tanks

Each boss's melee and abilities were read from what they did to the tanks: how hard before armor, how often, the
school, and whether it can be avoided. WoWSims Forever, with a boss added that plays such a table, then ran each tank
against each boss for as long as one tank holds it. One boss is left out, with a single kill to read.

Magic is at most 14% of a tank's damage on most bosses, and 18 to 34% on six. There stamina and the right resistance
count for more; LOLA scores no resistance, as each boss wants another.

**LOLA's sets against sets from the bosses' median weights**, with the same healing for each boss. Counted are the
bosses that can kill the tank at all:

| Deaths | LOLA | From the logs | Bosses better, worse |
| --- | ---: | ---: | ---: |
| Bear, pre-raid | **30%** | 31% | 1, 6 of 17 |
| Bear, raid | **29%** | 34% | 0, 10 of 14 |
| Warrior, pre-raid | **30%** | 36% | 1, 18 of 19 |
| Warrior, raid | **29%** | 33% | 0, 13 of 18 |
| Paladin, pre-raid | 31% | 31% | 6, 3 of 18 |
| Paladin, raid | 30% | **17%** | 17, 0 of 17 |

So bears and warriors keep their scales. Scales that put health first did worse still for both (38 to 51% deaths).

**Paladins block more than LOLA counted.** Block value alone makes the difference, on ten of the bosses:

| Paladin, raid | Deaths | Burst | Damage taken | Threat |
| --- | ---: | ---: | ---: | ---: |
| Block value 0.55 (before) | 29% | 17.7 | 410 | 1,682 |
| Block value 0.8 | 19% | 17.2 | 393 | 1,648 |
| Block value **1** | **17%** | 16.7 | 392 | 1,611 |
| Block value 1.3 | 17% | 16.7 | 392 | 1,611 |

It costs 1.7% effective health and 4% threat. At the four steps of gear before, the sets stay the same or die about as
often.

**Not in the numbers:** what the fight asks of the tank besides standing there (taunts, moving out, picking up adds),
and deaths to one mechanic. Attacks a boss uses rarely are left out. The gear in the logs' top kills may make bosses
look shorter than your raid's.
