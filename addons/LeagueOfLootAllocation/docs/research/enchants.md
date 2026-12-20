# Which enchants players can get

A guildie's question (20 December 2026): LOLA's bear wore "Warden's Signet of Caution", a head enchant named like a ring.

**It is in the game's files, not in the game.** Spell 1293808 says "Permanently enchant a head slot item to give 30
Stamina", but the game does not know its item (274377). WoWSims keeps it in `leftover_db.json`, with 14 others it has no
use for. The public logs of 1,096 raiders (the top 100 of 11 specs on one Hyjal Summit boss) show nobody wearing any of
the 15, so LOLA Data leaves that file's enchants out: the four Warden's Signets and the Greater and Legendary
Amalgamations.

**Several enchants can share an effect.** The necklace, bracer and boots enchants of +5 agility are one effect in the
game, and LOLA Data kept only one of them. 20 effects are shared, so 4 in 10 raiders wore a necklace enchant LOLA did not
know. A row's `alt` now has the others.

**Cloaks.** Minor Resistance, Resistance, Greater Resistance, Lesser Fire and Shadow Resistance and Lesser Agility were
left out as not in Forever. Raiders wear all six (Greater Resistance: 205), so they are back. Nobody wears Greater Fire or
Greater Nature Resistance: those stay out.

**Bracer agility (effect 7656).** The data says phase 2, but 182 of them wear it: it is phase 1 now.

**Enchants given in percent** count as rating: 1% is 10 hit or haste, 14 crit, 12 dodge, 15 parry or 5 block (WoWSims'
numbers for Forever). Arcanum of Rapidity hastes melee and ranged attacks only, so it has a stat of its own, worth a
scale's haste and nothing to casters and healers. A scope's crit is for shots only: it counts for scales that weigh
ranged attack power above melee. A scope's hit, running speed and procs such as Crusader are not scored.

Many choices are close: Arcanum of Rapidity and Lesser Arcanum of Voracity (strength) are equal for Fury, and Minor Haste
beats the spell power kit on gloves by less than 2 for most healers.

On the head, raiders wear Arcanum of Focus (300), Arcanum of Rapidity (138) and Burning Steppes' Lesser Arcanums (264).
