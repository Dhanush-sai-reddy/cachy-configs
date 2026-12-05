# Hyprland config quick guide

- `hyprland.lua` is the active default config. It loads `keybinds.lua` with `require("keybinds")`.
- `hyprland-jakoolit-full.lua` is a separate, standalone JaKooLit port. It is not active unless you start Hyprland with `--config` pointing to it.
- `keybinds.lua` contains the keyboard shortcuts. `SUPER` means the Windows key.
- `scripts/Flashcards.sh` displays and controls the study card; `flashcards.json` holds the card data.

## Flashcard data

`flashcards.json` is strict JSON, so comments cannot be placed inside it. Add each card as an object with:

- `subject`: the deck or topic label shown above the card.
- `question`: the front of the card.
- `answer`: the back, shown when you flip the card.

The file is a JSON array; separate card objects with commas, but do not add a comma after the final object.

## Useful shortcuts

- `SUPER + ALT + CTRL + B`: toggle Waybar; starts it if it is not running.
- `SUPER + ALT + L`: cycle through the tiling layouts.
- `SUPER + ALT + F`: show or hide the flashcard; `SUPER + F` flips it; `SUPER + X` closes it.

After editing a Lua config, reload Hyprland with `hyprctl reload`. Check `hyprctl configerrors` if a setting does not apply.
