# ghosthunt

A top-down, 2D pixel-art ghost-hunting game in **Godot 4.7** (GDScript). The
player explores a house, gathers evidence with tools, works out which of 14
ghost types is haunting it, and lights the matching candle in the
ghost's favourite room to calm the ghost and give it a home, while surviving the ghost's hunts. It plays with mouse and
keyboard or a controller.

## Gameplay docs: keep them current

`docs/` describes how the game plays and where each setting lives:

- `docs/ghosts.md`: ghost types and evidence, interactions, hunts, sanity
- `docs/evidence-and-tools.md`: the goal and ritual, controls, evidence,
  every tool
- `docs/house-objects.md`: furniture, decor, switchables, placement and
  centering
- `audio/sfx/README.md`: sound effect names and when they play

**When you change gameplay behaviour or a gameplay value** (chances,
cooldowns, thresholds, speeds, evidence, what a tool or object does, how
placement works), **update the matching page in `docs/` in the same
change.** Add a page if nothing fits, and list it in `docs/README.md`.
Follow the conventions in `docs/README.md`: give the value and where it's
set. Read the relevant page before changing that area, since it records
design intent.

Adding or renaming a sound name means updating `audio/sfx/README.md`.

## Project layout

- `scripts/`: GDScript. `ghost.gd` (the ghost and its hunts),
  `ghost_types/` (one small script per type), `player.gd`, `game.gd` (main
  loop, ritual, EMF sources), `house.gd` (tiles, placement),
  `interactables/` (switchables, doll), `tools/` (each tool's behaviour),
  `items/` (inventory and placed items).
- `scenes/`: `furniture/` and `house_decor/` hold one scene per object;
  `houses/` holds the maps (`tutorial_map.tscn`, `house_2.tscn`).
- `items/*.tres`: one file per toolbar item (footprint, stacking, art).
- `art/`: Aseprite sources and exported PNG sheets (with JSON frame tags).
- `audio/sfx/`: sound effects, found by name (see its README).
  `audio/normalize_loudness.py` evens out their loudness.

## Conventions

- Every script and setting has `##` doc comments in plain language, written
  for someone tuning the game in the Inspector. Keep that style. British
  spelling is used in comments ("centre", "favourite").
- Gameplay numbers are `@export` settings with a comment saying what they
  mean in play, so they can be tuned in the Inspector.
- **Art:** objects are drawn standing on the **bottom of their canvas**; the
  code positions them from their footprint (see `docs/house-objects.md`).
- Don't edit `.godot/` or hand-edit `.import` files unless needed (e.g. a
  sound's Loop Mode). The editor regenerates them.
- **Check every script you change with Godot** before reporting work. It
  isn't on the PATH; find the app with
  `mdfind "kMDItemCFBundleIdentifier == 'org.godotengine.godot'"` (it was in
  `~/Downloads/Godot.app`), then from the project folder run:
  `<Godot.app>/Contents/MacOS/Godot --headless --path . --check-only --script res://scripts/<file>.gd`
  No `SCRIPT ERROR` lines means it parses. This doesn't run the game, so say
  what wasn't tested and tell the user what to check in the editor.
- Don't run the game itself without keeping it away from the user's real
  saves (`user://save`): the Game node's Debug Clean Save setting deletes
  them at the start of a run (`scripts/save_files.gd`).
