# EvanionUI: the look the addons share

One copy of the colours, themes and drawing helpers. Each addon ships its own private copy (`Libs/EvanionUI`), loaded
into its own namespace: an addon with an older copy never changes another one.

| File | What it holds |
|---|---|
| `Themes.lua` | `ns.Tokens`: the colours, and the themes (Modern, Fantasy) as data |
| `Kit.lua` | `ns.Kit`: colours, fonts, boxes and lines in the theme now used (`Kit.Use(name)`) |
| `Skin.lua` | `ns.Kit`: window edges, item slots and pages drawn with the game's own art |
| `Looks.lua` | `ns.Looks`: a look picked in one addon, in the others that can change theirs |

The addon's TOC loads `Themes.lua`, then its own `Core/UI/Tokens.lua` (its accent and extra colours), then `Kit.lua` and
`Skin.lua`; an addon with a choice of looks also `Looks.lua`. The fonts and icon come from the addon's own `media` folder.

**After a change here,** run `bash scripts/fetch-libs.sh` in the addons you work on: it copies the folder into `Libs/`,
which is not committed. CI checks every addon when this folder changes.

**Releases:** release-please only counts commits that touch an addon's own folder. A fix here that players should get
needs a line changed in each addon it is for, in the same commit.

**Licence:** LGPL-3.0-or-later, as the addons.
