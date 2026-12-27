# Design

The boards are on the design canvas: https://claude.ai/artifact/1vwKWStvChznLA1vDncxxw ("LOLA: design, with ADA merged in").
`python scripts/design-boards.py` writes its files to `canvas/` (not committed), so every board draws the window from
the same pieces: change a board there, then update the canvas from those files.

LOLA uses AME's design and components: the same tokens, Kit, Layout and Widgets, and
AME's board rules (a UI change starts on the canvas; a board uses only what the game can draw; colours and fonts
come from `shared/EvanionUI/Themes.lua` and `Core/UI/Tokens.lua` on both sides; a surface is done when an in-game screenshot matches its board).
Every item name is a link: quality colour, icon, tooltip, Shift-click. Rare is `#3d9bff` and epic `#b866ff` wherever
LOLA draws the name; chat, tooltip titles and the game's own windows keep the game's colours. LOLA's accent is green `#4fb477`;
a roll card's only accent is its item's quality colour.

## Themes

Settings, Look: Modern (the boards here) or Fantasy. Fantasy's boards are on AME's canvas, page "Themes"
(https://claude.ai/artifact/5nUz7o6cSbZq1BihHu6Nrj): familiar, like the game's own windows, but calmer.

- A theme is data: `T.themes` in the shared `Themes.lua` (`shared/EvanionUI`), and the cards' own in `GroupLoot/UI/Tokens.lua`. Screens and
  widgets name a colour (`Kit.Box(f, "panel", "line")`) and never ask which theme it is; `Skin.lua` beside it draws what
  needs the game's art (window edge, slot frame, parchment).
- A theme never changes item quality, better and worse, the counts on a roll card, or LOLA's green.
- The layouts stay: the metal edge stands around the window, and only the title bar's height differs.
- The thick metal and the portrait belong to windows; what floats over the game (roll cards, lists) has a thin edge.
- Parchment is for pages to read (the Guide), not for lists and numbers.
- The art is the game's own, asked for by name; nothing of it is in the repository, and the boards draw stand-ins.

The items on the boards are real classic items used as examples; scores and drop chances are illustrative.

| Board | Stories |
|---|---|
| Best in slot, on the character screen (Main) | G6 |
| A slot opened: every choice, ranked (Slot) | G6, G7 |
| Loadouts per equipment set: WoWSims' and yours (Loadouts) | G11 |
| Caps under the model, on the character window, and a line's tooltip (Caps, CharCaps, CapsTip) | G15 |
| Tooltip lines: score, change, sets, proc, BiS (Tooltip) | G1, G4, G5, G7, G12 |
| Upgrade arrows in the bags (Bags) | G2, G12 |
| Compare against your equipment sets (Sets) | G12 |
| Compare before you equip, and the WoWSims export (Compare) | G9, G10 |
| Damage as gear improves, per build of a class (Damage): numbers from `Generated/Damage.lua` | G16 |
| Scales: the weights, and yours (Scales) | G3 |
| Importing a Pawn string (Import) | G3 |
| Guide: a book, opened at its contents; its text is `Core/UI/Screens/Guide.lua`, paged by `scripts/guide_book.py` | G8 |
| Guide, turned to group loot (GuideCards) | G8 |
| Without LOLA Data (NoData) | |
| Roll cards for group loot (Card*): drawn by `scripts/roll_cards.py` | the cards' D1-D12 |
