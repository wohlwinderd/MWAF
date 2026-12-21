# MWAF changelog

## 1.1.2 - November 17, 2026

- The Esc menu button now matches the menu: it uses the menu's own button instead of a red custom one, and copies the look of the buttons next to it (size, font, colours, textures) each time the menu opens, so it follows the default UI, EllesmereUI, ElvUI or any other skin.
- It moved to the addon group: right after EllesmereUI's button if that addon is loaded, otherwise its own group just above AddOns.
- Its label is a short blue MWAF; hover it to see the full name, MWAF - Make WoW Amazing Forever.

## 1.1.1 - November 17, 2026

- New button in the Esc game menu, "MWAF - Make WoW Amazing Forever", just below Options. It closes the menu and opens the MWAF window. On by default; turn it off in Options or with /mwaf gamemenu off.
- The minimap button is now off by default. Turn it on in Options or with /mwaf minimap. Updating no longer forces it back on.

## 1.1.0 - November 17, 2026

- Apply now changes settings live, with no /reload. Reload after Apply is an option and is off by default.
- Rows marked (R) may need a reload or game restart to take full effect (Sound channels, HDR output). MWAF offers a reload only when one of those changed.
- New built-in Default preset: every setting back to the game's own default. It uses the client's default values where the game reports them, otherwise the defaults shipped with MWAF.
- Fixed wrong fallback defaults: grass density 16, grass distance 70, grass fade 70 (were 48, 200, 70).
- Nameplate settings that are combat-protected are no longer greyed out. They can be changed out of combat and are marked as combat-protected.
- New Options, Changelog, Commands and About pages, in the game's Options > AddOns list and as tabs in the window. Minimap button right-click menu.
- The slash command is /mwaf only (/ck and /consolekit removed). /mwaf help lists everything.
- The minimap button is on by default and shown again for everyone updating.

## 1.0.1 - November 17, 2026

- Fixed rows from other tabs drawing outside the window over the game world, and staying on screen after the window was closed.
- Tidied the scroll bars.
- The built-in preset Declan was renamed Raxxiety; a saved copy carries over.

## 1.0.0 - November 17, 2026

- First release (as ConsoleKit, renamed MWAF the same day): settings window for console variables with staged Apply, defaults, paste box and presets.
