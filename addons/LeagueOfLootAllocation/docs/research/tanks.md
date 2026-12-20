# Tanks

How LOLA's tank scales were measured, with [WoWSims Forever](https://github.com/wowsims/forever) v1.0.99 (MIT) on
20 December 2026. Stats are compared in stamina.

**The fight:** 3 minutes against one boss with the melee WoWSims read from logs of Ancient of Decay (5,100 to 5,700 a
swing before armor, every 3 seconds), full raid buffs, WoWSims' own talents and rotation for each tank, and healing that
lets LOLA's pre-raid set die in 30% of pulls.

**Two ways to count survival:** the chance to die, which steady avoidance and armor lower most, and the burst a tank
takes (WoWSims' TMI), which health lowers most. Real healers sit between a fixed stream of healing and perfect timing,
so neither is right alone.

| One point, in stamina | Bear: dying | Bear: burst | Paladin: dying | Paladin: burst | Warrior: dying | Warrior: burst |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Agility | 1.6 | 0.5 | 1.7 to 2.8 | 0.4 to 1.0 | 2.5 | 0.5 |
| Armor | 0.5 | 0.3 | 0.17 | 0.07 | 0.23 | 0.09 |
| Defense | 3.4 to 5.3 | 1.5 to 2.1 | 4.4 to 6.2 | 1.4 to 2.3 | 4.0 | 0.7 |
| Dodge | 2.1 | 0.4 to 0.6 | 2.0 to 3.8 | 0.3 to 1.3 | 2.8 | 0.4 |
| Parry | | | 1.6 to 3.0 | 0.3 to 1.0 | 2.3 | 0.3 |
| Block value | | | 1.0 to 1.4 | 0.3 to 0.5 | 1.6 | 0.5 |
| Expertise | 1.3 to 1.6 | 0.8 to 1.1 | 1.8 | 0.6 to 0.8 | 3.2 | 0.9 to 1.1 |

The warrior's column for dying is from raid gear: in pre-raid gear stamina lowers it too little to divide by.

**LOLA's best sets** under its scales before, scales made from burst alone, from both, and halfway between before and
both. The boss and healing are the same within a row; each row's healing lets the set from before die about 30% of the
time.

| Deaths | Before | Burst | Both | **Halfway** | Threat, halfway |
| --- | ---: | ---: | ---: | ---: | ---: |
| Bear, pre-raid | 30% | 21% | 15% | **14%** | -5% |
| Bear, raid | 32% | 18% | 17% | **11%** | -5% |
| Paladin, pre-raid | 31% | 12% | 6% | **12%** | -5% |
| Paladin, raid | 31% | 8% | 3% | **6%** | -5% |
| Warrior, pre-raid | 29% | 13% | 4% | **9%** | -4% |
| Warrior, raid | 28% | 15% | 1% | **4%** | -8% |

LOLA ships the halfway scales. Against this boss and one that hits 60% harder, at four steps of gear, their sets die less
and take less burst than before, with one exception: a paladin in item level 56 gear dies about as often and takes 5%
more burst. The scales from both measures save a few more paladins and warriors, and cost more threat.

**More defense for warriors** (the same day, after a warrior tank reported that the sets miss the defense and hit caps).
The sets above were LOLA's before this change. With defense at 2.5 stamina instead of 1.2, at the same healing:

| Warrior, LOLA's best set | Defense | Hit | Deaths | Effective health | Threat |
| --- | ---: | ---: | ---: | ---: | ---: |
| Pre-raid, defense at 1.2 | 364 | 4.2% | 31% | 25,400 | 1,731 |
| Pre-raid, **at 2.5** | 400 | 3.5% | **26%** | 25,500 | 1,626 |
| Raid, defense at 1.2 | 393 | 7.2% | 34% | 28,500 | 1,850 |
| Raid, **at 2.5** | 455 | 3.1% | **19%** | 28,900 | 1,740 |
| Raid, hit pushed to its cap | 397 | 8.3% | 38% | | 1,876 |
| Raid, for effective health alone | 391 | | 75% | 31,000 | 1,645 |

Hit to the cap adds 1% threat and costs lives. More defense did not clearly help paladins, and bears only a little.
Effective health (health over what armor lets through) says how big a hit a tank survives; sets made for it alone have 7
to 13% more of it for a paladin or warrior, and die far more often over a 3-minute fight.

**Not in the numbers:** magic damage, adds, and tanks who die to one mechanic. Not checked against tanks' logs.
