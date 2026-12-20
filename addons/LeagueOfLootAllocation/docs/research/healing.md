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
| Spirit | 2.3 | 2.5 | 2.3 |
| Intellect | 1.5 | 0.5 | 1.0 |
| Mana per 5 | 2.9 | 0.9 | 1.8 |
| Crit | 0.7 | 0.86 | 0.79 |
| Haste | 0.7 | 1.0 | 0.8 |

- Spirit is 2.3 with Nature's Splendor, whose longer HoTs Bloom less often, and 2.5 without. It came down on 20 December:
  at 2.7 without Splendor, LOLA's pre-raid set had a trinket with 11 spirit and 11 strength over one with 21 healing.
- The other weights go halfway because ranked druids' logs do not show mana per 5 to be worth that much (at most about 1.5).
  The logs put spirit at 1.2 to 2.9 and intellect at 1.7 or less.
- The fight's length decides most: in 90 seconds haste is the best stat and mana counts for little; from 3 minutes on
  spirit and mana per 5 lead.
- In the model LOLA's best sets heal about 0.3% more than before up to mid-raid gear, 0.2% less in 2 minute fights, and
  the same in the best raid gear. Either scale is close to right.
- Rank 6 Rejuvenation on the raid heals as much as rank 10 in 5 minute fights, with more mana left; in shorter ones
  rank 10 heals 1 to 2% more.
- Not checked: the model against a raid healed by these rules. The logs at hand are of groups of 5 to 10.

## Holy priest

A 20/30 priest, played two ways. *Value* takes the heal that does the most for its time and mana. *Guide* follows the
rotation on method.gg (16 December 2026): Prayer of Mending on the tank whenever it is ready, Inner Focus for a Prayer
of Healing on a hurt group, Flash Heal for who is low, else Renew turn about with low ranks of Greater Heal on the tank
and Heal on the raid; with and without cancelling a heal its target no longer needs. Thresholds are tuned to the fights.
Mana comes back through potions and Dark Runes. Worth of a point, talents counted, beside the gear of 2,120 ranked
Holy priests on 22 bosses:

| Stat | Value | Guide | Logs | WoWSims | LOLA |
| --- | ---: | ---: | ---: | ---: | ---: |
| Spirit | 1.55 | 1.2 to 1.5 | 0 to 1.8 | 0.25 | 1.1 |
| Intellect | 2.0 | 1.5 to 1.8 | 0.8 or less | 0.3 | 0.9 |
| Mana per 5 | 3.8 | 3.0 to 3.6 | not measurable | 0.6 | 1.8 |
| Crit | 0.7 | 0.6 to 0.7 | unclear | 0.23 | 0.6 |
| Haste | 0.5 | 0.3 to 0.6 | not worn | 0.48 | 0.5 |

- Spiritual Guidance alone makes a point of spirit 0.27 healing, so WoWSims' 0.25 leaves nothing for its mana.
- LOLA's best sets against those from WoWSims' weights: with the guide's rotation 1 to 3% more healing in fights
  of the logged lengths, up to about 5% in 5 minute ones and up to 2% in 2 minute ones.
- Cancelling heals that are no longer needed is worth more than the scale: about 7% more healing.
- Guides disagree on the order of spirit and intellect, and give no weights.
- Not checked against a priest's own combat log.

## Discipline priest

WoWSims' 31/20 build with Soul Warding, Penance, Renewed Hope, Divine Aegis and Power Infusion, in the order
method.gg gives (16 December 2026): the tank's shield, Penance on who is low, Inner Focus for a Prayer of Healing on a
hurt group, Flash Heal, shields on raiders who have been taking damage, then low ranks of Greater Heal and Heal. Two
ways of playing: *shields*, about 75 a fight, and *few shields*, about 30, mostly on the tank. Worth of a point,
beside the gear of 2,049 ranked Discipline priests:

| Stat | Shields | Few shields | Logs | WoWSims | LOLA |
| --- | ---: | ---: | ---: | ---: | ---: |
| Spirit | 1.7 to 2.4 | 1.3 | 1.2 to 2.8 | 0.1 | 1.7 |
| Intellect | 2.8 to 3.2 | 2.5 | 1.2 or less | 0.2 | 1.2 |
| Mana per 5 | 5 to 7 | 4.6 | 0.3 to 6.9 | 0.19 | 3.5 |
| Crit | 0.7 to 0.9 | 0.8 | 0.9 to 3.3 | 0.48 | 0.9 |
| Haste | 1.7 | 0.6 | not worn | 0.1 | 0.7 |

- A shield gains 0.12 from a point of healing, a Greater Heal 0.86, and Soul Warding makes it cheap. So a shield
  priest gains little from healing and much from mana.
- LOLA's best sets against those from WoWSims' weights: 0.4 to 3% more healing in fights of the logged lengths, 2 to 7%
  more in 5 minute ones, and between 2% less and 2% more in 2 minute ones.
- The weights are sensitive to the fight: in 2 minute fights haste is the best stat, in 5 minute ones mana per 5.
- Assumed, not measured: Soul Warding and Mental Agility multiply, and Twin Disciplines does not raise the shield.
- Not checked against a priest's own combat log.

## Restoration shaman

WoWSims' 0/0/51 build: Riptide on whoever is hurt, Chain Heal from the Riptide target, Lesser Healing Wave on who is
low, Healing Wave on the tank, Nature's Swiftness, Mana Tide, and Water Shield renewed when its globes are used up. With and
without cancelling a heal its target no longer needs. Beside the gear of 2,104 ranked Restoration shamans:

| Stat | Model | Logs | LOLA before | LOLA |
| --- | ---: | ---: | ---: | ---: |
| Spirit | 0.2 to 0.3 | 1.9 or less | 0.25 | 0.3 |
| Intellect | 1.5 to 1.9 | 1.4 to 3.7 | 0.4 | 1.0 |
| Mana per 5 | 1.9 to 2.5 | 6.4 or less | 1.0 | 1.5 |
| Crit | 0.7 to 1.0 | 1.7 or less | 0.5 | 0.65 |
| Haste | 0.2 to 0.4 | not worn | 0.9 | 0.7 |

- LOLA's best sets against those from its scale before: 0 to 5% more healing in fights of the logged lengths and in 5
  minute ones, and within 1% in 2 minute ones.
- The weights stay below the model's on purpose. With the model's own, long fights gain more, and 2 minute ones lose 1
  to 3%.
- Against one shaman's own combat log of a 10 player dungeon: the same spells lead (Chain Heal, Riptide, Water Shield),
  and the sizes of Chain Heal and Riptide's ticks fit one and the same healing bonus, about 650, when Riptide's ticks
  take Purification twice. The model does so.

## Holy paladin

WoWSims' 33/16 build: Flash of Light most of the time, Holy Light for big wounds and on Infusion of Light, Holy Shock in
need, Divine Favor with Holy Light, Oath of Light on the tank. Illumination gives half a spell's base cost back on a
crit. Beside the gear of 2,080 ranked Holy paladins:

| Stat | Model | Logs | LOLA before | LOLA |
| --- | ---: | ---: | ---: | ---: |
| Spirit | 0.4 to 0.5 | 1.5 or less | 0.15 | 0.3 |
| Intellect | 1.8 to 2.0 | 1.4 to 3.7 | 0.6 | 1.2 |
| Mana per 5 | 2.2 to 2.8 | 5.5 or less | 0.9 | 1.6 |
| Crit | 1.4 to 1.5 | 2.2 to 5.0 | 0.7 | 1.2 |
| Haste | 0.9 to 1.1 | not measurable | 0.8 | 0.8 |

- LOLA's best sets against those from its scale before: 0 to 3% more healing in fights of the logged lengths, up to 4%
  in 5 minute ones, and between 0.5% less and 1% more in 2 minute ones.
- Left out: Light's Vigil, the crit of Boundless Light, whose size the data does not state, and Blessing of Light.
- WoWSims' comment on Illumination says 70% of the base cost, its data and the guides 50%; the model takes 50%.
- Not checked against a paladin's own combat log.
