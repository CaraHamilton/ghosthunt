class_name Game
extends Node2D
## Main game loop: places the house's ghost, reacts to its hunts, tracks
## survival time and ends the job (caught, the ghost sealed, or sunrise)
## with a drive home. It also keeps the time of day going (see DayClock) and
## lights the world to match.
##
## Two kinds of scene run this script:
##   home (scenes/home.tscn, Is Home ticked) - the player's trailer on her
##       home plot, where the game starts. Safe: no ghost, no sanity bar.
##       The trailer's driver seat opens the job list (see JobMenu),
##       which only takes jobs from dusk; picking a job saves the
##       toolbar and drives there (see start_job and LoadingScreen).
##   a job (scenes/main.tscn - the tutorial house) - the ghost hunt, which
##       starts in the trailer in the yard with the toolbar from home. When
##       it ends - caught, the ghost sealed in its jar, or the sun coming
##       up - she drives home by herself (see _end_job). A caught ghost
##       gets a home on her plot first (see settle_ghost).

const GhostScene := preload("res://scenes/ghost.tscn")
## Items the player starts with, by id (see res://items/). Stackable ones
## (holy water) start as a full stack.
const STARTING_ITEMS: Array[StringName] = [&"lighter", &"thermometer", &"emf_reader", &"doll", &"uv_light", &"incense", &"holy_water"]
## Items topped up to a full stack every time she comes home from a job, even
## if she used them all.
const REFILLED_ITEMS: Array[StringName] = [&"holy_water"]

## The running game, so items can find the house, ghost, etc.
static var current: Game
## The home scene (see Is Home): where the game starts, and where a job
## ends up (see _end_job).
const HOME_SCENE := "res://scenes/home.tscn"
## Her home plot, shown at the end of a job to choose a caught ghost's home.
const HOME_PLOT_SCENE := "res://scenes/outside/home_plot.tscn"
## Where the plot is put on a job while choosing: far from the house and yard.
const HOME_VIEW_SPOT := Vector2(0, 8000)
## How the plot is lit while choosing (white = full daylight), so the homes
## are easy to see at night.
const HOME_VIEW_LIGHT := Color(0.85, 0.85, 0.95)
## How long (s) "There is no home for this ..." shows before the job ends,
## when every ghost home is full.
const NO_HOME_WAIT := 3.0
## At least this much space (px) between the ghost homes' rooms, as each
## area draws darkness 400 px around itself.
const ROOM_GAP := 480.0
## How long (s) EMF from something the ghost did lasts (see EMFSource).
const EMF_DURATION := 60.0
## The ritual: how long (seconds) the player waits, standing still, after
## Yes to "Light the ... Candle?" before she lights it. Everything after
## (the lighting motion, the cutscene) starts this much later.
const RITUAL_LIGHT_DELAY := 0.5
## How long (s) the game lingers after a job ends - the player caught, or
## the ghost sealed in its jar - before fading to the drive home.
const END_WAIT := 2.0
## The ritual: how long (seconds) the ghost takes to fade out, where it
## stops, after the player says Yes (if it was showing - in a hunt, say).
const RITUAL_GHOST_FADE_OUT := 1.0
## Debug: true shows the exact sanity percentage on the sanity bar (players
## normally have to estimate it from the bar).
const DEBUG_SHOW_SANITY_NUMBER := false
## The areas where set-down items stay put for good, by their scene (the name
## is what they're saved under - see SavedItems). The trailer is the same one
## at home and on every job, so its items ride along. Anywhere else (a
## house), her things are collected on the drive home.
const KEEPS_ITEMS := {
	"res://scenes/outside/home_plot.tscn": "home_plot",
	"res://scenes/outside/trailer.tscn": "trailer",
}
## The size of the glove box to start with: 3 rows in its window. It grows a row
## at a time if it ever fills up, so nothing is lost.
const GLOVE_BOX_SLOTS := 27
## What's in the glove box on the trailer's dashboard (see GloveBox): the
## items that didn't fit in the toolbar at the end of a job. Kept from
## scene to scene, so it's the same glove box at home and on a job, and
## saved with the toolbar (see SavedItems).
static var glove_box := Inventory.new(GLOVE_BOX_SLOTS)

## Tick for the home scene: safe, no ghost, no sanity bar, and the driver
## seat's job list works. Untick for a job (a haunted house).
@export var is_home := false

@export_group("Debug")
# (Also handy for testing: Player -> Sanity -> Start Sanity.)
## Debug: draw the ghost faintly while it's invisible.
@export var debug_show_ghost := false
## Debug: start the game with sanity right at the point where the ghost is
## allowed to hunt (its hunt_sanity_threshold), to test hunts without waiting.
@export var debug_start_at_hunt_threshold := false
## Debug: delete everything the game has saved (pet ghosts, and anything
## saved later on) each time you press Play, to start like a new player. It
## happens once, at the start: what's saved while playing lasts until the
## next Play. Only the scene the game starts in counts (normally Home). Does
## nothing in an exported release build.
@export var debug_clean_save := false
@export_group("")

@export_group("Sound")
## Untick to turn the background song/ambience off.
@export var play_background_ambience := true
## Background song or ambience, looped the whole game. Empty uses
## res://audio/ambience/background (.ogg, .mp3 or .wav), if there is one.
@export var background_ambience: AudioStream
## How loud it is (dB; 0 = as exported, -6 = about half, -12 = about a quarter).
@export var background_volume_db := -10.0

@export_group("Clock")
## The dial frame a new game starts on (0 = pointer straight up, counting
## clockwise, 0-23; 14 = nightfall). Only used when the game first starts:
## after that the time carries on from scene to scene. (The rest of the
## clock's numbers are at the top of day_clock.gd.)
@export_range(0, 23) var clock_start_frame := 0
@export_group("")

@onready var house: House = $House
@onready var world: Node2D = $World
@onready var player: Player = $World/Player
@onready var darkness: CanvasModulate = $Darkness
@onready var temperatures: RoomTemperatures = $RoomTemperatures
@onready var toolbar: Control = $HUD/Toolbar
@onready var journal_panel: JournalPanel = $HUD/JournalPanel
@onready var thermometer_overlay: ToolOverlay = $HUD/ThermometerOverlay
@onready var emf_overlay: ToolOverlay = $HUD/EmfOverlay
@onready var game_over_panel: Control = $HUD/GameOver
@onready var game_over_stats: Label = $HUD/GameOver/Box/Stats
@onready var game_over_title: Label = $HUD/GameOver/Box/Title
@onready var sanity_bar: ProgressBar = $HUD/SanityBar
@onready var hurt_flash: ColorRect = $HUD/HurtFlash
@onready var sanity_text: Label = $HUD/SanityBar/SanityText

var survived_time := 0.0
var hunts := 0
var is_game_over := false
var times_caught := 0
## The ghost haunting the house. It exists for the whole game.
var ghost: Ghost
## The type of ghost haunting the house this game. The player's goal is to
## work this out from how the ghost behaves.
var ghost_type: GhostBehavior.Type
## What the EMF reader can pick up right now (see EMFSource).
var emf_sources: Array[EMFSource] = []

## How long (s) the screen takes to fade out (and back in) going through a
## door.
const DOOR_FADE_TIME := 0.3
## Doors do nothing for this long (s) after the game starts - the player may
## start standing on one.
const DOOR_START_GRACE := 0.5

## The ritual's cutscene: its animations decide what happens when (see
## RitualCutscene).
const RITUAL_CUTSCENE := preload("res://scenes/ritual_cutscene.tscn")
## The craft table's candle window (see CraftTable), built in _ready.
var craft_menu: CraftMenu
## The yes/no question window ("Light the ... Candle?" - see ask_to_burn), built
## in _ready.
var confirm_menu: ConfirmMenu
## The driver seat's job list (see JobMenu), built in _ready.
var job_menu: JobMenu
## The glove box's window (see GloveBoxMenu), built in _ready.
var glove_box_menu: GloveBoxMenu
## True from starting the ritual on (it can only happen once).
var ritual_started := false
## True while a ritual outside the ghost's favourite room is fizzling out.
var ritual_fizzling := false
## The ghost type the ritual's candle was for.
var _ritual_guess := GhostBehavior.Type.BANSHEE
## True while the player decides about the caught ghost: whether to keep it
## (ask_to_keep_ghost), then where it lives (settle_ghost). The clock and
## everything else in _process waits.
var choosing_home := false
var _cutscene: RitualCutscene

var _fade: ColorRect
var _traveling := false
## True once the player is on her way to another scene (a job, or home).
var _leaving := false
## The message at the bottom of the screen (see _show_message).
var _message_label: Label
var _message_tween: Tween
## The Darkness colour indoors at night (from the scene); outdoor areas have
## their own.
var _inside_darkness := Color.BLACK
## Where the player is now (see _enter_current_area): indoors or not, and
## that place's night darkness. The Darkness colour fades between this and
## daylight as the day goes by (_update_daylight).
var _area_indoor := true
var _area_night := Color.BLACK


## Something the ghost did now gives off EMF: `at` is the object (a Node2D,
## followed if it moves) or a spot (Vector2). The level is rolled from
## `min_level`-`max_level`, or 5 with `chance_5` for ghosts that show EMF 5.
func add_emf_source(at: Variant, min_level: int, max_level: int, chance_5: float) -> EMFSource:
	var source := EMFSource.new()
	source.level = EMFSource.roll_level(min_level, max_level, chance_5, ghost.behavior if ghost else null)
	if at is Node2D:
		source.node = at
		# A fresh touch replaces the object's old EMF.
		emf_sources = emf_sources.filter(func(s: EMFSource) -> bool: return s.node != at)
	else:
		source.position = at
	source.created = game_time()
	source.duration = EMF_DURATION
	emf_sources.append(source)
	if OS.is_debug_build():
		print("[debug] EMF %d at %s" % [source.level, at.name if at is Node2D else str(at)])
	return source


## The strongest EMF within `reach` px of `point` right now (0 if none) - what
## an EMF reader there shows (see EMFReader).
func emf_level_at(point: Vector2, reach: float) -> int:
	var best := 0
	for source in emf_sources:
		if source.reaches(point, reach):
			best = maxi(best, source.level)
	return best


## Seconds of game time (stops while paused, follows Engine.time_scale).
static func game_time() -> float:
	return Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)


## (Runs before anything in the scene is ready, so nothing reads an old save.)
func _enter_tree() -> void:
	SaveFiles.start_run(debug_clean_save)


func _ready() -> void:
	current = self
	Controls.add_menu_buttons()
	randomize()
	# Always on in the game. (Hide the Darkness and HUD nodes in the editor
	# while painting the map - they cover/darken the editor view too.)
	darkness.visible = true
	$HUD.visible = true
	player.global_position = _player_start()
	_inside_darkness = darkness.color
	_build_fade()
	_build_ghost_rooms()
	craft_menu = CraftMenu.new()
	$HUD.add_child(craft_menu)
	$HUD.move_child(craft_menu, game_over_panel.get_index())  # under the end screen
	confirm_menu = ConfirmMenu.new()
	$HUD.add_child(confirm_menu)
	$HUD.move_child(confirm_menu, game_over_panel.get_index())
	job_menu = JobMenu.new()
	$HUD.add_child(job_menu)
	$HUD.move_child(job_menu, game_over_panel.get_index())
	glove_box_menu = GloveBoxMenu.new()
	$HUD.add_child(glove_box_menu)
	$HUD.move_child(glove_box_menu, game_over_panel.get_index())
	var time_dial := TimeDial.new()
	$HUD.add_child(time_dial)
	$HUD.move_child(time_dial, craft_menu.get_index())  # under the menus
	_enter_current_area()
	var furniture: Array[Rect2] = []
	for obstacle in get_tree().get_nodes_in_group("nav_obstacles"):
		furniture.append(obstacle.get_footprint())
	house.build_navigation(furniture)
	game_over_panel.visible = false
	_start_background_ambience()
	if is_home:
		sanity_bar.visible = false  # nothing to fear at home
	else:
		_spawn_ghost()
		if debug_start_at_hunt_threshold:
			# Just under the line where this ghost (type included) may start hunting.
			var threshold := ghost.behavior.get_hunt_sanity_threshold(ghost.hunt_sanity_threshold)
			player.sanity = player.max_sanity * threshold - 0.01
		temperatures.setup(house, ghost)
	_give_starting_items()
	toolbar.player = player
	thermometer_overlay.player = player
	emf_overlay.player = player


## Notes whether the player is on a controller or mouse and keyboard (see
## Controls) - every event, before anything uses it.
func _input(event: InputEvent) -> void:
	Controls.note(event)


## F11 switches between fullscreen and a window.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		var fullscreen := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(
			DisplayServer.WINDOW_MODE_WINDOWED if fullscreen else DisplayServer.WINDOW_MODE_FULLSCREEN)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if is_game_over or choosing_home:
		return
	# (A ritual under way at sunrise plays out: it ends the job itself.)
	if DayClock.advance(delta) and not is_home and not ritual_started:
		_end_job("The sun came up and the ghost faded away.")
	_update_daylight()
	survived_time += delta
	# Faded EMF (and EMF from objects that are gone) stops showing.
	var now := game_time()
	emf_sources = emf_sources.filter(func(s: EMFSource) -> bool: return s.is_active(now))
	_update_sanity_bar()
	_update_door_locks()


## Stops the camera scrolling far past the edges of `bounds` (the house, or
## the outdoor area the player is in).
func _fit_camera_to(bounds: Rect2) -> void:
	var camera := player.get_node("Camera2D") as Camera2D
	var area := bounds.grow(24.0)
	camera.limit_left = floori(area.position.x)
	camera.limit_top = floori(area.position.y)
	camera.limit_right = ceili(area.end.x)
	camera.limit_bottom = ceili(area.end.y)


## Places the ghost somewhere in its favourite room at the start of the game.
func _spawn_ghost() -> void:
	ghost_type = GhostBehavior.random_type()
	ghost = GhostScene.instantiate() as Ghost
	ghost.player = player
	ghost.house = house
	ghost.set_type(ghost_type)
	ghost.favorite_room = house.get_room_names().pick_random()
	ghost.debug_reveal = debug_show_ghost
	# Don't start the ghost right on top of the player.
	var start := house.random_point_in_room(ghost.favorite_room)
	for i in 20:
		if start.distance_to(player.global_position) > 48.0:
			break
		start = house.random_point_in_room(ghost.favorite_room)
	ghost.global_position = start
	ghost.hunt_started.connect(_on_ghost_hunt_started)
	ghost.caught_player.connect(_on_ghost_caught_player)
	ghost.interacted.connect(_on_ghost_interacted)
	world.add_child(ghost)
	if OS.is_debug_build():
		print("[debug] This house is haunted by a %s whose favourite room is the %s" % [
			GhostBehavior.type_name(ghost_type), ghost.favorite_room.to_lower()])


func _on_ghost_hunt_started() -> void:
	hunts += 1


## Locks the house's doors while the ghost hunts, and unlocks them after. If
## the player is still standing on one when it unlocks, out they go.
func _update_door_locks() -> void:
	for door: Door in get_tree().get_nodes_in_group("doors"):
		var lock := is_door_locked(door)
		if lock == door.locked:
			continue
		door.locked = lock
		if not lock and door.overlaps_body(player):
			go_through(door)


func _on_ghost_interacted(item: GhostInteractable) -> void:
	if OS.is_debug_build():
		print("[debug] The ghost %s" % item.describe_last_interaction())


## Being caught by the ghost is game over. (Running out of sanity isn't -
## it just keeps the ghost hunting.)
func _on_ghost_caught_player() -> void:
	if is_game_over:
		return
	times_caught += 1
	_flash_hurt()
	ghost.set_physics_process(false)
	player.die()
	if is_instance_valid(_cutscene) and ghost.state != Ghost.State.RITUAL:
		# Caught mid-hunt before the ritual could pull the ghost in.
		_cutscene.animation_player.pause()
	if ghost.state == Ghost.State.RITUAL:
		_end_job("The ritual failed: that wasn't a %s - it was a %s." % [
			GhostBehavior.type_name(_ritual_guess), GhostBehavior.type_name(ghost_type)])
	else:
		_end_job("The ghost got you after %d seconds." % int(survived_time))


## Ends the job (the player caught, the ghost sealed, sunrise, or the job
## abandoned): everything stops (the clock too), and after `wait` seconds
## (END_WAIT unless given) she gathers up every item she set down in the
## house (see _pack_items) and drives home (back to the trailer on her home
## plot, toolbar and all) behind the loading screen. There's no end screen.
## `outcome` only goes in the debug log.
func _end_job(outcome: String, wait := -1.0) -> void:
	if is_game_over:
		return
	is_game_over = true
	journal_panel.close()
	craft_menu.close()
	confirm_menu.close()
	glove_box_menu.close()
	if OS.is_debug_build():
		print("[debug] Job over. %s Driving home." % outcome)
	await get_tree().create_timer(END_WAIT if wait < 0.0 else wait).timeout
	if _leaving:
		return
	_leaving = true
	player.set_in_menu(true)
	_save_items(_refill_items())
	LoadingScreen.go_to(HOME_SCENE, "Collecting your things and driving home...")


## Called by the driver seat on a job (see DriverSeat): asks "Abandon job?";
## Yes drives home straight away, collecting her things, and the ghost is
## left behind (driving back to the job means a new ghost).
func ask_abandon_job() -> void:
	if is_game_over or _leaving or ritual_started or ritual_fizzling:
		return
	confirm_menu.open("Abandon job?", player, func() -> void:
		_end_job("Abandoned the job.", 0.0))


## Everything she has, packed for the drive: copies of what's in her toolbar,
## plus every item she set down in the house, so nothing is left behind.
## (Items in the trailer or on her plot stay there: they're noted in `placed`,
## see KEEPS_ITEMS.) Each goes in its own slot
## (ItemInstance.home_slot), so the toolbar comes back in the same order.
## New things (jars made on the job) fill the slots left over, and whatever
## doesn't fit goes in the glove box. Lit or burnt jars aren't items any
## more, so they stay. `extra` is anything else to pack (see _refill_items).
## Returns {toolbar, glove_box, placed}; nothing real is moved.
func _pack_items(extra: Array[ItemInstance] = []) -> Dictionary:
	var toolbar_copy := Inventory.new(player.inventory.slots.size())
	var box_copy := Inventory.new(0)
	for item in glove_box.slots:
		box_copy.slots.append(SavedItems.copy_of(item) if item else null)
	var placed := {}
	for area in _areas_keeping_items():
		placed[KEEPS_ITEMS[area.scene_file_path]] = []
	# What she carries first, then what's lying around.
	var things := player.inventory.items()
	for node in get_tree().root.find_children("*", "Node2D", true, false):
		if "item" in node and not node.is_queued_for_deletion():
			var item := node.get("item") as ItemInstance
			if item == null or item.world_node != node:
				continue
			var tile := house.tile_rect(node.get_meta("place_tile", house.tile_at(node.global_position)))
			var area := outside_area_at(tile.get_center())
			if area and area.scene_file_path in KEEPS_ITEMS:
				placed[KEEPS_ITEMS[area.scene_file_path]].append(SavedItems.placed_entry(item,
					Vector2i(((tile.position - area.global_position) / tile.size).round())))
			else:
				things.append(item)
	things.append_array(extra)
	# Everything whose own slot is free takes it...
	var others: Array[ItemInstance] = []
	for item in things:
		if item.home_slot >= 0 and toolbar_copy.get_item(item.home_slot) == null:
			toolbar_copy.add_item(SavedItems.copy_of(item), item.home_slot)
		else:
			others.append(item)
	# ...then the rest go where they are now, or in the first empty slot.
	for item in others:
		var copy := SavedItems.copy_of(item)
		if not toolbar_copy.add_item(copy, player.inventory.slots.find(item)):
			_add_to_box(box_copy, copy)
	return {toolbar = toolbar_copy, glove_box = box_copy, placed = placed}


## Puts `item` in a glove box, which grows a row if it's full.
func _add_to_box(box: Inventory, item: ItemInstance) -> void:
	if not box.has_room_for(item):
		box.slots.resize(box.slots.size() + GloveBoxMenu.COLUMNS)
	box.add_item(item)


## The areas in this scene that keep what's set down in them (KEEPS_ITEMS).
func _areas_keeping_items() -> Array[Outside]:
	var areas: Array[Outside] = []
	for area: Outside in get_tree().get_nodes_in_group("outside_areas"):
		if area.scene_file_path in KEEPS_ITEMS:
			areas.append(area)
	return areas


## Puts the items she left in the trailer and on her plot back where they
## were. One that no longer fits (its tile has furniture on it now, say) goes
## in her toolbar, or the glove box if that's full.
func _put_out_kept_items() -> void:
	for area in _areas_keeping_items():
		for entry: Variant in SavedItems.placed_in(KEEPS_ITEMS[area.scene_file_path]):
			var item := SavedItems.placed_item(entry)
			if item == null:
				continue
			var tile := Vector2(SavedItems.placed_tile(entry)) + Vector2(0.5, 0.5)
			var cell := house.tile_at(area.global_position + tile * DecorSnap.TILE_FOOTPRINT)
			var spot := house.get_place_spot(cell, item.data.can_place_on_surfaces)
			if spot.ok:
				ItemPickup.place(item, world, spot)
			elif not player.inventory.add_item(item, item.home_slot):
				_add_to_box(glove_box, item)
	_step_off_items()


## If something is set down right where the player starts, starts her on the
## nearest free tile instead, so she isn't stuck in it.
func _step_off_items() -> void:
	var feet := player.feet_rect()
	var on_item := get_tree().get_nodes_in_group(House.PLACED_GROUP).any(func(node: Node) -> bool:
		return node.has_meta("place_tile") and house.tile_rect(node.get_meta("place_tile")).intersects(feet))
	if not on_item:
		return
	var here := house.tile_at(feet.get_center())
	var best := Vector2.INF
	for y in range(-4, 5):
		for x in range(-4, 5):
			var spot := house.get_place_spot(here + Vector2i(x, y), false)
			var move: Vector2 = house.tile_rect(here + Vector2i(x, y)).get_center() - feet.get_center()
			if spot.ok and move.length() < best.length():
				best = move
	if best != Vector2.INF:
		player.global_position += best


## The job is over: tops up her REFILLED_ITEMS, in the toolbar or the glove
## box. Returns a full new stack of any she ran out of, for the slot she had
## it in when she set off.
func _refill_items() -> Array[ItemInstance]:
	var used_up: Array[ItemInstance] = []
	for id in REFILLED_ITEMS:
		var full := ItemDB.get_data(id).max_stack
		var found := false
		for item: ItemInstance in player.inventory.items() + glove_box.items():
			if item.data.id == id:
				item.count = full
				found = true
		if not found:
			var item := ItemDB.create(id, full)
			item.home_slot = SavedItems.slot_of(id)
			used_up.append(item)
	return used_up


## She's driving off (to a job, or home): packs everything she has, saves
## it, and the next scene hands it back (see _give_starting_items).
func _save_items(extra: Array[ItemInstance] = []) -> void:
	var packed := _pack_items(extra)
	glove_box.slots = packed.glove_box.slots
	SavedItems.save(packed.toolbar, glove_box, packed.placed)


## At home, whenever the toolbar changes: notes which slot everything is in
## (that's where it comes back to after a job) and saves, with what's set down
## on the plot and in the trailer.
func _save_home_items() -> void:
	if _leaving:
		return
	for slot in player.inventory.slots.size():
		var item := player.inventory.get_item(slot)
		if item:
			item.home_slot = slot
	var packed := _pack_items()
	SavedItems.save(packed.toolbar, packed.glove_box, packed.placed)


## The right candle was lit and the ghost has turned into its calmed form:
## asks "Do you want to keep this <type>?", still zoomed in on it (see
## RitualCutscene.ask_to_keep). Yes returns true, and the cutscene carries on.
## No drives home straight away, and the ghost is let go.
func ask_to_keep_ghost(at: Vector2) -> bool:
	choosing_home = true
	var on_screen := get_viewport().get_canvas_transform() * at
	var keep := await confirm_menu.ask(
		"Do you want to keep this %s?" % GhostBehavior.type_name(ghost_type), player, on_screen)
	player.set_in_menu(true)  # (closing the window let her move)
	if not keep:
		_end_job("Let the %s go." % GhostBehavior.type_name(ghost_type), 0.0)
	return keep


## The player is keeping the ghost: shows her home plot and lets the player choose which
## ghost home it lives in (see HomePicker), then remembers it (PetGhosts).
## Homes that are full aren't offered. With none left it says so, and the
## ghost is lost. Returns true if the ghost got a home.
func settle_ghost(type: GhostBehavior.Type) -> bool:
	choosing_home = true
	player.set_in_menu(true)
	var plot := (load(HOME_PLOT_SCENE) as PackedScene).instantiate() as Outside
	plot.visible = false
	plot.position = HOME_VIEW_SPOT
	add_child(plot)
	var homes := _ghost_homes().filter(func(h: GhostHome) -> bool: return h.has_space())
	if homes.is_empty():
		plot.queue_free()
		# ("There is", as the pixel font has no apostrophe.)
		_show_message("There is no home for this %s" % GhostBehavior.type_name(type), NO_HOME_WAIT)
		return false
	await _fade_screen(1.0)
	plot.visible = true
	$HUD.visible = false
	darkness.color = HOME_VIEW_LIGHT
	var picker := HomePicker.new()
	picker.setup(type, homes)
	add_child(picker)
	await _fade_screen(0.0)
	var home: GhostHome = await picker.chosen
	PetGhosts.add(home.get_id(), type)
	if OS.is_debug_build():
		print("[debug] The %s will live in %s (%d of %d)" % [GhostBehavior.type_name(type),
			home.get_id(), PetGhosts.living_in(home.get_id()).size(), home.max_ghosts])
	# Stays black from here: the loading screen takes over.
	await _fade_screen(1.0)
	picker.queue_free()
	plot.free()  # before she gathers up her things, so nothing on it counts
	return true


## Fades the black screen in (1) or out (0).
func _fade_screen(to: float) -> void:
	# While it's dark or fading, it catches clicks (so no button is pressed twice).
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", to, DOOR_FADE_TIME)
	await tween.finished
	if to == 0.0:
		_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE


## Every ghost home there is right now (on the home plot).
func _ghost_homes() -> Array[GhostHome]:
	var homes: Array[GhostHome] = []
	homes.assign(get_tree().get_nodes_in_group(GhostHome.GROUP))
	return homes


## At home: gives every ghost home on the plot its own room, off to the right
## of the other areas, links their doors, and puts its ghosts in it.
func _build_ghost_rooms() -> void:
	if not is_home:
		return
	var homes := _ghost_homes()
	PetGhosts.rehome_strays(homes)
	var x := 0.0
	for area: Outside in get_tree().get_nodes_in_group("outside_areas"):
		x = maxf(x, area.get_bounds().end.x)
	for home in homes:
		if home.room_scene == null:
			continue
		var room := home.room_scene.instantiate() as Outside
		room.name = "%sRoom" % home.name
		# On the 16px grid, so set-down items line up with its tiles.
		x = snappedf(x + ROOM_GAP, DecorSnap.TILE_FOOTPRINT.x)
		room.position = Vector2(x, 0)
		add_child(room)
		move_child(room, world.get_index())
		x += room.size.x
		# The same new id on both doors, so this home leads to this room.
		for place: Node in [home, room]:
			for door: Door in place.find_children("*", "Door", true, false):
				door.door_id = StringName("ghost_home_%s" % home.get_id())
		for type: GhostBehavior.Type in PetGhosts.living_in(home.get_id()):
			PetGhost.move_into(room, type)


# --- The ritual -----------------------------------------------------------------

## Called when the player uses the lighter on `jar` (see GhostJar): asks
## "Light the <type> Candle?" (the player can't move while it's open). Yes
## starts the ritual (start_ritual); No leaves the jar unlit.
func ask_to_burn(jar: GhostJar) -> void:
	if is_game_over or ritual_started or ritual_fizzling or jar.state != GhostJar.State.UNLIT:
		return
	confirm_menu.open("Light the %s?" % CandleItem.name_for(jar.ghost_type), player,
		func() -> void:
			if is_instance_valid(jar):
				start_ritual(jar),
		CandleItem.color_for(jar.ghost_type))


## Starts the ritual on `jar` (after the player said Yes - see
## ask_to_burn). The player can't move from now on. After
## RITUAL_LIGHT_DELAY she lights it (her lighting motion - see
## Player.light_motion) and stays where she is. Then
## the cutscene (scenes/ritual_cutscene.tscn) plays on the jar: the camera
## slowly zooms in on the candle, the ghost vanishes from wherever it was
## and fades in floating over the jar, facing the camera (the "build"
## animation). If the candle matches the ghost, it turns into its calmed
## form, is sucked into the jar and sealed in (the "success" animation),
## and the player wins. If not, it turns into its chase form, the candle
## burns out, and it's game over ("fail").
## In the right room the ghost is taken the moment she says Yes: it stops
## where it is and fades out (RITUAL_GHOST_FADE_OUT), so lighting the
## candle ends a hunt. (In
## the wrong room a hunt carries on.)
## It only works in the ghost's favourite room. Anywhere else the candle
## just burns out (see _fizzle_ritual) and nothing comes - with no text
## saying why.
func start_ritual(jar: GhostJar) -> void:
	if is_game_over or ritual_started or ritual_fizzling or jar.state != GhostJar.State.UNLIT:
		return
	journal_panel.close()
	craft_menu.close()
	confirm_menu.close()
	player.set_in_menu(true)  # the player can't move or use things now
	var room := house.room_at(jar.room_point())
	var right_room := room == ghost.favorite_room
	# Set now, so nothing else can start (or a door take her) mid-motion.
	if right_room:
		ritual_started = true
		_ritual_guess = jar.ghost_type
		# The ghost is taken straight away: it stops (a hunt ends) and, if
		# it was showing, fades out where it is.
		ghost.begin_ritual(RITUAL_GHOST_FADE_OUT)
	else:
		ritual_fizzling = true
	# A moment's pause after Yes, then her lighting motion: the candle
	# catches when the flame touches.
	await get_tree().create_timer(RITUAL_LIGHT_DELAY).timeout
	if is_game_over:
		return
	await player.light_motion(jar.room_point(), jar.light)
	if is_game_over:
		return
	if not right_room:
		_fizzle_ritual(jar, room)
		return
	if OS.is_debug_build():
		print("[debug] Ritual started with the %s (the ghost is a %s)" % [
			CandleItem.name_for(_ritual_guess), GhostBehavior.type_name(ghost_type)])
	_run_ritual(jar)


## Puts a ritual cutscene on `jar`: the ghost appears there. (A pixel
## behind it, so the flames draw in front of the ghost's feet.)
func _start_cutscene(jar: GhostJar) -> RitualCutscene:
	var cutscene: RitualCutscene = RITUAL_CUTSCENE.instantiate()
	cutscene.jar = jar
	world.add_child(cutscene)
	cutscene.global_position = jar.global_position - Vector2(0, 1)
	return cutscene


## The jar lit outside the ghost's favourite room (`room`): the
## cutscene's "fizzle" animation plays (the camera zooms in, the candle
## burns out, the camera zooms back out), then the player can move again. The ghost isn't pulled in: a hunt already going
## carries on, but no new one starts meanwhile.
func _fizzle_ritual(jar: GhostJar, room: String) -> void:
	if OS.is_debug_build():
		print("[debug] The %s burned out: lit in \"%s\", not the ghost's favourite room (%s)" % [
			CandleItem.name_for(jar.ghost_type), room, ghost.favorite_room])
	var cutscene := _start_cutscene(jar)
	await cutscene.play(&"fizzle")
	cutscene.queue_free()
	ritual_fizzling = false
	if not is_game_over:
		player.set_in_menu(false)


## The ritual's cutscene: "build", then "success" (the player
## says whether to keep the ghost - No ends the job there, see
## ask_to_keep_ghost - then chooses its home, and the job ends) or
## "fail" (its catch_player key ends the game: caught_player -> game over).
func _run_ritual(jar: GhostJar) -> void:
	_cutscene = _start_cutscene(jar)
	await _cutscene.play(&"build")
	if is_game_over:
		return
	if not is_correct_guess(_ritual_guess):
		_cutscene.play(&"fail")
		return
	await _cutscene.play(&"success")
	if not is_game_over:
		jar.capture()  # (in case the animation didn't get to it)
		var settled := await settle_ghost(ghost_type)
		_end_job("Captured the %s in %d seconds." % [
			GhostBehavior.type_name(ghost_type), int(survived_time)],
			0.0 if settled else NO_HOME_WAIT)


func _update_sanity_bar() -> void:
	var ratio := player.sanity_ratio
	sanity_bar.max_value = player.max_sanity
	sanity_bar.value = player.sanity
	if DEBUG_SHOW_SANITY_NUMBER:
		sanity_text.text = "Sanity %.1f%%" % (ratio * 100.0)
	else:
		sanity_text.text = "Sanity"
	# Calm blue when full, through purple, to red when nearly gone.
	var calm := Color(0.45, 0.75, 0.95)
	var uneasy := Color(0.62, 0.4, 0.85)
	var panic := Color(0.85, 0.15, 0.18)
	var color := uneasy.lerp(calm, (ratio - 0.5) * 2.0) if ratio > 0.5 else panic.lerp(uneasy, ratio * 2.0)
	(sanity_bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = color


func _flash_hurt() -> void:
	var tween := create_tween()
	hurt_flash.color.a = 0.55
	tween.tween_property(hurt_flash, "color:a", 0.0, 0.8)


## True if the player's guess (the ritual's candle) matches this game's ghost
## type.
func is_correct_guess(guess: GhostBehavior.Type) -> bool:
	return guess == ghost_type


## Plays the background song/ambience on a loop, on the Ambience bus.
func _start_background_ambience() -> void:
	if not play_background_ambience:
		return
	var stream := background_ambience
	if stream == null:
		for ext in ["ogg", "mp3", "wav"]:
			var path := "res://audio/ambience/background.%s" % ext
			if ResourceLoader.exists(path):
				stream = load(path)
				break
	if stream == null:
		return
	# .ogg and .mp3 can loop seamlessly; a .wav without a loop starts over
	# when it ends (below).
	if "loop" in stream:
		stream.loop = true
	var music := AudioStreamPlayer.new()
	music.name = "BackgroundAmbience"
	music.stream = stream
	music.bus = &"Ambience"
	music.volume_db = background_volume_db
	music.finished.connect(music.play)
	add_child(music)
	music.play()


# --- Going outside ----------------------------------------------------------------

## Where the player starts: in the area ticked as the start area (see
## Outside.is_start_area - the trailer), or the house's player start if none
## is.
func _player_start() -> Vector2:
	for area: Outside in get_tree().get_nodes_in_group("outside_areas"):
		if area.is_start_area:
			return area.get_player_start()
	return house.get_player_start()


## The outdoor area (see Outside) that `point` is in, or null - e.g. in the
## house.
func outside_area_at(point: Vector2) -> Outside:
	for area: Outside in get_tree().get_nodes_in_group("outside_areas"):
		if area.get_bounds().has_point(point):
			return area
	return null


## Called by a Door when the player walks onto it: fades out, moves the player
## to the other door (the one with the same door_id), sets the camera and
## lighting up for where they are now, and fades back in. The house keeps
## running all the while.
func go_through(door: Door) -> void:
	if _traveling or is_game_over or ritual_started or ritual_fizzling or game_time() < DOOR_START_GRACE:
		return
	var to := door.get_partner()
	if to == null:
		push_warning("Door %s has no other door with door_id \"%s\"" % [door.name, door.door_id])
		return
	if is_door_locked(door):
		_show_message("The door won't open!")
		if OS.is_debug_build():
			print("[debug] The door is locked - the ghost is hunting")
		return
	_traveling = true
	player.set_in_menu(true)  # no walking or using things mid-fade
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 1.0, DOOR_FADE_TIME)
	await tween.finished
	player.global_position = to.get_exit_point()
	_enter_current_area()
	(player.get_node("Camera2D") as Camera2D).reset_smoothing()
	tween = create_tween()
	tween.tween_property(_fade, "color:a", 0.0, DOOR_FADE_TIME)
	await tween.finished
	if not is_game_over:
		player.set_in_menu(false)
	_traveling = false
	if OS.is_debug_build():
		var area := outside_area_at(player.global_position)
		print("[debug] The player went to the %s" % (area.name.to_lower() if area else "house"))


## True if `door` won't open right now: the house's doors (any door that isn't
## out in the yard or another outdoor area) lock while the ghost is hunting,
## so the player can't just run outside. They unlock once it has vanished.
func is_door_locked(door: Door) -> bool:
	return ghost != null and ghost.is_hunting and outside_area_at(door.global_position) == null


## Shows `text` ("The door won't open!") at the bottom of the screen for a
## moment (`time` seconds, then it fades).
func _show_message(text: String, time := 1.2) -> void:
	if _message_label == null:
		_message_label = Label.new()
		_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		# The pixel font (see MenuWindow.PIXEL_THEME), with a 1-pixel drop
		# shadow so it reads over the house.
		_message_label.theme = MenuWindow.PIXEL_THEME
		_message_label.add_theme_color_override("font_color", Color(0.9, 0.3, 0.35))
		_message_label.add_theme_color_override("font_shadow_color", Color.BLACK)
		_message_label.add_theme_constant_override("shadow_offset_x", 3)
		_message_label.add_theme_constant_override("shadow_offset_y", 3)
		_message_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_message_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		_message_label.offset_top = -140.0
		_message_label.offset_bottom = -110.0
		_message_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
		$HUD.add_child(_message_label)
		$HUD.move_child(_message_label, game_over_panel.get_index())  # under the end screen
	_message_label.text = text
	if _message_tween:
		_message_tween.kill()
	_message_label.modulate.a = 1.0
	_message_tween = create_tween()
	_message_tween.tween_interval(time)
	_message_tween.tween_property(_message_label, "modulate:a", 0.0, 0.6)


## Sets the camera limits and the darkness for wherever the player is: the
## house, or an outdoor area.
func _enter_current_area() -> void:
	var outside := outside_area_at(player.global_position)
	if outside:
		_fit_camera_to(outside.get_bounds())
		_area_indoor = outside.same_darkness_as_house
		_area_night = _inside_darkness if _area_indoor else outside.darkness
	else:
		_fit_camera_to(house.get_bounds())
		_area_indoor = true
		_area_night = _inside_darkness
	_update_daylight()


## Lights the world for the time of day (see DayClock): the Darkness colour
## fades from this area's night darkness up to daylight (dimmer indoors).
func _update_daylight() -> void:
	var day := DayClock.INDOOR_DAY_LIGHT if _area_indoor else DayClock.DAY_LIGHT
	darkness.color = _area_night.lerp(day, DayClock.daylight())


## The black screen used to fade between areas (over everything, HUD too).
func _build_fade() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade)
	add_child(layer)


# --- Home and jobs ----------------------------------------------------------------

## Fills the toolbar: what the player had, in the same slots (see
## SavedItems) - or, with nothing saved yet (a new game), STARTING_ITEMS -
## and puts out what she left in the trailer and on her plot.
## (Journal marks aren't kept: every job starts a clean page.) At home,
## every change from here on is saved.
func _give_starting_items() -> void:
	if SavedItems.has_toolbar():
		SavedItems.fill_toolbar(player.inventory)
	else:
		for id in STARTING_ITEMS:
			player.inventory.add_item(ItemDB.create(id, ItemDB.get_data(id).max_stack))
		for slot in player.inventory.slots.size():
			if player.inventory.slots[slot]:
				player.inventory.slots[slot].home_slot = slot
	_put_out_kept_items()
	if is_home:
		# (Deferred, so an item being set down is on the floor by then.)
		player.inventory.changed.connect(_save_home_items, CONNECT_DEFERRED)
		_save_home_items()


## Called by the job list (see JobMenu) when the player picks `job` (a
## JobMenu.JOBS entry): packs and saves her items and drives there, behind the
## loading screen. The job's scene starts in its trailer, at night.
func start_job(job: Dictionary) -> void:
	if _leaving:
		return
	_leaving = true
	job_menu.close()
	player.set_in_menu(true)
	_save_items()
	if OS.is_debug_build():
		print("[debug] Off to the job: %s" % job.name)
	LoadingScreen.go_to(job.scene, "Driving to %s..." % job.name)
