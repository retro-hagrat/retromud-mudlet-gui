# RetroMUD GUI for Mudlet

This package adds a graphical interface to Mudlet for [RetroMUD](https://www.retromud.org). It has a status bar, two side columns, themes, health bars, a party panel, a chat panel, buttons, and aliases that walk you to world exits.

![The Wood theme: chat window, live map of the Tsoda Pools, status bars and buttons](doc/images/wood-theme.png)

The package works with [retromud-mudlet-mapper](https://github.com/retro-hagrat/retromud-mudlet-mapper) but does not need it. The two packages talk through events (`rmap.onRoom`, `rmap.onMoved`, `rmap.onState`, `rmap.onMapping`, `rmap.onUiReady`) and through `rmap.api`. Mapper 0.0.26 or newer provides all of them.

## Install

1. Download `retromud-gui.mpackage`. The `dist` folder of this repository and the Releases page have the same file.
2. In Mudlet, open the Package Manager (`Alt+O`), click Install, and pick the file.
3. Mudlet installs the mapper package (`retromud-mapper`) by itself when you install the GUI from the package repository. If you install the file by hand, install the mapper too.

## Build

You need Java and [Muddler](https://github.com/demonnic/muddler/releases). The `muddle` command must be on your PATH.

    ./build.sh        # builds, then copies the package to dist/
    sh test/run.sh    # unit tests, needs a lua binary on PATH

## Release

1. Raise `version` in `mfile`.
2. Run `./build.sh`.
3. Commit `dist/retromud-gui.mpackage` and the version change.
4. Attach the same file to a GitHub release:

        gh release create v<version> dist/retromud-gui.mpackage --generate-notes

## Status

The GUI works in a live Mudlet profile. It has these parts:

- The frame: a status bar and two columns.
- Seven themes: six planet themes and the default `wood` theme.
- Health bars (HP, SP, EP) with the numbers on the bars.
- A party panel.
- A chat panel with tabs and a font size control.
- Buttons.
- A map host.

`doc/design.md` describes the modules. `doc/spec/` has the specifications.

Your own buttons: twelve buttons (3 rows of 4) sit under the chat. To show more, type `rgui buttons rows <3-12>`: each row has 4 buttons, so you can have up to 48. The chat window gets shorter as the button area gets taller. If you lower the number of rows, the buttons in the hidden rows are not deleted. They come back when you raise the number again. To set the name and the command of a button, right click it or click an empty one. A click on a button sends its command as if you typed it. If a Mudlet alias has that name, the alias runs. Otherwise the text goes to the game. Mudlet saves the buttons in `retromud-gui-settings.lua`.

Known limits:

- The map host builds its own map widget only when the mapper (older than 0.0.26) has no `rmap.map` pane.
- The map toggle and the `where`, `scan` and `undo` buttons use the commands of the mapper.
- Not every screen has been checked by eye yet.

## Commands

The package adds these commands. Type them in the Mudlet command line.

| Command | What it does |
|---|---|
| `rgui` or `rgui help` | Shows this list of commands in Mudlet. |
| `rgui theme` | Lists the themes and shows the active one. |
| `rgui theme <name>` | Switches to a theme. |
| `rgui theme reload` | Reads your theme files again and applies the active theme. |
| `rgui layout wide\|compact\|auto` | Chooses the layout of the screen. |
| `rgui tiles on\|off` | Turns the protection tiles on the party panel on or off. |

## Themes

A theme sets the colors, the font sizes, and the pictures of the GUI. To change the theme, click the theme button at the top right of the status bar and pick a theme. The default theme is `wood`: a black background with thin pixel wood borders on the buttons, the tabs and the status bar, and amber trim. The panels have no border. You can also type these commands:

    rgui theme            list the themes and show the active one
    rgui theme <name>     switch theme (wood, welstar, crypt, sosel, wysoom, raji, perdow)
    rgui theme reload     read your theme files again and apply the active theme
    rgui layout wide|compact|auto

### Edit a theme

Your changes go in the folder `retromud-gui-theme/` in your Mudlet profile folder. The profile folder is the folder that the Mudlet function `getMudletHomeDir()` returns, for example `~/.config/mudlet/profiles/<profile>`. An uninstall does not delete `retromud-gui-theme/`.

1. Create the folder `retromud-gui-theme/` if it does not exist.
2. Add or change the files that the next two sections describe.
3. Type `rgui theme reload`.

#### Change colors and fonts

Create the file `retromud-gui-theme/theme.lua`. The file must return a table. Only the values that you list change. They apply on top of the active theme. The GUI ignores an unknown key and a value of the wrong type, and it still applies the rest of the file.

    return {
      colors = {
        hp = { 255, 100, 100 },        -- { red, green, blue }, each 0 to 255
        sp = { 255, 180, 70 },
        ep = { 140, 210, 100 },
        text = { 236, 228, 220 },
        surface = { 20, 18, 24 },      -- panel background
      },
      fonts = { size = 11 },           -- you can also set family = "Some Font" and sizeSmall = 9
    }

You can set these color names: `surface`, `surfaceAlt`, `text`, `textMuted`, `accent`, `border`, `good`, `warn`, `danger`, `hp`, `sp`, `ep`, and `map = { background = {..}, exits = {..} }`.

The numbers on the HP, SP and EP bars are always black. Keep the three bar colors light so that the numbers stay easy to read.

`doc/spec/theming.md` section 5 has the full table of keys. `src/scripts/theme/presets.lua` has the values of the built-in themes. You can copy values from it.

#### Change the pictures

Put PNG files with these exact names in `retromud-gui-theme/`. A file in this folder replaces the picture of the active theme, for every theme.

| File | Used for | Size of the art (px) |
|---|---|---|
| `window.png` | the column background (a tile) | 128 x 128 |
| `panel.png` | the panels | 64 x 64, 16 px frame |
| `statusbar.png` | the status bar | 64 x 32 |
| `button.png` | the buttons | 48 x 48, 12 px frame |
| `tab.png`, `tabActive.png` | the chat tabs | 48 x 48, 12 px frame |

The GUI stretches the frame of a picture around the text. The middle of the picture must be one flat color, so that the text stays easy to read. `doc/spec/theming.md` section 6 has the rules. To go back to the picture of the theme, delete your file.

## Make new theme art

The pictures of the six planet themes come from the script `tools/theme-art/generate.py`. The script asks the Runware image service for each picture, then cleans it up into pixel art. You only need this if you want to make or change the art of a planet theme. The `wood` pictures were made this way, with a thin frame (see `THIN` in the script). The script also writes a `wood/panel.png`, because it cuts the status bar from it. Delete that file afterward, so that the panels stay without a border. To change the pictures for yourself, use the files in `retromud-gui-theme/` (see "Change the pictures").

You need Python 3 and the Pillow library, and a Runware API key. Put the key in the environment variable `RUNWARE_API_KEY`. Do not write the key in a file, and do not commit it.

Run all commands from the repository root:

    python3 tools/theme-art/generate.py --dry-run                 # print the prompts, no API call
    RUNWARE_API_KEY=... python3 tools/theme-art/generate.py --theme perdow --role panel
    RUNWARE_API_KEY=... python3 tools/theme-art/generate.py --theme perdow --role panel --seed 7
    python3 tools/theme-art/generate.py --from-raw                # redo the cleanup, no API call
    python3 tools/theme-art/generate.py --derive-tabs             # rebuild tab.png and tabActive.png from button.png

Without `--theme` and `--role`, the script makes every picture. The theme names are `wood`, `welstar`, `crypt`, `sosel`, `wysoom`, `raji`, and `perdow`. The role names are `window`, `panel`, `statusbar`, `button`, `tab`, and `tabActive`. The same seed gives a similar picture, so use `--seed` to try again with another one.

The script writes the pictures to `src/resources/themes/<theme>/<role>.png`. It keeps the raw downloads in `tmp/theme-art-raw/`, which git ignores. To try a picture without replacing the real one, add `--out <folder>`.

### Draw a picture in code

The image service could not draw waves that look like waves at 64 pixels. So the `wysoom` panel is drawn by a script and not generated: `tools/theme-art/wave_panel.py`. It makes frothy ocean waves on the top and the bottom, and a black border with small muted clouds on the sides. It needs only Pillow and no key. Edit the colors and the shapes at the top of the script, then run `python3 tools/theme-art/wave_panel.py`. Do not run `generate.py` for the `wysoom` panel afterward, because it replaces this picture.

### Edit the prompts

The prompts are in `tools/theme-art/generate.py`. A full prompt has four parts, and you edit each part in its own place:

- `STYLE`: the pixel art look that every picture shares. `NEGATIVE` lists what to avoid.
- `MOTIF`: one line for each theme, with its colors and its images. To change what a theme looks like, edit its line.
- `ROLES`: the text for each kind of picture, with its size and its frame.
- `ROLE_OVERRIDE`: a text for one theme and one role together. It replaces the `ROLES` text for that picture only. Use it when one picture needs its own idea.

The colors of a theme come from `src/scripts/theme/presets.lua`, so the picture and the theme match. The script paints the middle of each frame in a flat theme color, so the text stays easy to read.

To test a new motif once, run `--motif "your text" --theme <theme> --dry-run`. Remove `--dry-run` to make the picture. This replaces the motif of that theme for the one run and does not change the file.

After you make the pictures, run `./build.sh` and install the new package in Mudlet. `doc/spec/theming.md` section 7a has more detail.

## Map tabs

The map area has two tabs at its top: Map and Compass. Click a tab to switch. Mudlet remembers the tab you used last.

The Compass tab shows a compass rose, the eight compass words (north, northeast, east and so on), plus up and down. The words, the points of the rose and the up and down markers of the exits of your room are lit, and a line at the bottom left lists the exits. A click on a word walks that way, also when the word is dark. The red button at the bottom right sends `kill monster`. To send another command, set `killCommand` in `retromud-gui-settings.lua`, for example `killCommand = "kill orc"`.

## Chat font

Two small buttons, `-` and `+`, are at the bottom right of the chat window. Each tap changes the size of the chat text by 1, from 6 to 24. Mudlet saves the size.

## Use your HP, SP and EP in your own scripts

The GUI reads your prompt and the line at the start of each combat round (`--- HP:842/950  SP:604/604  EP:335/335`), and keeps the latest values in the table `rmgui.vitals.last`.

| Field | Meaning |
|---|---|
| `hp`, `hpMax` | your HP and your maximum HP |
| `sp`, `spMax` | your SP and your maximum SP |
| `ep`, `epMax` | your EP and your maximum EP |
| `gold`, `exp` | gold and experience. Each is `nil` when the latest prompt does not show it, for example the short `Hp: Sp: Ep:` prompt that comes while you heal. A combat round line keeps the last one. |

All values are numbers. The table is `nil` until the GUI reads the first of these lines, so check for it before you use it:

    local v = rmgui and rmgui.vitals and rmgui.vitals.last
    if v then
      echo(("HP is at %d of %d\n"):format(v.hp, v.hpMax))
    end

To run code when a value changes, handle the event `rmgui.onVitals`. Put this in a Mudlet script:

    registerNamedEventHandler("me", "low hp warning", "rmgui.onVitals", function(_, v)
      if v.hp < v.hpMax * 0.3 then
        cecho("\n<red>Low HP!\n")
      end
    end)

The first argument of the handler is the event name, and the second is the same table as `rmgui.vitals.last`. The event fires only when a line has a value that differs from the one before, so this example warns again on each change while your HP stays low.

The GUI makes a new table on each change. Read `rmgui.vitals.last` each time, and do not keep your own copy of it. Do not write to the table.

## Party bars

The panel under your own HP, SP and EP bars shows the name and the bars of each party member. It has room for 8 people.

To fill the panel, type `pssa`. The panel shows the last output of `pssa`. To refresh it, type `pssa` again. You can also put `pssa` on a Mudlet trigger for combat. Your own bars update from your prompt and from the line at the start of each combat round.

## Protection tiles

The party panel can show which protections each party member has. A protection is a spell or skill that guards a person, for example `stoneskin`. This needs the [retromud-qol](https://github.com/retro-hagrat/retromud-qol) package. The GUI works without it: with no qol, the party panel looks as before. You can install or remove qol at any time, also while Mudlet runs.

With qol, each person in the party panel gets one line: the name, three thin HP, SP and EP bars, and a row of small tiles, one for each protection. Hover over a thin bar to see its numbers. Six people fit in the panel. Each tile shows an icon. The colour of the tile tells you the state:

| Colour | Meaning |
|---|---|
| the theme's good colour (green in most themes) | The protection is on. |
| the theme's warn colour, with a number | The protection ends soon. The number is the seconds left. |
| a dark tile with a danger (red) outline | The protection should have ended, but the game did not say so yet. |
| pink or magenta | A debuff: a bad effect on that person. |

Move the mouse over a tile to see the name of the protection, its state and the time left. A time with `~` is an estimate.

A row shows at most 8 tiles. After them, a `+N` tile gives the number of other protections that are on. Move the mouse over it to see the list. A second count tile, in the debuff colour, gives the number of debuffs that are on and not shown.

You choose the tiles and their order with qol commands:

    prot watch <name>         add a protection to your watch list
    prot watch <name> <n>     move it to place n
    prot unwatch <name>       remove it from the list

A row shows only protections that are on. The ones on your watch list come first, in the order of the list. Then come the others that are on: debuffs first, then the ones that end soonest. A watched protection that is not on has no tile. To see who lacks a protection, open the protection grid. Your own row needs your name in qol: type `prot name <your name>`.

To turn the tiles off, type `rgui tiles off`. To turn them on again, type `rgui tiles on`. Mudlet saves the setting.

### The protection grid

The grid shows every protection of every party member in one window, with full names.

- To open the grid, click the word **Party** at the top of the party panel.
- To close the grid, click **Party** again. The window has no close button of its own.
- To move the grid, drag its title bar ("Protections"). To change its size, drag an edge or a corner.

The grid has a row for each protection: first the protections on your watch list, then the others that someone has now. It has a column for each person in the party. A cell shows the time left, `on` if the protection is on but has no time, or `-` if that person does not have it. A time with `~` is an estimate. The times count down while the grid is open.


## World transport

The world transport aliases (`wt`) moved to the `retromud-qol` package in GUI 0.0.8.

## License

The code of this package is licensed under the [MIT licence](LICENSE). The pixel art in `src/resources/themes/`
was generated with Runware for this project.

The MIT licence does **not** cover the protection tile icons in `src/resources/prots/`. They are third-party
works from [game-icons.net](https://game-icons.net/): icons made by Carl Olsen, Delapouite, Lorc, Rihlsul, Sbed,
SeregaCthtuf, Skoll and Willdabeast are licensed under [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/),
and the icon made by Zeromancer is in the public domain under
[CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). We converted them from SVG to 32 x 32 px PNG.
[src/resources/prots/CREDITS.md](src/resources/prots/CREDITS.md) gives the title, author, source and licence of
each icon, and [src/resources/prots/LICENSE.md](src/resources/prots/LICENSE.md) states their licence. The authors
do not endorse this package.
