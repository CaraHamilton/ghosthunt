class_name Incense
extends ItemPickup
## The incense jar on the floor - the world version of the incense item. It's
## set down unlit. The lighter (F / left click, X or the right trigger on a
## controller) lights it when the player is within reach of its tile, with
## her lighting motion. Lit, it fills the 4 tiles next to it (left, right, up
## and down) with smoke, whichever way the player was facing, and a wisp
## rises over the jar's own tile. A side blocked by a wall or solid furniture
## gets no smoke. There's no putting it out: E or right click picks it back
## up, lit or not, and it's unlit again the next time it's set down.
##
## Nothing in the smoke is solid: the player and the ghost walk straight
## through it. Each frame it just checks whether the ghost's feet are inside
## one of the 4 smoky tiles (not the jar's own). If they are, the ghost is
## invisible, and its type shows in smoke (see GhostBehavior.shows_in_smoke),
## the figure outline fades in where the ghost is, and follows it until it
## leaves the smoke. Only while the ghost is wandering about (IDLE): not while
## it's hunting, heading home after a hunt, possessing the doll or appearing.
##
## Each tile's smoke is its own Y-sorted sprite, so the player and furniture
## sort in front of or behind each tile properly.
##
## Art (exported from Aseprite as a PNG plus JSON, with the tag in each
## frame's name; frames are found by tag, so their order doesn't matter):
##   jar    - 16x16 frames tagged "unlit" and "lit"
##   smoke  - 16x16 frames tagged by where they sit next to the jar: "up",
##            "left", "down", "right", and "middle" for the jar's own tile.
##            Each tag's frames loop.
##   figure - 16x24 frames side by side, looped (no JSON)

## Every incense jar on the floor is in this group (the lighter looks here).
const GROUP := &"incense"
const FIGURE_FRAME_SIZE := Vector2(16, 24)
## The jar's size (px), standing on the bottom-centre of the node.
const JAR_SIZE := Vector2(16, 16)
## Each smoky tile, relative to the jar's -> its tag in the smoke art.
const SMOKE_TAGS := {
	Vector2i.UP: "up",
	Vector2i.LEFT: "left",
	Vector2i.DOWN: "down",
	Vector2i.RIGHT: "right",
	Vector2i.ZERO: "middle",
}
## How far (px) below its tile's bottom edge the smoke sorts, so it covers
## whatever stands on the tile (see _add_smoke). The figure sorts twice as
## far, in front of the smoke.
const SMOKE_SORT_NUDGE := 0.25

@export var jar_art: Texture2D = preload("res://art/overworld/incense_jar.png")
@export var smoke_art: Texture2D = preload("res://art/overworld/incense_smoke.png")
@export var figure_art: Texture2D = preload("res://art/overworld/ghost_in_fog.png")
## How solid the smoke looks, on top of the see-through already in its art:
## 1 = as drawn, 0 = invisible.
@export_range(0.0, 1.0) var smoke_opacity := 1.0
## Seconds per frame of the smoke loop.
@export var smoke_frame_time := 0.1
## Seconds per frame of the figure loop.
@export var figure_frame_time := 0.15
## Seconds for the figure to fade fully in or out.
@export var figure_fade_time := 0.4

## True once the lighter has lit it.
var is_lit := false

var _cell := Vector2i.ZERO   # the tile it sits on
var _smoke_rects: Array[Rect2] = []   # the 4 smoky tiles, in world space
var _smoke_sprites := {}   # side (Vector2i) -> Sprite2D
var _smoke_frames := {}   # side (Vector2i) -> its frames (Array[Rect2])
var _figure: Sprite2D
var _time := 0.0
var _figure_alpha := 0.0
var _ghost_in_smoke := false


func _ready() -> void:
	add_to_group(GROUP)
	# Lets each tile's smoke (a child) Y-sort with the rest of the world.
	y_sort_enabled = true
	var game := Game.current
	if game == null or game.house == null:
		return
	# Sit exactly on a tile (it may have been dropped off the grid) - or
	# tile_lift above its front edge, to centre it (see ItemPickup.tile_lift).
	_cell = game.house.tile_at(global_position + Vector2(0, -1))
	var tile := game.house.tile_rect(_cell)
	global_position = Vector2(tile.get_center().x, tile.end.y - tile_lift)


## The tile it sits on - what the player has to be within reach of to light it.
func get_reach_area() -> Rect2:
	return Game.current.house.tile_rect(_cell)


## True if the lighter can light it: it's unlit and `player` is within reach.
func can_light(player: Player) -> bool:
	return not is_lit \
		and player.feet_rect().grow(Player.USE_REACH).intersects(get_reach_area(), true)


## Called by the lighter as the flame touches: the jar glows and the smoke
## appears.
func light_with_lighter() -> void:
	if is_lit or is_queued_for_deletion():
		return
	is_lit = true
	Sfx.play("objects/light_fire", global_position)
	var house := Game.current.house
	for side: Vector2i in SMOKE_TAGS:
		if side == Vector2i.ZERO:
			_add_smoke(side)
		elif house.is_tile_open(_cell + side):
			_smoke_rects.append(house.tile_rect(_cell + side))
			_add_smoke(side)
	_figure = Sprite2D.new()
	_figure.texture = figure_art
	_figure.region_enabled = true
	_figure.centered = false
	_figure.visible = false
	add_child(_figure)
	_update_smoke_frames()
	queue_redraw()


## Puts the smoke for `side` over its tile.
func _add_smoke(side: Vector2i) -> void:
	var frames := _tag_frames(smoke_art, SMOKE_TAGS[side])
	if frames.is_empty():
		push_warning("No \"%s\" frames in %s" % [SMOKE_TAGS[side], smoke_art.resource_path])
		return
	var smoke := Sprite2D.new()
	smoke.texture = smoke_art
	smoke.region_enabled = true
	smoke.centered = false
	# Sorts a hair below the tile's bottom edge, so it covers anything
	# standing on the tile - things placed on a tile have their origin
	# exactly on that edge, and would otherwise tie with it (and the one
	# put down last would win). Drawn in the same place all the same.
	# (+ tile_lift: from the node back down to the tile's front edge.)
	smoke.position = Vector2(side) * 16.0 + Vector2(0, SMOKE_SORT_NUDGE + tile_lift)
	# The frame's bottom-centre on the tile's.
	var size := frames[0].size
	smoke.offset = Vector2(-size.x / 2.0, -size.y - SMOKE_SORT_NUDGE)
	smoke.modulate.a = smoke_opacity
	add_child(smoke)
	_smoke_sprites[side] = smoke
	_smoke_frames[side] = frames


func _process(delta: float) -> void:
	if not is_lit:
		return
	_time += delta
	_update_smoke_frames()
	var ghost := Game.current.ghost if Game.current else null
	var in_rect := Rect2()
	var inside := false
	if is_instance_valid(ghost):
		for r in _smoke_rects:
			if r.has_point(ghost.global_position):
				inside = true
				in_rect = r
				break
	# Only while it's just wandering about (IDLE) - not while it's hunting,
	# heading home after a hunt, possessing the doll or in the ritual - and
	# not while it's appearing (you can already see it then).
	var shows := inside and ghost.behavior.shows_in_smoke() and ghost.state == Ghost.State.IDLE \
			and not ghost.is_manifested
	if inside != _ghost_in_smoke:
		_ghost_in_smoke = inside
		if inside and OS.is_debug_build():
			print("[debug] The ghost walked into the smoke%s" % ("" if shows else " (no figure)"))
	if shows:
		# Sort just in front of the smoke the ghost is in, but draw the
		# figure with its feet where the ghost's feet are.
		var feet := (ghost.global_position - global_position).round()
		_figure.position = Vector2(feet.x, in_rect.end.y - global_position.y + SMOKE_SORT_NUDGE * 2.0)
		_figure.offset = Vector2(-FIGURE_FRAME_SIZE.x / 2.0, feet.y - _figure.position.y - FIGURE_FRAME_SIZE.y)
	var step := delta / maxf(figure_fade_time, 0.01)
	_figure_alpha = clampf(_figure_alpha + (step if shows else -step), 0.0, 1.0)
	_figure.visible = _figure_alpha > 0.0
	_figure.modulate.a = _figure_alpha
	var frames := maxi(int(figure_art.get_width() / FIGURE_FRAME_SIZE.x), 1)
	var f := int(_time / figure_frame_time) % frames
	_figure.region_rect = Rect2(Vector2(f * FIGURE_FRAME_SIZE.x, 0), FIGURE_FRAME_SIZE)


func _update_smoke_frames() -> void:
	var step := int(_time / maxf(smoke_frame_time, 0.01))
	for side: Vector2i in _smoke_sprites:
		var frames: Array[Rect2] = _smoke_frames[side]
		_smoke_sprites[side].region_rect = frames[step % frames.size()]


## Where the jar's picture is drawn, in global coordinates (right click on it
## picks it up).
func get_art_rect() -> Rect2:
	return Rect2(global_position + Vector2(-JAR_SIZE.x / 2.0, -JAR_SIZE.y), JAR_SIZE)


func _draw() -> void:
	var frames := _tag_frames(jar_art, "lit" if is_lit else "unlit")
	var region := frames[0] if not frames.is_empty() else Rect2(Vector2.ZERO, JAR_SIZE)
	draw_texture_rect_region(jar_art, Rect2(Vector2(-JAR_SIZE.x / 2.0, -JAR_SIZE.y), JAR_SIZE), region)


## The frames of `art` tagged `tag`, in order (empty if there are none). It
## reads the tag in each frame's name ("incense_smoke #up 0.aseprite") rather
## than the JSON's own tag list: the jar and the smoke share one Aseprite
## file, and that list counts frames in the whole file, not in each export.
static func _tag_frames(art: Texture2D, tag: String) -> Array[Rect2]:
	var result: Array[Rect2] = []
	var json := load(art.resource_path.get_basename() + ".json") as JSON
	if json == null or not json.data is Dictionary:
		return result
	# Aseprite saves frames as a dictionary by name (Hash) or as a list.
	var raw: Variant = json.data.get("frames", {})
	var is_hash := raw is Dictionary
	for entry: Variant in raw:
		var frame: Dictionary = raw[entry] if is_hash else entry
		var frame_name: String = entry if is_hash else frame.get("filename", "")
		# Between the "#" and the next space or dot.
		var frame_tag := frame_name.get_slice("#", 1).get_slice(" ", 0).get_slice(".", 0)
		if frame_name.contains("#") and frame_tag.to_lower() == tag:
			var r: Dictionary = frame.frame
			result.append(Rect2(r.x, r.y, r.w, r.h))
	return result


## The 4 tiles the smoke fills, in world space (for tests and debugging).
func get_smoke_rects() -> Array[Rect2]:
	return _smoke_rects
