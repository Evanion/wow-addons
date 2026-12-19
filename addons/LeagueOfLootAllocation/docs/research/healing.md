# Healing weights: a model of the spec

WoWSims counts no overhealing and has no Restoration druid, so healers are measured with a model of our own. It plays
one healer on the damage that raids took in logged boss fights, beside the raid's other healers. The spell numbers are
[WoWSims Forever](https://github.com/wowsims/forever)'s (MIT, v1.0.99), checked against the developer's combat logs.
The logs and the model stay out of the repo; this page has the conclusions.

## Restoration druid

How it plays, as the developer does: Rejuvenation kept on the tanks, Regrowth when its first heal tops someone off,
Swiftmend on a drop, Nature's Swiftness with Healing Touch in an emergency, and Rejuvenation on the raid with the mana
left. Mana comes back through Innervate, Major Mana Potions and Dark Runes.

Worth of a point, in healing power, on 10 raid bosses. LOLA's columns count the talents, crit and haste are per rating:

| Stat | Model | LOLA before | LOLA now |
| --- | ---: | ---: | ---: |
| Spirit | 2.3 | 2.5 | 2.5 |
| Intellect | 1.5 | 0.5 | 1.0 |
| Mana per 5 | 2.9 | 0.9 | 1.8 |
| Crit | 0.7 | 0.86 | 0.79 |
| Haste | 0.7 | 1.0 | 0.8 |

- The weights go halfway because ranked druids' logs do not show mana per 5 to be worth that much (at most about 1.5).
  They put spirit at 1.2 to 2.9 and intellect at 1.7 or less.
- The fight's length decides most: in 90 seconds haste is the best stat and mana counts for little; from 3 minutes on
  spirit and mana per 5 lead.
- In the model LOLA's best sets heal about 0.3% more than before up to mid-raid gear, 0.2% less in 2 minute fights, and
  the same in the best raid gear. Either scale is close to right.
- Rank 6 Rejuvenation on the raid heals as much as rank 10 in 5 minute fights, with more mana left; in shorter ones
  rank 10 heals 1 to 2% more.
- Not checked: the model against a raid healed by these rules. The logs at hand are of groups of 5 to 10.

## Holy priest

A 20/30 priest with Prayer of Mending, Renew, Greater Heal, rank 4 Heal, Flash Heal and Prayer of Healing. No priest's
own rules were at hand, so the model takes the heal that does the most for its time and mana. Mana comes back through
potions and Dark Runes. Worth of a point, talents counted, beside the gear of 2,120 ranked Holy priests on 22 bosses:

| Stat | Model | Logs | WoWSims | LOLA |
| --- | ---: | ---: | ---: | ---: |
| Spirit | 1.55 | 0 to 1.8 | 0.25 | 1.1 |
| Intellect | 2.0 | 0.8 or less | 0.3 | 0.9 |
| Mana per 5 | 3.8 | not measurable | 0.6 | 1.8 |
| Crit | 0.7 | unclear | 0.23 | 0.6 |
| Haste | 0.5 | not worn | 0.48 | 0.5 |

- Spiritual Guidance alone makes a point of spirit 0.27 healing, so WoWSims' 0.25 leaves nothing for its mana.
- In the model LOLA's best sets heal 2 to 3% more than with WoWSims' weights, from dungeon to raid gear and in 2 and 5
  minute fights alike.
- Not checked against a priest's own combat log. Discipline keeps WoWSims' weights; it has no model yet.
