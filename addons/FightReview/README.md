# Fight Review (working name)

Look back at your raid's boss fights in the game: who died, in what order and to what, what hit the raid, and
everyone's damage and healing. `/fights` opens it.

The Raid tab's Consumables shows who had a flask or elixirs, food and a weapon oil or stone on. It goes by the last
ready check or pull timer in the minute before the pull; without one, the fight is not checked. Weapons are read by
inspecting raiders in range between pulls. What could not be read says "Not known", never "None".

- Every boss fight in a raid or dungeon is saved once it is over, up to 60, on your computer only.
- It reads the game's own damage meter, which must be on (Options, Damage Meter).
- `/fights last` saves the latest fight of any kind, `/fights status` says whether fights can be saved,
  `/fights log` runs the game's combat log while you are in a raid, `/fights clear` forgets every fight.
- `scripts/read-combat-log.py` turns the game's combat log into fights without names, to check LOLA's numbers.
