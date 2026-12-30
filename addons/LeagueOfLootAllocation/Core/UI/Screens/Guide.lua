-- The Guide tab (board "Guide"): what LOLA does and where its numbers come from, in short sections of points.
-- It says only what LOLA does now. Pure.
local _, ns = ...

local Guide = {}
ns.Guide = Guide

Guide.SECTIONS = {
  {
    "Scores",
    {
      "An item's score is each stat times its weight in the scale, added up.",
      "Each equipment set and talent group has a spec and a scale: pick them on the Scales tab. "
        .. "LOLA guesses a set's from its name, a talent group's from its points.",
      "Scales: LOLA's own, WoWSims', or yours. Copy one to change its weights, or Import a Pawn string.",
      "Until you pick one, a talent group gets the scale for the tree it has most points in, where a class's trees "
        .. "want different stats: Combat or Subtlety Rogue, Arms or Fury Warrior, Discipline or Holy Priest, ranged "
        .. "or Survival Hunter, and each Mage and Warlock tree.",
      "Survival Hunters get one of three scales, by talents and weapons:",
      "- Ranged: without Predator's Edge.",
      "- Weave: with Predator's Edge and Mortal Shots, and nothing in the off hand.",
      "- Melee: everyone else.",
      "A Suggestion box on the Scales tab says when a pick no longer fits: a talent group set to a spec its "
        .. "points have left, a scale for another tree or spec, or a copy of a scale whose weights LOLA has "
        .. "changed since. Nothing changes until you press its button; Dismiss hides it until it changes.",
      "- Update keeps your own changes: LOLA's new weights, plus what you changed from the ones you copied.",
      "Hit, crit, haste and expertise weigh per 1%, as Pawn and Forever's tooltips count them.",
      "Slow main hands score more for Warriors, Rogues, Retribution, Enhancement and Hunters in melee: many abilities "
        .. "hit for the "
        .. "weapon's damage, so at the same damage per second the slow one hits harder. Counted from 2.6 seconds; "
        .. "least for Assassination, whose daggers are all fast. An off hand's speed counts a little for Fury only. "
        .. "Hunters who only shoot gain a little from a fast bow or gun.",
      "Hit, expertise and a tank's defense count only up to the cap against a raid boss, less the hit your talents "
        .. "and race give. Past it they count nothing, with two exceptions:",
      "- With two weapons, hit past 8% still makes white swings miss less, up to 27%, which leaves more room for "
        .. "them to crit: it counts half.",
      "- A tank facing the boss still loses parries to expertise past 6.5%, up to about 14%: it counts half.",
      "Where you stand: under the model on the Best in slot tab (your set, or the loadout shown), and under the "
        .. "game's character window. Green is reached; red says how much is short, in rating (defense in skill). "
        .. "Point at a line to see what comes from items, enchants and set bonuses.",
      "A shield tank also sees crushing blows: miss, dodge, parry and block against a boss, from your character "
        .. "sheet, need 102.4% together to push them off. Bears have no block, so they can't.",
      "LOLA's default weights come from WoWSims' sims for Forever where it has them, checked against guides; "
        .. "LOLA's own fill the rest (Mage, Warlock, Feral cat, Balance, the healers and Protection Paladin).",
      "Talents and racials that change what a stat is worth are added to LOLA's own scales. The Scales tab lists "
        .. "them under the weights:",
      "- A bonus to a stat's total, such as Heart of the Wild's 10% intellect or the Human Spirit, makes the stat "
        .. "worth that much more.",
      "- A stat that adds another, such as Careful Aim's intellect to attack power, adds that stat's weight.",
      "- Hit from talents or race, such as Precision, lowers the hit gear needs.",
      "- A warrior's Weaponmaster adds points to a weapon for its type: most to swords, then axes and polearms, "
        .. "then maces and staves.",
      "WoWSims measures its weights on a character with talents, so those scales, LOLA's scales made from them "
        .. "(Balance, Hunter, Priest, Rogue, Warrior, Enhancement, Elemental, Retribution and each Warlock tree) and your "
        .. "copies count the talents already. Only racials and the lower hit cap are added.",
      "- Stats against a creature type, such as a tier set's attack power against Humanoids, count as often as "
        .. "this phase's raid bosses are that type: about 44% of the fights in Onyxia's Lair, Hyjal Summit and "
        .. "Barrow Deeps are Humanoids.",
      "- Bloom makes each point of spirit worth about 0.95 healing, 0.76 with Nature's Splendor (four "
        .. "Rejuvenations and a Regrowth kept rolling, each running out).",
    },
  },
  {
    "Loadouts",
    {
      "LOLA builds three from the set's scale: Raid BiS (this phase), Pre-raid BiS (no raid loot) and "
        .. "Low effort (quests, dungeons, vendors, crafting). WoWSims' loadouts are listed too.",
      "Only items you can use at your level, or could after training a weapon skill. Bind-on-pickup crafts "
        .. "only with the profession.",
      "Weapons your talents fight with: daggers with Mutilate; one in each hand with a warrior's Dual Wield "
        .. "Specialization or a hunter's Predator's Edge, unless the scale leaves the off hand out. No throwing "
        .. "weapons for hunters.",
      "Only your faction's items, quests and vendors. Unique-Equipped limits hold: one Watchers' signet, "
        .. "two crafted tier 1 pieces.",
      "Each slot of LOLA's loadouts gets the enchant that scores best on its item. Running speed is not "
        .. "scored. Click the small enchant slot for every enchant, ranked.",
      "Crusader, Fiery Weapon and Lifestealing count as what they give on average. Crusader's strength is up about "
        .. "45% of the time in a main hand, for most.",
      "Insight counts as the spirit it doubles: your own, up about a fifth of the time.",
      "Resistances count 0.1 a point and armor 0.02 when the scale gives them no weight, so +5 to all "
        .. "resistances beats +5 to one.",
      "Click a slot for every choice, ranked. Weapons rank as both hands. My set shows the set as it is.",
      "With AME or Auctionator: the loadout menu's Shopping list makes a list of what you don't own and "
        .. "could buy.",
    },
  },
  {
    "Equipment sets",
    {
      "An item is compared with each set from the game's Equipment Manager, scored with that set's scale, "
        .. "even a set whose items are in your bank.",
      "A green arrow on an item in your bags, at a vendor, in loot or the auction house: an upgrade for one of "
        .. "your sets.",
      "An item's tooltip shows the change for each set. Hold Shift to see what it replaces, its score and where it "
        .. "drops.",
      "An off hand against a two-hander goes with your best one-hand main hand: worn, in a set, in your bags, or "
        .. "in your bank as LOLA saw it the last time you opened it.",
    },
  },
  {
    "Set bonuses and effects",
    {
      "Set bonuses count in every score, and a loadout takes a set's pieces when the bonus is worth it.",
      "A bonus that does something else than give stats, such as the energy three Stormshroud pieces restore, counts "
        .. "as the damage a second it adds for your spec in simulated fights.",
      "An item that is only worth it with something else says what it needs, in its tooltip and on the Compare tab: "
        .. "more pieces of its set, or the Weaponmaster talent. The number beside it is what the item adds once you "
        .. "have that, with what the other pieces replace counted.",
      'When a swap breaks a set bonus, the tooltip names it. "Counted above" means the change already has it in. '
        .. '"Not counted" is a bonus LOLA has no number for, so the change leaves it out: '
        .. "weigh that one yourself.",
      "For healers and tanks, a bonus that changes a spell, such as Grovekeeper's Swiftmend, counts as an estimate "
        .. "in the spec's main stat: about 15 healing per 1%. Survival and utility bonuses count nothing.",
      "A proc that gives stats counts as how often it is up, times those stats; an on-use effect as its "
        .. "length over its cooldown.",
      "An effect that does damage, such as Buriza-Do Kyanon's, counts as the damage a second it adds in your hands: "
        .. "nothing for a caster whose weapon never hits. It is worth what simulated fights say for your spec, and "
        .. "your own scale can give Effect damage a second its own weight.",
      "Effects whose rate is not known are not scored: the tooltip says so.",
      "Effects that cannot be used in combat, such as a drink that restores mana, are not scored either.",
      "A proc that heals, such as Taldramir's wisp, counts as the healing bonus that heals as much per second, "
        .. "taking 1 healing bonus as 0.4 healing a second for a healer casting all fight.",
      "Idols, librams and totems: an estimate from Forever's best-in-slot lists, in the spec's main stat. "
        .. "One no list names is not scored.",
    },
  },
  {
    "GearScore",
    {
      "Yours is in LOLA's title and under your character; other players' in their tooltip and inspect window, "
        .. "read by inspecting them. With "
        .. "GearScore (Forever), TacoTip or GearScoreLite installed, that addon shows them instead.",
      "It comes from each item's level, quality and slot; an enchanted item counts 5% more, whichever enchant it is.",
      "Colours are fixed: grey, white (200), green (400), blue (600), purple (900), orange (1100 and up).",
      "Your group: hover LOLA in the addon menu, or a broker display, or type /lola gs.",
      "Nameplates show the GearScore of players LOLA has read, beside the health bar: Plater's or the game's.",
    },
  },
  {
    "Damage as gear improves",
    {
      "The Damage tab shows what each damage build of a class can do at five steps of gear, from dungeon blues to "
        .. "Raid BiS, in a 3 or a 5 minute fight.",
      "The numbers are simulated with WoWSims Forever (wowsims.com/forever): one raid boss, full raid buffs, and the "
        .. "best set LOLA finds at each step. They are what the gear can do, not your own damage.",
      "On your own class, a dot on each line is the gear you wear:",
      "- Its place to the right is your GearScore, which comes from item level and quality, and enchants.",
      "- Its height is your gear's score under that build's scale, enchants counted. Under the line, enchants are "
        .. "missing or the stats suit another build better.",
      "- A number with < before it: your gear scores less than the first step.",
      "Healers and tanks have no line yet.",
    },
  },
  {
    "For a real answer",
    {
      "Compare, then Copy for WoWSims, and paste it in WoWSims' JSON import to sim both sets.",
      "Any item: bind a key to Compare the item under the mouse (Options, Keybindings, AddOns, LOLA).",
    },
  },
  {
    "Loot council",
    {
      "For guilds that run loot council with EP/GP. /lola loot opens the loot window; LOLA shows the Want window when the loot master offers items.",
      "Loot by, at the right of the loot window's tabs, switches between the loot council and rolls (below).",
      "Alt-click an item in your bags, or in a boss's loot, to add it to the loot and pick it, while you lead the raid, assist, are its loot master or sit on the council.",
      "More items or players than fit? Turn the mouse wheel over the list.",
      "- An item still on the boss, such as a bind-on-pickup blue, goes to the winner straight from the boss's loot (master loot). If the loot is closed when you award it, it goes the next time you open it.",
      "In a raid, the loot master's LOLA lists the epics they loot from each boss. At the end, Offer all to the raid lists them in a window, and in raid chat for players without LOLA.",
      "Raiders answer Want or Pass for the items they can use: all but those ruled out by armour or weapon type, class, race, level, faction, reputation or an untrained weapon skill. Without LOLA: !w and the numbers (!w 1 3), or !p.",
      "They have 90 seconds, with a countdown on everyone's screen for the last 10: officers set both on the Prices tab. The loot master can Close now when the raid is in a rush; a late answer still counts.",
      "The game shows the countdown only when the group's leader starts it. If it refuses yours, the last numbers are said in chat.",
      "Each Want carries the raider's upgrade: points under LOLA's loot scales, which are the same for everyone and can't be changed. Every spec's step from Pre-raid BiS to Raid BiS is 1000 points.",
      "Points compare progress, not damage. For damage dealers, the council's Damage column also estimates what the upgrade adds in a raid fight, from simulated fights. Healers, tanks and raiders with an older LOLA show a dash there.",
      "The upgrade is measured against the better of what the raider wears now and what they wore at the week's boss kills, slot by slot: putting on a worse item before the loot is handed out doesn't make it bigger. The council's Checked column says kill gear when that made a difference.",
      "The raid spec is the talent tree a raider had at each boss kill over four weeks, each raid counting the same. Officers can pick it instead on the Log tab.",
      "The council window opens for every officer when items are offered. Officers see each wanter's priority (EP / GP), upgrade, raid spec and the officers' votes. One of them clicks a player's row and presses Award; nothing is given out on its own.",
      "Nobody wants it? Pick the disenchanter for raid loot under the items, then Disenchant beside it: they get it to disenchant, for no GP and with no entry in the log. Take it back on the Awards tab to offer it again.",
      "On Award, the loot master's LOLA opens a trade with the winner if they stand close enough, else whispers them to come and trade. LOLA puts every item awarded to them in the trade window.",
      "EP/GP is a log in the officers' LOLA, shared over the guild channel: awards, EP to the raid (the players logged in), decay, raid-spec picks, each with Undo. The game doesn't let addons write officer notes or guild info.",
      "Prices: GP per item type, and items with their own price, set by officers on the Prices tab. Your GP starts at the base GP (100).",
    },
  },
  {
    "Loot by rolls",
    {
      "For raids without the council: soft reserves, then main spec, then off spec, with +1s. No raider needs LOLA.",
      "When you loot a boss, raid chat lists its loot and who reserved each item (Settings, Raid loot).",
      "Pick an item on the Rolls tab and press Roll. A raid warning says who reserved it and how to roll: /roll for main spec, /roll 99 for off spec.",
      "Raiders with LOLA get a small window instead: Main spec, Off spec or Pass, with the time left and their own upgrade.",
      "Hand out the loot yourself? The same window opens for your own rolls when you can use the item. It closes when you roll or pass.",
      "The last five seconds count down on everyone's screen, or in chat when you don't lead the group.",
      "LOLA reads the rolls from chat, and one a second late still counts. A player's first roll counts; a second shows as rolled twice.",
      "The order: main spec before off spec; fewer +1s first; then the higher roll.",
      "- A soft reserved item goes to those who reserved it and are in the raid. If none of them rolls, it goes to MS and OS for everyone; Open to all does that at once.",
      "- A tie at the top says so: click one of them and Award (say, when the other withdraws), or Roll off the tie, and only the tied roll again.",
      "Beside each roll, the loot master sees the raider's upgrade, as the council does: raid spec, points, damage, what it replaces, and how it was checked. It doesn't change the order.",
      "The item says who it is for: tank, healer, caster, melee or ranged. Defense, block, dodge or parry make a tank's item, more healing than spell damage a healer's. A few items give no hint, and say nothing.",
      "- Each roller's role stands beside their raid spec, green when the item is for it. When it isn't, an MS roll is red; an OS roll only when no spec of their class is for the item. It doesn't change the order.",
      "- Healer? with a question mark: their raid spec isn't known, but the class can be it.",
      "- The upgrade is for the raid spec, for an off-spec roll too.",
      "- No report: the raider has no LOLA, or an older one, or LOLA can't score the item.",
      "Give to hands an item to anyone in the raid, rolled for or not, and to those who rolled and have left.",
      "Several of the same item? Roll once. Award the first, then click the next player in the same rolls and Award again. Give to and Disenchant work for the rest too. Each copy gets its own line on the Awards tab.",
      "When the time runs out, raid chat names the highest. Click a player and Award: raid chat says who got it and how, and the trade works as the council's.",
      "Take back a roll's award on the Awards tab and its rolls stay: the player it was taken from drops to the "
        .. "bottom, so award it to the next in line.",
      "Nobody wants it? Pick the disenchanter for raid loot from the raid, under the items, then Disenchant beside it: they get "
        .. "it to disenchant, with no +1, and raid chat says so.",
      "Use +1s, under the items on the Rolls tab, turns them on or off. Off, they neither order the rolls nor grow, and the totals are kept.",
      "Turned on during a raid, they also count the main spec wins made earlier in it. A raid's first roll with +1s off says so in your chat.",
      "A main spec win adds a +1; a soft reserve or an off-spec win doesn't. +1s stay until you clear them on the Awards tab, where - and + change a player's by hand.",
      "A raider who whispers you !+1 is told how many they have.",
    },
  },
  {
    "Rolling with Gargul",
    {
      "A raid can mix LOLA and Gargul: a roll started in one opens the other's roll window too.",
      "- You start a roll in LOLA: raiders with Gargul get its window, with MS and OS. A roll-off opens it for the tied only.",
      "- The loot master runs Gargul: you get LOLA's window, with the buttons the loot master set up in Gargul. Your upgrade shows there too.",
      "With both addons on, you get one window: Gargul's. To start rolls from LOLA, turn Gargul off first: with it on, the raid's Gargul is not told.",
      "Your awards from rolls go in the award history of every Gargul in the raid, with who rolled what. Correct one or take it back, and theirs follows. Your own Gargul passes over them.",
      "If LOLA says your bonus roll is not known, the loot master's ranges did not reach you: ask for yours and /roll it.",
      "Only rolls and their awards are shared: soft reserves, +1s and the council stay in the loot master's addon. Turn it off in Settings, Raid loot.",
    },
  },
  {
    "Soft reserves",
    {
      "On softres.it, press Gargul Export and paste the text on the Soft reserves tab. Its CSV works too.",
      "The raid's LOLA gets the list: item tooltips say who reserved the item, in the raid and for 12 hours after the list was read.",
      "A raider who whispers you !sr is told what they reserved, or the page to reserve on.",
      "The tab lists the raid with their +1s and reserves, those without one first. Click a player to see only their items.",
      "Names under Reserved, not in the raid: someone who is away, or a name LOLA could not match.",
      "- A name typed wrong on softres.it, or without the surname, goes to the raider it fits: the tab shows what was typed, and chat tells the loot master.",
      "- When two raiders fit, or the class is another, LOLA leaves the name alone.",
      "Post missing SRs says in raid chat who in the raid has no reserve, with the page and !sr.",
      "SRs counts the players who reserved an item. Its tooltip names them all.",
    },
  },
  {
    "Soft reserves by whisper",
    {
      "Press Open whispers on the Soft reserves tab. A raider then whispers you !sr with the items linked, and is told what they reserved.",
      "- Each may reserve as many items as softres.it allows. Without a list from there, you pick the number.",
      "- To change it, they whisper !sr with the new items: those replace the old. !sr alone only shows what they have.",
      "- Too many items, or one that is hard reserved: LOLA says so and nothing changes.",
      "A new export from softres.it keeps the whispered reserves. If a raider changed theirs on the page after the whisper, the page counts and chat tells you.",
      "- An export from another raid's page starts without them, and so does one read 12 hours later.",
      "Press Lock SRs when the raid starts: no whisper and no new export changes anything until you unlock.",
      "The game can hide whispers from addons in a boss fight. A raider who gets no answer whispers again after it.",
    },
  },
  {
    "Awards and the loot report",
    {
      "The Awards tab lists every award, by rolls or the council: tonight, the last 7 days, or all of them.",
      "Take back undoes an award: the council's through the log, a roll's with its +1. Raid chat says so.",
      "Right-click an award made by rolls to correct it: Change recipient (those who rolled come first), Won as (main spec, off spec, soft reserve, given, to disenchant), and whether it counts as a +1. The +1s and the loot report follow, and raid chat says who has it now.",
      "- See the rolls opens the item on the Rolls tab.",
      "- A winner trades the item back to you: LOLA takes it off them and opens its rolls. Click the player who gets it next, then Award.",
      "Export loot report gives a CSV of the awards listed, laid out as RCLootCouncil's: paste it on oxm.gg, or "
        .. "in a spreadsheet. Each award keeps its id, so a site skips what it already has.",
      "Awards, trades and take-backs are said in raid chat for everyone to see. Turn that off in Settings, Raid loot.",
      "- In a raid where you hand out loot, every trade you make with gold or a green or better item is said, awarded or not: what you gave, what you got and for how much.",
    },
  },
  {
    "Settings",
    {
      "Each thing LOLA adds to the game can be turned off on the Settings tab: tooltip lines, arrows, "
        .. "GearScore lines, reading your group. The minimap button is off until you turn it on.",
      "Look: Modern is flat and dark. Fantasy has the game's own metal frame, leather and parchment, and its font. It "
        .. "changes at once, for LOLA's windows and the roll cards.",
    },
  },
  {
    "Where the data comes from",
    {
      "Items, sources, sets and effects: the WoWSims Forever database, with LOLA's fixes. "
        .. "Items it lacks are read from the game.",
      "They are in LOLA Data, an addon of its own. Without it there are no item scores, arrows or loadouts, and no "
        .. "upgrades for the loot council; the roll cards, raid loot and GearScore work.",
    },
  },
  {
    "Group loot: the roll cards",
    {
      "When the game asks you to roll Need, Greed or Pass, a card takes the place of its roll frame: who chose "
        .. "what, who is still to choose, and the time left. Hover the counts for names.",
      "With AME installed, the card shows what the item is worth, and whether to sell, vendor or disenchant it.",
      "Move the cards in the game's Edit Mode. Turn them off in Settings, Group loot, or with /lola off: the "
        .. "game's own roll frames come back.",
      "Raid loot, by council or /roll, is handed out by a loot master and works apart from the cards.",
    },
  },
  {
    "Main spec and off spec on the cards",
    {
      "Off spec needs everyone in the group to run LOLA with its roll cards turned on. Someone who uses LOLA for "
        .. "gear scores and turned the cards off does not count.",
      "If someone is missing, Off spec is grey and its tooltip names them. Need, Greed and Pass always work.",
      "Main spec rolls Need at once. Off spec waits: it passes if someone rolls main spec, else it rolls Need "
        .. "before the time runs out.",
      "In a raid's /roll, main spec is /roll and off spec /roll 99. That works without LOLA.",
    },
  },
  {
    "Disenchanting in group loot",
    {
      "The group leader names the disenchanter for group loot with /lola de, among members with Enchanting. The "
        .. "loot master's disenchanter for raid loot is picked in the loot window.",
      "Disenchant takes Greed's place when the item binds on pickup and its materials are worth more than a "
        .. "vendor pays. Everyone needs the cards, and someone needs AME for the prices.",
      "Those who chose Disenchant roll 1-1000 for the materials, by themselves. The highest gets them; "
        .. "/lola de list shows the disenchanter what they owe.",
    },
  },
  {
    "Commands",
    {
      "/lola opens this window, /lola loot the loot window. /lola gs lists your group's GearScore in chat.",
      "/lola status says whether the roll cards are on and how many in your group have them.",
      "/lola on and /lola off turn the cards on and off.",
    },
  },
}

-- Tree(): the book, which keeps the page it is open at
function Guide.Tree()
  return {
    {
      id = "guide",
      type = "guidebook",
      props = { title = "What LOLA does", sections = Guide.SECTIONS },
      meta = { grow = 1 },
    },
  }
end
