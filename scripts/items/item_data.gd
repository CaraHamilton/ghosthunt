class_name ItemData
extends Resource
## The definition of one *kind* of item - the facts every copy shares.
## There is one .tres file per kind in res://items/ (e.g. thermometer.tres).
##
## Never put anything that changes during play in here: Resources are shared,
## so every thermometer would see the same value. Per-copy state (a
## thermometer's reading, a doll's residue) lives on the ItemInstance.

## Unique id, also the .tres file name (e.g. "thermometer" -> thermometer.tres).
@export var id: StringName
@export var display_name := ""
@export_multiline var description := ""
## Toolbar/floor icon. If empty, a gray square is shown.
@export var icon: Texture2D
## This item in the player's hand, drawn on top of them while it's selected
## (they switch to their hold_ animations). Just the item, exported from its
## own layer: 4 frames of 16x32 per row, rows hold_down, hold_up, hold_side.
## Empty = the item isn't shown in hand and the player walks normally.
@export var held_sheet: Texture2D
## This item lying on the floor, drawn at full size with its bottom-centre on
## the spot it was dropped. Empty = a small version of the icon.
@export var floor_sprite: Texture2D
## How many frames floor_sprite holds, side by side and all the same width.
## Above 1, the item loops through them while it lies there (e.g. the
## lighter's flame flickering).
@export_range(1, 16) var floor_frames := 1
## How long (seconds) each floor_sprite frame shows before the next.
@export var floor_frame_time := 0.2
## If unticked, the item can never be put down (right click or Q) - like
## the journal, which always stays in your hands.
@export var can_place := true
## If ticked, the item can be placed up on tables, counters and other
## surfaces (see Prop.surface). Unticked, it can only go on the floor.
@export var can_place_on_surfaces := false
## The patch of floor (width, depth in px) the player bumps into when this
## item is placed on a floor tile - match it to the bottom of its art. It
## sits in the middle of the tile and is capped at the tile (16x16). The item
## is drawn standing on its front edge, so its base is centred on the tile
## too (on a table, it rests that far back on the top): draw the art
## standing on the bottom of its canvas, with no padding underneath. Ghosts
## walk through it either way. The item still takes the whole tile: nothing
## else can be placed there.
## Keep it at least 5 wide and 11 deep if a row of these should stop the
## player; anything smaller leaves gaps they can squeeze through.
@export var footprint := Vector2(16, 16)
## The footprint when it's set down facing left or right, for floor art with
## direction frames (see ItemPickup.floor_frame_region) - a long tool lying
## sideways is wider than deep. (0, 0) = the same as `footprint`, which is
## then used for facing up and down.
@export var side_footprint := Vector2.ZERO
## How many fit in one slot. Tools with their own state should stay at 1.
@export_range(1, 999) var max_stack := 1
## Script (extending ItemInstance) that gives this item its behaviour.
## Empty = a plain item with no special behaviour.
@export var instance_script: Script
## Scene spawned when the item is dropped. Empty = the generic floor pickup.
## Its root needs an `item` property (see ItemPickup, Doll).
@export var world_scene: PackedScene
