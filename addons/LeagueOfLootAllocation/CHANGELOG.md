# Changelog

## [0.1.1](https://github.com/Evanion/wow-addons/compare/lola-v0.1.0...lola-v0.1.1) (2026-12-20)


### New

* **lola-data:** every set bonus WoWSims has, and what its effects add in damage ([c7698a4](https://github.com/Evanion/wow-addons/commit/c7698a432ad7647881edc177bbf8887de7e8cb4c))
* **lola-data:** the damage an item's effect does, for weapons, trinkets and on-use items ([0492ca3](https://github.com/Evanion/wow-addons/commit/0492ca395ed49ad20efbbf70502d1d46c6932d36))
* **lola:** a Damage tab shows what better gear does for each build ([07e3076](https://github.com/Evanion/wow-addons/commit/07e307621752b6243514cf391982a876241afb64))
* **lola:** an item that is only worth it with something else says what it needs ([cb14dc7](https://github.com/Evanion/wow-addons/commit/cb14dc742c810bad8394c38d88390f205bf73a28))
* **lola:** Discipline priests get LOLA's own scale ([6e09007](https://github.com/Evanion/wow-addons/commit/6e09007e120fc6d5c6666892dc7fe2f1b91d56ac))
* **lola:** Frost mages count spell penetration, item effects and more mana ([4f6e57a](https://github.com/Evanion/wow-addons/commit/4f6e57a63b3e6256358412e1a6fe02063b13d2e9))
* **lola:** Holy priests get LOLA's own scale ([46e5684](https://github.com/Evanion/wow-addons/commit/46e56849ab76e9b04d1bd41b7b64fbad8d76f669))
* **lola:** item effects that do damage count in every score ([c74ff0c](https://github.com/Evanion/wow-addons/commit/c74ff0ca943aa03ad6c04ec01e64972ececb0829))
* **lola:** Restoration shamans and Holy paladins get scales from a model ([8407834](https://github.com/Evanion/wow-addons/commit/840783420cff80d01ff0c6404533daba7bb69d09))
* **lola:** set bonuses that add damage count, and loadouts find the best mix of sets ([0047261](https://github.com/Evanion/wow-addons/commit/0047261eab8401c1c1544f0f653448ed0e3d1f68))
* **lola:** tank scales count avoidance, and a bear's armor, for what they save ([4bf7197](https://github.com/Evanion/wow-addons/commit/4bf719716d58cf605da7fc27bef6179685b34a9b))
* **lola:** the council sees what each upgrade adds in damage ([f143ac0](https://github.com/Evanion/wow-addons/commit/f143ac0deb08ccbe78cfa09c6500f4c0221148c6))
* **lola:** the Damage tab has a line for Frost mages ([7725cdd](https://github.com/Evanion/wow-addons/commit/7725cdda1c644f6ad0b709b636a45c2fccc7c8c4))
* **lola:** Weaponmaster counts for a warrior's weapons: swords most, then axes and polearms ([b1dd3e1](https://github.com/Evanion/wow-addons/commit/b1dd3e168869c59beed12228c2459a1e2bc60791))


### Fixes

* **lola-data:** intellect's weight for hunters and Enhancement shamans, as simulated ([4375ae4](https://github.com/Evanion/wow-addons/commit/4375ae4722a25cc0cb964efa00a49f19105a2477))
* **lola:** damage scales match simulated gear swaps, and a slow main hand counts for melee ([63081d7](https://github.com/Evanion/wow-addons/commit/63081d7d0cd2e04f1996811b2108e96e4b24a0bd))
* **lola:** hunters count weapon speed and Surefooted, casters count spell penetration ([f2dc55f](https://github.com/Evanion/wow-addons/commit/f2dc55f1686f9e0892d85f2c4045b1acff39d885))
* **lola:** intellect and mana per 5 count more for Restoration druids ([6c7cec5](https://github.com/Evanion/wow-addons/commit/6c7cec5dde95d396caedcdb86c3909edbda8ed41))
* **lola:** loadouts and upgrades only suggest weapons your build fights with ([0cb1460](https://github.com/Evanion/wow-addons/commit/0cb14608d53391365b9e7a231dfc4ccce897f647))
* **lola:** talents no longer count twice in WoWSims' scales, and each Survival build gets its own ([80b460d](https://github.com/Evanion/wow-addons/commit/80b460dab9b14d02e72d1cf29e40fec532405f21))
* **lola:** the Scales tab's lists stay inside their boxes, however many sets you have ([263907c](https://github.com/Evanion/wow-addons/commit/263907cdd2bf5740973e176f998e77f92c266083))

## 0.1.0 (2026-12-19)


### New

* first public release, live group loot rolls with main spec, off spec and disenchanting ([413cd7f](https://github.com/Evanion/wow-addons/commit/413cd7f200a748b380b13c74ee36b230dc2e7964))
* gear scores, best in slot and raid loot join the roll cards in one addon ([e15b791](https://github.com/Evanion/wow-addons/commit/e15b7914b3cf2dbfb05f9a6ae17e281ca4374acc))
* LOLA works without LOLA Data, and says what it adds ([ef52f30](https://github.com/Evanion/wow-addons/commit/ef52f30b15086d4c46506b16dfbd16f33f0d1ebe))
* rare and epic item names are easier to read, in lighter blue and purple ([91be35d](https://github.com/Evanion/wow-addons/commit/91be35d08cf02a3a14e04ea27c667a69476937a0))


### Fixes

* a fault in the roll cards leaves the rest of LOLA working ([bfae503](https://github.com/Evanion/wow-addons/commit/bfae503679d97962ab5463b7c1fba57a4e712f4c))
* disenchant materials are rolled for with /roll 1-1000, so no other roll is taken for one ([66f01fb](https://github.com/Evanion/wow-addons/commit/66f01fb36a23626ecab21f6e317e1454c12f1eb0))
* gear a class can't wear is no longer marked as an upgrade when LOLA Data doesn't list it ([b3f7706](https://github.com/Evanion/wow-addons/commit/b3f77067c0ddb4f5fd9fd354080a096453ebfbdd))
* GearScore shows on player tooltips in the world, your own included ([028d031](https://github.com/Evanion/wow-addons/commit/028d0310189046e65d05057584647b39344754e8))
* only players whose LOLA cards are on count as running LOLA ([999cdf5](https://github.com/Evanion/wow-addons/commit/999cdf599bbb372b4dfaa8e78c58513349f50f2f))
* the countdown at the end of a roll is said in chat when you don't lead the group ([e50e427](https://github.com/Evanion/wow-addons/commit/e50e42769d474942bbe66cfda36a8f234e7ae6bc))
* the GearScore line stands clear of the weapon slots on the character and inspect windows ([bb6d087](https://github.com/Evanion/wow-addons/commit/bb6d0879df4ebc98a8b737dfb3fb4859622fc4b2))
* the loot master gets the roll window too, for items they can use ([a3d118e](https://github.com/Evanion/wow-addons/commit/a3d118e2d408f094c1c859b80a09f3bfa8b464f9))
* the loot master's roll window opens in the middle of the screen, as the raiders' does ([3972fdc](https://github.com/Evanion/wow-addons/commit/3972fdcf5d311cbaf1310e339c7158f5792aed5a))
* the roll cards start cleanly when switched on again after an error ([42e805d](https://github.com/Evanion/wow-addons/commit/42e805d3d0634d750cee58f4aad2ef134cc1bdb7))
* the Rolls tab is ready for the next step when a roll ends, with Disenchant by its picker ([ae08b13](https://github.com/Evanion/wow-addons/commit/ae08b13b9f607e0888531e25d71e64748ca5409c))
* the Want window lists the gear you can wear also without LOLA Data ([6caf622](https://github.com/Evanion/wow-addons/commit/6caf622c607e4ff1ee2e4d5c54544bb1ba4880ec))
