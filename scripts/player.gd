class_name Player
extends CharacterBody2D
## Top-down player. Walks with WASD/arrows, runs with Shift, and picks a
## toolbar slot with 1-9 or the mouse wheel.
##   Left mouse / F  uses the selected item while held (the doll and fog
##                   machine have no use in hand). Left-clicking a house
##                   object (sink, tub, book stack...) uses that instead,
##                   if it's within USE_REACH (8 px) of her feet - or does
##                   nothing if it's further. See left_click.
##   Right mouse     on her own tile or the 8 around it: picks up a placed
##                   tool (whatever she's holding), or puts the selected
##                   item down on an empty tile. Hold it to see which first.
##                   See right_click_target.
##   Q               places the selected item on the tile in front of her
##                   when let go (holding it shows which tile first).
##   E / Space       uses the closest house object within USE_REACH, or
##                   picks up the closest placed tool on her tile or the 8
##                   around it. See _interact_target.
## One item per tile; tables and other surfaces take items too. There's
## nowhere to hide: during a hunt, run and break the ghost's line of sight.
##
## Sanity starts full and slowly drains while in the house (it stops, but
## doesn't recover, outside). Reaching 0 isn't game over (being caught by the
## ghost is). Only restore_sanity() (e.g. medicine) brings it back up.

## Emitted once when sanity hits 0.
signal sanity_depleted

## How many inventory slots the player has. The toolbar shows the first
## TOOLBAR_SLOTS of them (all of them, for now).
const INVENTORY_SIZE := 9
const TOOLBAR_SLOTS := 9
## How close (px) the edge of her feet (her collision box) must be to a house
## object - its footprint, or for decor up on a table the tile it sits on - to
## use it: left click, E, or the lighter on a fire. Any way she faces.
const USE_REACH := 8.0
## Corner correction: walking straight into the corner of a wall or piece of
## furniture, overlapping it by up to this many px, slides her around it
## instead of stopping her dead.
const CORNER_NUDGE := 4
## The rows of an item's held_sheet, top to bottom.
const HELD_ROWS: Array[StringName] = [&"hold_down", &"hold_up", &"hold_side"]
## Light mask layer the player's sprite is on, instead of the default layer
## 1. World lights (the lighter, fireplaces) don't reach it directly - her
## PlayerLight copies the brightest of them, so overlapping lights don't add
## up on her. The UV beam's cone doesn't either (it would light her body in
## the cone's pattern) - UVBeam tints her with a soft glow instead.
const LIGHT_LAYER := 3

@export var walk_speed := 70.0

@export_group("Sound")
## Frames of the walk (and hold) animations where a foot lands - a footstep
## plays on each. Frames count from 0.
@export var footstep_frames: Array[int] = [1, 3]
## How loud her footsteps are (dB; 0 = as exported, -6 = about half).
@export var footstep_volume_db := -4.0

@export_group("Sanity")
@export var max_sanity := 100.0
## Sanity at the start of the game. Lower it to test hunts sooner.
@export_range(0.0, 100.0) var start_sanity := 100.0
## How much sanity drains per second just from being in the house
## (0.15/s = full to empty in about 11 minutes).
@export var sanity_drain_per_second := 0.15

@export_group("Lighter")
## How long (seconds) each frame of her lighting motion shows (the
## light_down / light_up / light_side rows of art/player_light.png).
@export var light_frame_time := 0.22
## The frame of the lighting motion where the flame touches and the fire,
## candle or jar catches (counting from 0: 1 is the second frame).
@export var light_catch_frame := 1

@export_group("Ritual")
## How far (px) she backs away from the jar once it's lit, so she
## doesn't stand in the way of the ghost appearing (16 = one tile). If
## something's in the way she goes as far as she can; with no room at all
## she stays where she is.
@export var ritual_step_back_distance := 24.0
## How fast (px/s) she backs away (her walk is 70).
@export var ritual_step_back_speed := 40.0

@export_group("")
var sanity := 100.0
## Sanity as a fraction of the maximum (0-1).
var sanity_ratio: float:
	get:
		return sanity / max_sanity
var is_dead := false
var facing := Vector2.DOWN
## True while a window like the journal is open: no moving or using items.
var in_menu := false

var inventory := Inventory.new(INVENTORY_SIZE, self)
var selected_slot := 0
var is_using_item := false
var selected_item: ItemInstance:
	get:
		return inventory.get_item(selected_slot)

## After closing a menu, ignore the use button until it's released, so the
## press that closed the journal doesn't instantly reopen it.
var _use_blocked_until_release := false
## Outlines the tile Q would place the selected item on.
var _place_highlight: PlaceHighlight
## On a controller: where the aim point (for holy water) is, from the
## player. It sits PAD_AIM_DEFAULT px ahead of her until the right stick
## moves it; then it stays where it was put (moving with her) until another
## toolbar slot is picked.
var _pad_aim := Vector2.ZERO
var _pad_aim_moved := false

## How fast (px/s) the right stick moves the aim point, at full tilt.
const PAD_AIM_SPEED := 160.0
## How far ahead of the player (px) the controller aim point starts.
const PAD_AIM_DEFAULT := 48.0
## How far (px) the right stick can move the aim point from the player.
const PAD_AIM_RANGE := 128.0


@onready var sprite: AnimatedSprite2D = $Sprite
## Her collision shape at her feet.
@onready var _feet: CollisionShape2D = $CollisionShape2D
## The selected item drawn in the player's hand, on top of the sprite.
@onready var held_item: Sprite2D = $Sprite/HeldItem


func _ready() -> void:
	sanity = minf(start_sanity, max_sanity)
	var layer := 1 << (LIGHT_LAYER - 1)
	sprite.light_mask = layer
	held_item.light_mask = layer
	add_child(PlayerLight.new())
	_place_highlight = PlaceHighlight.new()
	add_child(_place_highlight)
	inventory.changed.connect(_update_held_item)
	sprite.frame_changed.connect(_sync_held_item)
	sprite.frame_changed.connect(_play_footstep)
	sprite.animation_changed.connect(_sync_held_item)
	sprite.frame_changed.connect(_check_light_catch)
	sprite.animation_finished.connect(_on_sprite_animation_finished)
	_add_light_animations()
	_update_animation(false)


func _physics_process(delta: float) -> void:
	if not is_dead and is_in_house():
		lose_sanity(sanity_drain_per_second * delta)
	_update_item_use(delta)
	_update_pad_aim(delta)
	if is_dead:
		velocity = Vector2.ZERO
		return
	if is_lighting:
		velocity = Vector2.ZERO
		return
	if _step_back_left != Vector2.ZERO:
		_update_step_back(delta)
		return

	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	# (selected_item can be gone while using it - e.g. the last flask of holy
	# water was just thrown.)
	if in_menu or (is_using_item and selected_item and selected_item.blocks_movement):
		input = Vector2.ZERO
	velocity = input * walk_speed
	move_and_slide()
	_nudge_around_corners(input, delta)

	if input != Vector2.ZERO:
		facing = input.normalized()
	_update_animation(input != Vector2.ZERO)


## If walking straight (not diagonally) was blocked by just the edge of
## something, slides her sideways toward the gap - checking 1 px either side,
## then 2 px... up to CORNER_NUDGE - at no more than walking speed.
func _nudge_around_corners(input: Vector2, delta: float) -> void:
	var dir: Vector2
	if absf(input.y) < 0.1 and input.x != 0.0:
		dir = Vector2(signf(input.x), 0)
	elif absf(input.x) < 0.1 and input.y != 0.0:
		dir = Vector2(0, signf(input.y))
	else:
		return  # standing still, or diagonal (move_and_slide slides those)
	var step := dir * walk_speed * delta
	if not test_move(global_transform, step):
		return  # not blocked
	var side := Vector2(-dir.y, dir.x)
	# (+1: clearing an overlap of n px takes an n+1 px shift - Godot keeps a
	# tiny gap between colliding shapes.)
	for d in range(1, CORNER_NUDGE + 2):
		for s: float in [1.0, -1.0]:
			var shift := side * s * d
			# The sideways path must be clear, and the way ahead clear from there.
			if not test_move(global_transform, shift) \
					and not test_move(global_transform.translated(shift), step):
				move_and_collide(side * s * minf(d, walk_speed * delta))
				return


func _unhandled_input(event: InputEvent) -> void:
	if is_dead or in_menu:
		return
	for i in TOOLBAR_SLOTS:
		if event.is_action_pressed("tool_slot_%d" % (i + 1)):
			select_slot(i)
			return
	if event.is_action_pressed("next_tool"):
		select_slot(posmod(selected_slot + 1, TOOLBAR_SLOTS))
		return
	if event.is_action_pressed("prev_tool"):
		select_slot(posmod(selected_slot - 1, TOOLBAR_SLOTS))
		return
	# Hold Q to see where the item will go (and move/turn to aim), let go to
	# place it. A quick tap places it straight away.
	if event.is_action_pressed("place_item"):
		_place_highlight.aiming = true
		return
	if event.is_action_released("place_item"):
		if _place_highlight.aiming:
			_place_highlight.aiming = false
			place_selected()
		return
	# Left click on a house object (a sink...) uses it instead of the held
	# tool - and the tool stays unused until the button is let go.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
			and event.pressed and left_click(get_global_mouse_position()):
		_use_blocked_until_release = true
		_set_using_item(false)
		get_viewport().set_input_as_handled()
		return
	# Same as Q for right click: hold it to see what it will act on, let go.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			_place_highlight.mouse_aiming = true
		elif _place_highlight.mouse_aiming:
			_place_highlight.mouse_aiming = false
			right_click(get_global_mouse_position())
		get_viewport().set_input_as_handled()
		return
	if not event.is_action_pressed("interact"):
		return
	var target := _interact_target()
	if target:
		target.player_interact(self)
	get_viewport().set_input_as_handled()


func die() -> void:
	is_dead = true
	if _step_back_left != Vector2.ZERO:
		_step_back_left = Vector2.ZERO
		stepped_back.emit()
	if is_lighting:
		is_lighting = false
		_on_light_catch = Callable()
		light_motion_done.emit()
	_place_highlight.aiming = false
	_place_highlight.mouse_aiming = false
	velocity = Vector2.ZERO
	sprite.stop()
	sprite.modulate = Color(0.55, 0.55, 0.6)  # drained of colour


## True while the player is inside the house (sanity only drains in there).
func is_in_house() -> bool:
	var game := Game.current
	return game == null or game.house.is_inside(global_position)


## Gives sanity back, up to the maximum - for medicine and the like.
func restore_sanity(amount: float) -> void:
	if is_dead:
		return
	sanity = minf(max_sanity, sanity + amount)


## Takes away sanity (it never goes below 0). Hitting 0 emits sanity_depleted.
func lose_sanity(amount: float) -> void:
	if sanity <= 0.0:
		return
	sanity = maxf(0.0, sanity - amount)
	if sanity <= 0.0:
		sanity_depleted.emit()


## Where the player is aiming (world space), for things thrown at a spot
## (holy water): the mouse pointer - or on a controller, a point the right
## stick moves around her (see _pad_aim).
func aim_point() -> Vector2:
	if Controls.using_gamepad:
		return global_position + _pad_aim
	return get_global_mouse_position()


func _update_pad_aim(delta: float) -> void:
	var stick := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
	if stick != Vector2.ZERO and not in_menu:
		if not _pad_aim_moved:
			_pad_aim = facing * PAD_AIM_DEFAULT
			_pad_aim_moved = true
		_pad_aim = (_pad_aim + stick * PAD_AIM_SPEED * delta).limit_length(PAD_AIM_RANGE)
	elif not _pad_aim_moved:
		_pad_aim = facing * PAD_AIM_DEFAULT


## Turns to look at `point` (world space) - up, down, left or right,
## whichever is closest. Works while frozen (e.g. in the ritual).
func face_toward(point: Vector2) -> void:
	var to := point - global_position
	if to != Vector2.ZERO:
		facing = to.normalized()


## Called by windows like the journal when they open and close.
func set_in_menu(value: bool) -> void:
	in_menu = value
	# A held Q or right click doesn't act after the menu.
	_place_highlight.aiming = false
	_place_highlight.mouse_aiming = false
	if not value:
		_use_blocked_until_release = true


func select_slot(slot: int) -> void:
	if slot == selected_slot:
		return
	_set_using_item(false)
	selected_slot = slot
	_pad_aim_moved = false  # the controller aim point starts ahead again
	inventory.changed.emit()
	Sfx.play("ui/select_slot")


## Picks up an item that's on the floor (its world node frees itself).
## Returns false if there's no room.
func pick_up(item: ItemInstance) -> bool:
	if not inventory.has_room_for(item):
		return false
	# Into the selected slot if it's free, else the first free one.
	inventory.add_item(item, selected_slot)
	item.on_picked_up(self)
	Sfx.play("tools/pick_up")
	return true


## The tile next to the one we're standing on, the way we face (up, down,
## left or right) - where Q places the selected item.
func place_target() -> Vector2i:
	var dir := Vector2i(signi(roundi(facing.x)), 0) if absf(facing.x) > absf(facing.y) \
		else Vector2i(0, 1 if facing.y > 0.0 else -1)
	return standing_cell() + dir


## Where the selected item would be placed (see House.get_place_spot): the
## tile in front of us, on a table there only if the item may go on one.
func place_spot() -> Dictionary:
	var on_surfaces := selected_item != null and selected_item.data.can_place_on_surfaces
	return _place_spot_at(place_target(), on_surfaces)


## House.get_place_spot for `cell`, but not ok if the selected item refuses
## that spot (ItemInstance.can_place_at - e.g. a jar outside the house).
func _place_spot_at(cell: Vector2i, on_surfaces: bool) -> Dictionary:
	var spot := Game.current.house.get_place_spot(cell, on_surfaces)
	if spot.ok and selected_item and not selected_item.can_place_at(spot):
		spot.ok = false
	return spot


## True if the selected item can be put down (not empty, and not an item
## like the journal that never leaves your hands - ItemData.can_place).
func can_place_selected() -> bool:
	return selected_item != null and selected_item.data.can_place


## Places the selected item (one of a stack) on the tile in front of us -
## on the floor, or on a table there. Does nothing if that tile is blocked.
func place_selected() -> void:
	if selected_item == null:
		return
	if not can_place_selected():
		_place_highlight.flash_blocked()  # (the journal can't be put down)
		return
	var spot := place_spot()
	if not spot.ok:
		_place_highlight.flash_blocked()
		return
	_place_at(spot)


## Puts one of the selected item down at `spot` (from House.get_place_spot,
## and ok).
func _place_at(spot: Dictionary) -> void:
	_set_using_item(false)
	var item := inventory.remove_from_slot(selected_slot, 1)
	item.placed_facing = facing
	var node := ItemPickup.place(item, Game.current.world, spot)
	Sfx.play("tools/set_down", node.global_position)


# --- Mouse ----------------------------------------------------------------------

## The tile under the middle of our feet (the collision shape), not the very
## bottom edge of the sprite.
func standing_cell() -> Vector2i:
	return Game.current.house.tile_at(global_position + _feet.position)


## True if `cell` is our own tile or one of the 8 around it - the tiles we
## can place on or pick up from.
func is_next_to(cell: Vector2i) -> bool:
	var me := standing_cell()
	return absi(cell.x - me.x) <= 1 and absi(cell.y - me.y) <= 1


## Tools placed on a tile next to us (see is_next_to), each as
## [world node, its tile].
func _placed_tools_near() -> Array:
	var found := []
	for node in get_tree().get_nodes_in_group(House.PLACED_GROUP):
		if node.is_queued_for_deletion() or not ("item" in node) or node.item == null:
			continue  # (snapped decor like book stacks is in the group too)
		var cell: Variant = node.get_meta("place_tile", null)
		if cell != null and is_next_to(cell):
			found.append([node, cell])
	return found


## The house object a left click at `point` (world space) would use instead
## of the held tool: something the player can switch, like a sink, tub or
## book stack, whose art (or tile, for decor) is under `point` - near or far
## (left_click checks the reach). The front-most one if several overlap. Null
## if none. Unlit fires (left click with the lighter lights them), breakables
## (only the ghost touches those) and placed tools (right click picks those up)
## don't count - see _is_house_object.
func house_object_at(point: Vector2) -> GhostInteractable:
	var best: GhostInteractable = null
	for thing: GhostInteractable in get_tree().get_nodes_in_group("ghost_interactables"):
		if not _is_house_object(thing) or not thing.is_clicked_at(point):
			continue
		if best == null or thing.global_position.y > best.global_position.y:
			best = thing
	if best and _covered_at(best, point):
		return null  # the click lands on what's drawn in front of it
	return best


## True if something drawn in front of `thing` (furniture like a table, or
## decor the player can't use, like a lit candle) has a pixel at `point` -
## so a click there is on that, not on `thing` behind it.
func _covered_at(thing: Node2D, point: Vector2) -> bool:
	var front_of := thing.global_position.y
	for prop: Prop in Game.current.house.find_children("*", "Prop", true, false):
		if prop.flat or prop.art == null or prop.get_parent() is Switchable:
			continue  # rugs (under everything); a Switchable's own art (below)
		if prop.global_position.y > front_of and prop.is_art_at(point):
			return true
	for other in get_tree().get_nodes_in_group("ghost_interactables"):
		if other == thing or not other is Switchable or other._art_node == null:
			continue
		if other.global_position.y > front_of and other._art_node.is_art_at(point):
			return true
	return false


## Left click at `point`: uses the house object there, if any (see
## house_object_at) and it's within reach (can_reach). Things outside the
## house the player can click (group "player_clickables", like the trailer's
## CraftTable) work the same way. Returns true if the
## click was on a house object - then the held tool isn't used for this
## click, even if the object was too far away to use.
func left_click(point: Vector2) -> bool:
	if is_dead or in_menu:
		return false
	for clickable in get_tree().get_nodes_in_group("player_clickables"):
		if clickable.is_clicked_at(point):
			if feet_rect().grow(USE_REACH).intersects(clickable.get_reach_area(), true):
				clickable.player_interact(self)
			return true  # (too far away: nothing happens)
	var thing := house_object_at(point)
	if thing == null:
		return false
	if not can_reach(thing):
		# Too far away: nothing happens (the held tool isn't used either) -
		# except holy water, which is thrown at a spot, so a far-off sink
		# under the mouse shouldn't stop the throw.
		return not (selected_item is HolyWaterItem)
	thing.player_interact(self)
	return true


## What a right click at `point` (world space) would do. Only our own tile
## or the 8 around it count. In order:
##   kind "pick_up" - a tool we placed is there: its tile, its outline or
##                    its picture (node = its world node)
##   kind "place"   - we're holding something, and the mouse is on a table's
##                    picture (its top - see _furniture_target) or on a tile
##                    next to us (spot = from House.get_place_spot; spot.ok
##                    is false if the item can't go there)
##   kind "blocked" - a tile too far away, or the one we're standing on
##                    while holding something
## A table's picture wins over the floor behind it. Other furniture and decor
## are ignored: clicking on their picture is clicking on the floor tile under
## the mouse.
##   kind "none"    - nothing to do
## `rect` is the area to highlight.
func right_click_target(point: Vector2) -> Dictionary:
	var house := Game.current.house
	var me := standing_cell()

	# A placed tool (on the floor, or raised up on a table): its tile, the
	# outline shown when it was placed (up on the table top for a table), or
	# its picture.
	for found in _placed_tools_near():
		var node: Node2D = found[0]
		var rect := house.tile_rect(found[1])
		var outline: Rect2 = node.get_meta("place_rect", rect)
		var on_art: bool = node.has_method("get_art_rect") and node.get_art_rect().has_point(point)
		if rect.has_point(point) or outline.has_point(point) or on_art:
			return {kind = &"pick_up", node = node, rect = outline}

	var placeable := can_place_selected()
	# On a table's (or other surface's) picture: the click is on its top,
	# never the floor hidden behind it. Other furniture and decor don't
	# count - clicks go straight through them to the floor tile underneath.
	if placeable:
		var surface := surface_at(point)
		if surface:
			return _furniture_target(surface, point)

	# An empty tile next to us to put the held item on.
	if placeable:
		var on_surfaces := selected_item.data.can_place_on_surfaces
		var blocked := {}
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dy == 0:
					continue
				var spot := _place_spot_at(me + Vector2i(dx, dy), on_surfaces)
				if (spot.rect as Rect2).has_point(point):
					if spot.ok:
						return {kind = &"place", spot = spot, rect = spot.rect}
					blocked = spot
		if not blocked.is_empty():
			return {kind = &"place", spot = blocked, rect = blocked.rect}
	# Holding something that can be put down: our own tile (we're in the
	# way) or too far - red. Empty-handed (or holding the journal), only
	# placed tools to pick up get an outline.
	if placeable:
		var cell := house.tile_at(point)
		return {kind = &"blocked", rect = house.tile_rect(cell)}
	return {kind = &"none"}


## The front-most table, desk or other surface (Prop.surface) whose picture
## has a pixel at `point`, or null. Other furniture is ignored, even when
## it's drawn in front.
func surface_at(point: Vector2) -> Prop:
	var best: Prop = null
	for prop: Prop in Game.current.house.find_children("*", "Prop", true, false):
		if not prop.surface or prop.flat or prop.art == null or not prop.is_visible_in_tree():
			continue
		if (best == null or prop.global_position.y > best.global_position.y) and prop.is_art_at(point):
			best = prop
	return best


## Right click on a table's (`furniture`, a Prop with a surface) picture at
## `point`, holding a placeable item: it goes on the tile of its top under
## the mouse - the column under the mouse, and the row whose table top
## (lifted surface_height px) is under it, or the back row if the mouse is
## up on the art above the top.
func _furniture_target(furniture: Prop, point: Vector2) -> Dictionary:
	var house := Game.current.house
	# Its top's tiles are the ones whose middle is on it (furniture that's off
	# the grid by half a tile only takes items on some of the tiles it
	# touches); take the one nearest the mouse.
	var fp := furniture.get_footprint()
	var under := house.tile_at(point + Vector2(0, furniture.surface_height))
	var first := house.tile_at(fp.position + Vector2(1, 1))
	var last := house.tile_at(fp.end - Vector2(1, 1))
	var cell := Vector2i.MAX
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			var c := Vector2i(x, y)
			if fp.has_point(house.tile_rect(c).get_center()) \
					and (cell == Vector2i.MAX or Vector2(c - under).length() < Vector2(cell - under).length()):
				cell = c
	if cell == Vector2i.MAX:
		return {kind = &"blocked", rect = house.tile_rect(house.tile_at(point))}
	var spot := _place_spot_at(cell, selected_item.data.can_place_on_surfaces)
	var top := house.tile_rect(cell)
	spot.rect = Rect2(top.position - Vector2(0, furniture.surface_height), top.size)
	if not is_next_to(cell) or cell == standing_cell():
		spot.ok = false  # too far away
	return {kind = &"place", spot = spot, rect = spot.rect}


## Right click at `point`: picks up a placed tool or puts the held item
## down - see right_click_target. Whatever we're holding stays selected.
func right_click(point: Vector2) -> void:
	if is_dead or in_menu:
		return
	var target := right_click_target(point)
	match target.kind:
		&"pick_up":
			var node: Node2D = target.node
			if not inventory.has_room_for(node.item):
				_place_highlight.flash_blocked(target.rect)
				return
			node.player_interact(self)
		&"place":
			if target.spot.ok:
				_place_at(target.spot)
			else:
				_place_highlight.flash_blocked(target.rect)
		&"blocked":
			_place_highlight.flash_blocked(target.rect)


## Uses the selected item while the use button is held, and keeps every
## carried item ticking (sensors keep measuring in your pocket).
func _update_item_use(delta: float) -> void:
	var pressed := Input.is_action_pressed("use_tool")
	if not pressed:
		_use_blocked_until_release = false
	# An always_on item (thermometer, EMF reader, UV light) is in use the
	# whole time it's in hand; anything else while the use button is held.
	var held := selected_item
	var want := held != null and not is_dead and not in_menu \
		and (held.always_on or (pressed and not _use_blocked_until_release))
	_set_using_item(want)
	if not is_dead:
		for item in inventory.items():
			item.process_always(delta)
	if is_using_item and selected_item:
		selected_item.process_use(delta)


func _set_using_item(value: bool) -> void:
	if value == is_using_item:
		return
	is_using_item = value
	var item := selected_item
	if item:
		if value:
			item.start_use()
		else:
			item.stop_use()
	queue_redraw()


## Her feet (her collision box), in global coordinates.
func feet_rect() -> Rect2:
	var size: Vector2 = (_feet.shape as RectangleShape2D).size
	return Rect2(_feet.global_position - size / 2.0, size)


## True if `thing` (a house object) is close enough to use: within USE_REACH
## px of the edge of her feet - its footprint, or the tile it sits on if
## it's decor up on a table (see GhostInteractable.get_reach_area).
func can_reach(thing: GhostInteractable) -> bool:
	return feet_rect().grow(USE_REACH).intersects(thing.get_reach_area(), true)


## What E / Space (A on a controller) uses: the closest of
##   - a house object she can use (a sink, a book stack...) within reach
##     (can_reach), or a "player_clickables" thing (the trailer's craft table)
##   - a placed tool on her tile or the 8 around it, to pick up - the same
##     tools right click can pick up
## Null if there's nothing.
func _interact_target() -> Node2D:
	if is_dead or in_menu:
		return null
	# [node, the area to measure to]
	var candidates: Array = []
	for thing: GhostInteractable in get_tree().get_nodes_in_group("ghost_interactables"):
		if _is_house_object(thing) and can_reach(thing):
			candidates.append([thing, thing.get_reach_area()])
	for clickable in get_tree().get_nodes_in_group("player_clickables"):
		if feet_rect().grow(USE_REACH).intersects(clickable.get_reach_area(), true):
			candidates.append([clickable, clickable.get_reach_area()])
	var house := Game.current.house
	for found in _placed_tools_near():
		candidates.append([found[0], house.tile_rect(found[1])])
	var feet := feet_rect().get_center()
	var best: Node2D = null
	var best_dist := INF
	for c in candidates:
		var area: Rect2 = c[1]
		var d := feet.distance_to(feet.clamp(area.position, area.end))
		if d < best_dist:
			best_dist = d
			best = c[0]
	return best


## True for a house object the player can use (click or E): not an unlit
## fire (the lighter lights those), a breakable (only the ghost touches
## those) or a placed tool (those get picked up instead). A lit fire always
## counts, even without player_can_use: she can put it out by hand.
func _is_house_object(thing: GhostInteractable) -> bool:
	if thing.is_queued_for_deletion():
		return false
	if thing is Switchable and (thing as Switchable).is_lit_type():
		return (thing as Switchable).player_can_switch()
	if not thing.player_can_use:
		return false
	if "item" in thing and thing.item != null:
		return false
	return not (thing is Switchable and not thing.player_can_switch())


# --- Art ------------------------------------------------------------------------

## Plays walk_down / walk_up / walk_side for the way the player faces (the
## side art faces left, so it's mirrored for facing right). While the
## selected item has a held_sheet it plays hold_down / hold_up / hold_side
## instead, with that item drawn on top. Standing still holds the first frame.
func _update_animation(moving: bool) -> void:
	if is_lighting:
		return  # the lighting motion plays to the end (see light_motion)
	var prefix := "hold_" if _held_sheet() else "walk_"
	var anim: StringName
	if absf(facing.x) > absf(facing.y):
		anim = StringName(prefix + "side")
		sprite.flip_h = facing.x > 0.0
	else:
		anim = StringName(prefix + ("down" if facing.y > 0.0 else "up"))
		sprite.flip_h = false
	held_item.flip_h = sprite.flip_h
	if not sprite.sprite_frames.has_animation(anim):
		return
	if moving:
		if sprite.animation != anim or not sprite.is_playing():
			# Keep the step the legs are on when picking up/putting away an item.
			var frame := sprite.frame
			var progress := sprite.frame_progress
			sprite.play(anim)
			sprite.set_frame_and_progress(frame, progress)
	else:
		sprite.animation = anim
		sprite.stop()
		sprite.frame = 0


## The selected item's held_sheet, or null if it has none (or the slot is empty).
func _held_sheet() -> Texture2D:
	var item := selected_item
	return item.data.held_sheet if item else null


## Called when the selected item changes: shows the new one in hand (or none).
func _update_held_item() -> void:
	held_item.texture = _held_sheet()
	_update_animation(sprite.is_playing())
	_sync_held_item()


## Shows the held item's frame that matches the player's current frame. Its
## sheet has a row per hold animation, in HELD_ROWS order.
func _sync_held_item() -> void:
	var row := HELD_ROWS.find(sprite.animation)
	held_item.visible = held_item.texture != null and row != -1
	if held_item.visible:
		held_item.frame = row * held_item.hframes + sprite.frame


## Shadow on the floor under the player (the sprite draws on top).
func _draw() -> void:
	draw_set_transform(Vector2(0, 0), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 6.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO)


## A footstep when the walk animation reaches a frame where a foot lands.
func _play_footstep() -> void:
	if not sprite.is_playing() or is_dead or is_lighting:
		return
	if footstep_frames.has(sprite.frame):
		Sfx.play("player/footstep", null, footstep_volume_db)


# --- Stepping back from the ritual -------------------------------------------

## Emitted when step_back_from has finished moving her.
signal stepped_back
## How far she still has to go backing away (zero when she isn't).
var _step_back_left := Vector2.ZERO
## What she keeps facing while she backs away.
var _step_back_look := Vector2.ZERO


## Backs her away from `point` (the lit jar), facing it all the way, by
## up to ritual_step_back_distance. Await it: it returns once she's there.
## She tries straight away from it first, then the two diagonals away, then
## the two sides, and takes the first way with full room - or, if none has,
## whichever goes furthest. With no room at all she doesn't move.
func step_back_from(point: Vector2) -> void:
	face_toward(point)
	_step_back_left = _step_back_motion(point)
	_step_back_look = point
	if _step_back_left.length() < MIN_STEP_BACK:
		_step_back_left = Vector2.ZERO
		_update_animation(false)
		return
	await stepped_back


## Shorter than this (px) isn't worth walking: she stays put.
const MIN_STEP_BACK := 2.0


## The move step_back_from makes (see there), checked against walls and
## furniture without moving her.
func _step_back_motion(point: Vector2) -> Vector2:
	var away := global_position - point
	away = away.normalized() if away.length() > 0.5 else -facing.normalized()
	var best := Vector2.ZERO
	for angle in [0.0, -45.0, 45.0, -90.0, 90.0]:
		var motion: Vector2 = away.rotated(deg_to_rad(angle)) * ritual_step_back_distance
		var hit := move_and_collide(motion, true)
		var travel := hit.get_travel() if hit else motion
		if hit == null:
			return motion
		if travel.length() > best.length():
			best = travel
	return best


## One physics frame of backing away (see step_back_from).
func _update_step_back(delta: float) -> void:
	var step := _step_back_left.limit_length(ritual_step_back_speed * delta)
	var hit := move_and_collide(step)
	_step_back_left -= hit.get_travel() if hit else step
	face_toward(_step_back_look)
	if hit or _step_back_left.length() < 0.01:
		_step_back_left = Vector2.ZERO
		_update_animation(false)
		stepped_back.emit()
	else:
		_update_animation(true)


# --- The lighting motion ---------------------------------------------------------

## Her lighting motion, drawn with the lighter in her hand: a row each in
## LIGHT_SHEET (down, up, side - the side faces left and is mirrored for
## right), 16x32 frames, as many as the sheet is wide. The held-item overlay
## hides while it plays (it has no rows for these).
const LIGHT_SHEET := preload("res://art/player_light.png")
const LIGHT_ROWS: Array[StringName] = [&"light_down", &"light_up", &"light_side"]

## Emitted when the lighting motion has finished (see light_motion).
signal light_motion_done
## True while she plays the lighting motion: she can't move till it ends.
var is_lighting := false
## Called on light_catch_frame (then cleared).
var _on_light_catch := Callable()


## Plays her lighting motion toward `point` (she turns to face it), calling
## `on_catch` on light_catch_frame - when the flame touches. Await it: it
## returns when the motion ends and she's back to standing.
func light_motion(point: Vector2, on_catch: Callable) -> void:
	face_toward(point)
	is_lighting = true
	_on_light_catch = on_catch
	var anim: StringName
	if absf(facing.x) > absf(facing.y):
		anim = &"light_side"
		sprite.flip_h = facing.x > 0.0
	else:
		anim = &"light_down" if facing.y > 0.0 else &"light_up"
		sprite.flip_h = false
	sprite.play(anim)
	sprite.frame = 0
	_check_light_catch()
	await light_motion_done


## Adds the light_ animations (see LIGHT_SHEET) to her sprite's frames.
func _add_light_animations() -> void:
	var frames := sprite.sprite_frames
	var count := int(LIGHT_SHEET.get_width() / 16)
	for row in LIGHT_ROWS.size():
		var anim := LIGHT_ROWS[row]
		if frames.has_animation(anim):
			frames.remove_animation(anim)
		frames.add_animation(anim)
		frames.set_animation_loop(anim, false)
		frames.set_animation_speed(anim, 1.0 / light_frame_time)
		for i in count:
			var frame := AtlasTexture.new()
			frame.atlas = LIGHT_SHEET
			frame.region = Rect2(i * 16, row * 32, 16, 32)
			frames.add_frame(anim, frame)


func _check_light_catch() -> void:
	if is_lighting and sprite.frame == light_catch_frame and _on_light_catch.is_valid():
		var catch := _on_light_catch
		_on_light_catch = Callable()
		catch.call()


## The motion has ended. (If light_catch_frame is past its last frame, the
## fire catches now.)
func _on_sprite_animation_finished() -> void:
	if not is_lighting:
		return
	if _on_light_catch.is_valid():
		_on_light_catch.call()
	_end_light_motion()


func _end_light_motion() -> void:
	is_lighting = false
	_on_light_catch = Callable()
	if not is_dead:
		_update_animation(false)
	light_motion_done.emit()
