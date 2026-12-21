# The off hand, and caps on weapons

Guildies (20 December 2026): LOLA gave a Fury warrior a fast dagger in the off hand, where they would take a slow
weapon.
Simulated with [WoWSims Forever](https://github.com/wowsims/forever) (MIT), 3-minute fights, 8,000 each.

**The main fault was the hit cap.** The dagger had 1.3% hit, counted in full, in a set already past 8%. Only armor was
chosen with the caps in mind; now weapons, rings and trinkets are too. LOLA's sets before and after:

| Raid gear | Before | After |
| --- | ---: | ---: |
| Fury | 1,061 | 1,106 |
| Survival hunter (melee) | 1,096 | 1,111 |
| Subtlety | 1,276 | 1,287 |
| Combat | 1,058 | 1,067 |
| Beast Mastery, Marksmanship, Survival (ranged) | | 2 to 3 more |

**The kind of weapon matters too, for Fury.** The same off hand, changed in one thing:

| Off hand | Damage a second | In attack power |
| --- | ---: | ---: |
| Speed 2.6 against 1.6 | +3 | +9 |
| A dagger against any other type | -10 | -29 |

- Whirlwind strikes with the off hand too, for that weapon's damage. A dagger's strike takes less attack power.
- Rage is even: a white hit gives rage by the weapon's speed, so a slow one gives as much a second as a fast one.
- Flurry: off-hand swings use its charges, which the numbers include.
- Windfury Totem: off-hand swings never trigger it in combat logs, so a fast off hand takes nothing from the main hand.
- A Combat rogue gains nothing from a slow off hand: -2 to -3 damage a second from 1.6 to 2.6.
