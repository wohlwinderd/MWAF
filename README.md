# MWAF - Make WoW Amazing Forever

MWAF (Make WoW Amazing Forever) is a settings window for World of Warcraft: Forever
console variables (CVars). It covers the camera, graphics, nameplates, sound and interface. Changes are staged first, and nothing
is saved until you press Apply.

- Interface: **16001** (WoW: Forever 1.60.1, build 70938 confirmed in game)
- Saved variables: `MWAFDB` (account-wide)
- No libraries needed.

## Install

1. Copy the `MWAF` folder into `World of Warcraft\_forever_\Interface\AddOns\`.
   The finished path is `...\Interface\AddOns\MWAF\MWAF.toc`.
2. Start the game, or fully restart it if it was already running. `/reload` does not
   pick up a newly added addon.
3. On the character-select AddOns screen, make sure MWAF is ticked. If it shows as
   "out of date" after a patch, tick "Load out of date AddOns" or update `## Interface`.

## Use

| Command | What it does |
| --- | --- |
| `/mwaf` | Open or close the window |
| `/mwaf apply` | Apply the staged changes (live, no reload) |
| `/mwaf default` | Stage the Default preset (every setting at the game's default) |
| `/mwaf preset Raxxiety` | Stage a preset and open the window |
| `/mwaf presets` | List your presets |
| `/mwaf reload on` / `off` | Turn "Reload after Apply" on or off (off by default) |
| `/mwaf checkdefaults` | Compare the game's defaults with MWAF's and list differences in chat |
| `/mwaf minimap` / `on` / `off` | Show or hide the minimap button (off by default) |
| `/mwaf gamemenu` / `on` / `off` | Show or hide the button in the Esc game menu (on by default) |
| `/mwaf options` | Open MWAF in Esc > Options > AddOns |
| `/mwaf changelog`, `/mwaf about`, `/mwaf commands` | Open those pages |
| `/mwaf reset` | Move the window back to the center |
| `/mwaf help` | List every command |

`/mwaf` is the only slash command. `/ck` and `/consolekit` were removed in 1.1.0.

- **Apply works live.** Settings change as soon as you press Apply. No `/reload` needed.
  - Rows marked **(R)** may need a reload or a game restart to take full effect. Only
    two have the mark: Sound channels (`Sound_NumChannels`) and HDR output (`HDROutput`).
    MWAF offers a reload popup only when one of them changed. You can turn the popup off
    in Options.
  - **Reload after Apply** (bottom bar, Options, or `/mwaf reload on`) reloads after every
    Apply. It is off by default.
- **Tabs:** Camera, Graphics, Nameplates, Sound, Interface, Custom, Presets, Options, About.
- **Each row** shows the current value (`cur`) and the default (`def`). A green `*` marks
  a staged change. `(?)` means the CVar has not been verified in the Forever client code.
  Hover a row to see its source, whether it is combat-protected, and whether its default
  still needs checking. Right-click a row to unstage it.
- **Greyed-out rows** are CVars that the client does not have, or that are read-only or
  locked. Combat-protected CVars (most nameplate settings) are not greyed out: they work
  out of combat.
- **Bottom bar:**
  - **Apply** sets every staged CVar.
  - **Defaults** stages the defaults for the current tab. Shift-click to stage them for
    every tab.
  - **Revert** clears everything you staged.
  - **Cancel** clears what you staged and closes the window. The X button and Escape
    close the window but keep what you staged.
- **In combat** Apply is blocked. When combat ends, a popup asks whether to apply now.
- **Presets tab:**
  1. Paste lines such as `/console cameraDistanceMaxZoomFactor 2.6`,
     `/run SetCVar("name", value)` or `SET name "value"` (from Config.wtf).
  2. **Stage lines** stages them. Any CVar that is not on a built-in tab gets a control on
     the Custom tab.
  3. **Save preset** stores the lines under a name.
  4. In the preset list on the right, click a name to load it into the box. **Stage**
     stages the preset, and **Del** deletes it.
- **Built-in preset "Default"** puts every setting MWAF shows back to the game's default.
  It uses the game's own `GetCVarDefault` value when the client reports one, otherwise
  the value shipped in `Defaults.lua`. It is always listed first and cannot be deleted
  or overwritten.
- **Built-in preset "Raxxiety"** holds Raxxiety's lines: ResampleAlwaysSharpen 1,
  groundEffectDensity 256, groundEffectFade 370, groundEffectDist 500,
  cameraDistanceMaxZoomFactor 4.0, HDROutput 1, HDRFactor 1, lodObjectCullSize 8,
  terrainLodDist 1000, reflectionMode 3 and weatherDensity 3. Any CVar the client lacks
  is skipped, and the chat message lists what was skipped.
- **Esc game menu button** (on by default): a blue "MWAF" button in the addon group above
  AddOns (next to EllesmereUI's button if you use it). It copies the look of the menu's
  other buttons, so it matches the default UI, EllesmereUI, ElvUI or any other skin.
  Hover it for the full name. It closes the menu and opens the window. Turn it off in Options or with
  `/mwaf gamemenu off`.
- **Minimap button** (off by default; turn it on in Options or with `/mwaf minimap`): left-click opens the window, right-click opens a
  menu (Presets, Stage Default, Apply, Reload after Apply, Options, Changelog, About,
  Reset window position, Hide), drag to move it.
- **Options:** Esc > Options > AddOns > MWAF has the options plus Changelog, Commands and
  About pages. The window has the same options on its Options tab.

## Test in game

1. `/mwaf`. The window opens. Click through every tab and check that nothing shows a Lua
   error (turn errors on with `/console scriptErrors 1`).
2. On the Camera tab, move "Max camera distance" to 2.6. A green `*` and the staged
   count should appear. Press Apply. Without reloading, zoom out further, and
   `/dump GetCVar("cameraDistanceMaxZoomFactor")` should print 2.6.
3. `/mwaf checkdefaults`. It lists any CVar where the game's default differs from the
   one MWAF ships. Please send that list back so the shipped defaults can be fixed.
4. `/mwaf default`, then Apply. Everything returns to the game's defaults, no reload.
5. `/mwaf preset Raxxiety`. Read the chat line for skipped CVars, then press Apply. A
   reload popup appears only because HDR output is in the preset.
6. Press Esc: a blue "MWAF" button sits in the addon group above AddOns (right after
   EllesmereUI if loaded), the same style, width and font as the other buttons; its
   tooltip shows the full name; clicking it closes the menu and opens MWAF. Check Esc > Options >
   AddOns > MWAF shows the options, Changelog, Commands and About. `/mwaf minimap`
   turns the minimap button on; right-click it for the menu.
7. Enter combat (attack a target dummy) and press Apply. You should get the "blocked"
   message. Leave combat and the popup should appear.

## Development

- `lua tests/run.lua` runs the headless tests (Lua 5.1 with mocked client APIs).
- `luacheck .` uses `.luacheckrc`.
- `lua tools/gen_defaults.lua > Defaults.lua` rebuilds the shipped defaults from the CVar dump in `tools/data/`.
- `lua tools/gen_changelog.lua > CHANGELOG.md` rebuilds the changelog from `Changelog.lua`.
- `DEVNOTES.md` lists the verification status of every CVar.

## Changelog

See `CHANGELOG.md`, or `/mwaf changelog` in game. Latest:

- **1.1.2** Esc menu button now uses the menu's own button style and width, sits in the
  addon group above AddOns, and has a short blue MWAF label with the full name in the
  tooltip.
- **1.1.1** Button in the Esc game menu (on by default, can be hidden); minimap button
  off by default and no longer forced on when updating.

- **1.1.0** Apply works live (no /reload); (R) marks and a reload offer only for the two
  settings that may need one; built-in Default preset; grass defaults fixed to 16/70/70;
  combat-protected nameplate settings usable out of combat; Options, Changelog, Commands
  and About pages; minimap menu; `/mwaf` only.

## Credits

Made by Raxxiety - [twitch.tv/raxxiety](https://www.twitch.tv/raxxiety). License: GPL-3.0
(see `LICENSE`).
