# Design

The boards are on the design canvas: https://claude.ai/artifact/1vwKWStvChznLA1vDncxxw ("LOLA: design, with ADA merged in").
`python scripts/design-boards.py` writes its files to `canvas/` (not committed), so every board draws the window from
the same pieces: change a board there, then update the canvas from those files.

LOLA uses AME's design and components: the same tokens, Kit, Layout and Widgets, and
AME's board rules (a UI change starts on the canvas; a board uses only what the game can draw; colours and fonts
come from `Core/UI/Tokens.lua` on both sides; a surface is done when an in-game screenshot matches its board).
Every item name is a link: quality colour, icon, tooltip, Shift-click. Rare is `#3d9bff` and epic `#b866ff` wherever
LOLA draws the name; chat, tooltip titles and the game's own windows keep the game's colours. LOLA's accent is green `#4fb477`;
a roll card's only accent is its item's quality colour.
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
| Guide | G8 |
| Guide, scrolled down: group loot, the commands (GuideCards) | G8 |
| Without LOLA Data (NoData) | |
| Roll cards for group loot (Card*): drawn by `scripts/roll_cards.py` | the cards' D1-D12 |
