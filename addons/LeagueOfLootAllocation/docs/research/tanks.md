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

**Warriors, after a tank's report** (the same day). A warrior tank said the sets miss the defense and hit caps, that
threat is no problem, and that staying alive and being easy to heal matter most. So threat counts for little in the
warrior's scale now, and defense, agility, dodge and parry for more. "Before" is LOLA 0.1.1; each step was compared in
two runs, with healing set anew, so compare within a row of the two tables, not between them.

| Same healing | Defense | Deaths | Damage taken | Effective health | Threat |
| --- | ---: | ---: | ---: | ---: | ---: |
| Pre-raid, 0.1.1 | 364 | 31% | 371 | 25,400 | 1,731 |
| Pre-raid, defense at 2.5 | 400 | 26% | 364 | 25,500 | 1,626 |
| Raid, 0.1.1 | 393 | 34% | 290 | 28,500 | 1,850 |
| Raid, defense at 2.5 | 455 | 19% | 274 | 28,900 | 1,740 |
| Raid, hit pushed to its cap | 397 | 38% | 301 | | 1,876 |
| Raid, for effective health alone | 391 | 75% | 336 | 31,000 | 1,645 |

| Less healing, so more die | Defense | Deaths | Damage taken | Effective health | Threat |
| --- | ---: | ---: | ---: | ---: | ---: |
| Pre-raid, defense at 2.5 | 400 | 30% | 364 | 25,500 | 1,629 |
| Pre-raid, **and avoidance over threat** | 399 | **14%** | 335 | 24,900 | 1,529 |
| Raid, defense at 2.5 | 455 | 29% | 274 | 28,900 | 1,741 |
| Raid, **and avoidance over threat** | 441 | **19%** | 259 | 28,400 | 1,695 |

The bold rows came before hit for taunts, below. Bursts stay as they were, except in item level 56 gear: 8% bigger, at 4% less effective health.
Still more avoidance saves a few more, and costs effective health (3 to 5%). Effective health (health over what armor
lets through) says how big a hit a tank survives; sets for it alone die far more often over a 3-minute fight.

**Hit, for taunts.** The simulated fight needs no taunt, so it gives hit only its threat. Tanks need it: a missed taunt
can cost the raid. A warrior tank says Taunt is a melee ability in Forever, so 8% hit makes it safe against a raid boss.
The logs say otherwise. About 3,100 taunts on bosses in public raid logs miss like spells: before hit, Taunt 16.8% (15.0
to 18.9), Growl 15.4% (13.2 to 17.8) and Judgement of Fury 14.5% (13.1 to 16.1). Taunts at 8 to 10% hit still missed 8.6%
(14 of 162). So nothing special happens at 8%: each 1% hit makes 1% fewer taunts miss, up to about 17%. What hit costs,
with the avoidance scale above:

| Same healing | Hit | Defense | Deaths | Damage taken | Threat |
| --- | ---: | ---: | ---: | ---: | ---: |
| Pre-raid, 0.1.1 | 4.2% | 364 | 31% | 371 | 1,731 |
| Pre-raid, hit at 0.2 stamina | 0.7% | 399 | 11% | 335 | 1,529 |
| Pre-raid, hit at 1.8 | 5.9% | 400 | 18% | 351 | 1,567 |
| Pre-raid, **hit at 2.5** | 7.9% | 391 | **23%** | 357 | 1,575 |
| Raid, 0.1.1 | 7.2% | 393 | 32% | 291 | 1,852 |
| Raid, hit at 0.2 | 1.1% | 441 | 10% | 261 | 1,695 |
| Raid, hit at 1.8 | 7.5% | 424 | 19% | 275 | 1,777 |
| Raid, **hit at 2.5** | 8.0% | 421 | **24%** | 279 | 1,778 |
| Raid, hit at 5 | 8.6% | 404 | 36% | 299 | 1,830 |

LOLA shipped hit at 2.5 first, for the cap at 8%. With the taunts from the logs, it is 1.4. Measured again, with LOLA's
later fixes to the sets (no caster gear, no hit past the cap on weapons, rings and trinkets):

| Same healing | Hit | Taunts missed | Defense | Deaths | Damage taken | Threat |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Pre-raid, hit at 1 | 1.7% | 15% | 395 | 11% | 334 | 1,545 |
| Pre-raid, **hit at 1.4** | 4.6% | 12% | 406 | **13%** | 338 | 1,538 |
| Pre-raid, hit at 2.5 | 6.9% | 10% | 396 | 19% | 353 | 1,595 |
| Raid, hit at 1 | 2.4% | 15% | 439 | 6% | 260 | 1,690 |
| Raid, **hit at 1.4** | 5.1% | 12% | 434 | **9%** | 267 | 1,750 |
| Raid, hit at 2.5 | 7.7% | 9% | 418 | 14% | 272 | 1,791 |

**No caster gear for warriors.** The tank then found a shield with intellect in his sets: 19 spell damage and 1% hit,
scored 1% over a shield with defense. The pre-raid main hand had 68 spell damage, for the same reason. LOLA no longer
recommends gear made for another role (`Usable.OtherRole`): to warriors and rogues none with spell damage or healing, nor
with intellect or mana regeneration unless it has strength, agility or attack power too; to priests, mages and warlocks
none with those three. Of all 30 scales, the Affliction warlock's pre-raid ring was the only other such pick. With hit still at 2.5, against the table above: pre-raid 6.9% hit,
391 defense, 22% deaths; raid 7.7% hit, 413 defense, 20% deaths. Hit at 3 brings both to about 8%, with 24 and 28%.

Paladins: avoidance over threat lowers deaths (30% to 17 to 19% in pre-raid and raid gear) but costs 4 to 12% effective
health, so their scale waits for a paladin tank's view. More defense helps bears only a little.

**The tank sets' fifth piece.** Guildies found it odd that the bear's raid set had two tier pieces. LOLA counted nothing for
the fifth: Barkskin every 40 seconds instead of 60. The same gear with and without that bonus, at the same healing:

| Bear, raid gear | Deaths | Damage taken |
| --- | ---: | ---: |
| LOLA's set before, 2 pieces | 15.6% | 330 |
| 5 pieces | **12.8%** | 322 |
| The same stats without the fifth bonus | 15.9% | 326 |
| ... and 30 stamina more | 12.0% | 326 |

So it counts as 25 stamina, and LOLA's raid set has five pieces. The simulated bear presses Barkskin below 60% health. A
sixth piece adds nothing (14% deaths). The paladin's fifth (Forbearance 10 seconds shorter) does nothing in a fight
without Divine Shield and stays at zero. The warrior's (Last Stand a minute sooner) stays at zero too: LOLA's raid set
has five pieces already.

**Not in the numbers:** magic damage, adds, and tanks who die to one mechanic. Not checked against tanks' logs.
