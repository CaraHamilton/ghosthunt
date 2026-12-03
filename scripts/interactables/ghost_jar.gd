class_name GhostJar
extends Node2D
## A ghost jar set down on a floor tile in the house: a candle for one type
## of ghost, in a jar - the world version of a CandleItem
## (scenes/ghost_jar.tscn). E or right click picks it back up until it's
## lit. The lighter (F / left click, X or the right trigger on a controller)
## asks "Light the <type> Candle?"; Yes lights it and starts the ritual (see
## Game.ask_to_burn and Game.start_ritual). What it shows:
##   down      - the candle, unlit.
##   down_lit  - burning. The player can't move from now on and stays
##               where she is. In the ghost's favourite room the ghost
##               appears floating over it, then is calmed and sucked in or
##               turns on her; elsewhere nothing comes.
##   burned    - burnt out, open and empty: the wrong candle (as the ghost
##               turns on her), or the wrong room (3s in). It stays
##               `burned_linger` seconds, then fades away and frees its tile.
##   <captured> - the right candle: the calmed ghost is sucked in (see
##               capture) and the lid goes on, showing the ghost inside. It
##               stays on the floor. Each ghost type has its own row (see
##               captured_rows); a type without one uses `default_captured`.
##
## The art (art/overworld/ghost_jar.png) is exported from Aseprite by rows,
## 16x16 frames, the object standing on the bottom of each frame. Which row
## is which is set in the Sheet rows settings below. A row's frames play as
## an animation (left to right, up to the first empty frame).

## Every jar on the floor is in this group (the lighter looks here).
const GROUP := &"ghost_jars"
## Size (px) of each frame of the art sheet.
const FRAME_SIZE := Vector2(16, 16)

## The art sheet (rows of 16x16 frames - see the Sheet rows settings).
@export var art: Texture2D = preload("res://art/overworld/ghost_jar.png")
## Frames per second of a row with more than one frame (the flame).
@export var fps := 6.0
## How long (seconds) it stays burned before fading away.
@export var burned_linger := 3.0
## How long (seconds) the fade takes.
@export var fade_time := 1.0

@export_group("Sheet rows")
## Which row of `art` each look is on, counting from 0 at the top.
@export var unlit_row := 0
@export var lit_row := 1
@export var burned_row := 2
## The look once a ghost is sealed inside, by ghost type: the type's name in
## lower case ("banshee", "hell_hound"...) -> its row. Add a row here as
## each type gets its art.
@export var captured_rows: Dictionary[String, int] = {"jester": 4}
## The captured look for any ghost type without its own row yet.
@export var default_captured := "jester"
@export_group("")

enum State { UNLIT, LIT, BURNED, CAPTURED }

## The item this node represents (set before it's added to the scene). Null
## once lit: it can't be picked up any more.
var item: CandleItem
## How far (px) above its position it's drawn (see ItemPickup.elevation).
## Always 0: jars only go on the floor.
var elevation := 0.0
## How far (px) the node sits above its tile's front edge, so its base is
## centred on the tile like any placed tool. Set by ItemPickup.drop, from
## the footprint in items/ghost_jar.tres; the ritual's cutscene (and the
## ghost) goes here too.
var tile_lift := 0.0
## Which ghost its candle captures (kept after `item` is cleared).
var ghost_type := GhostBehavior.Type.BANSHEE
var state := State.UNLIT

@onready var sprite: AnimatedSprite2D = $Sprite
## The flame's light, on while it burns.
@onready var flame_light: PointLight2D = $FlameLight


func _ready() -> void:
	add_to_group(GROUP)
	if item:
		ghost_type = item.ghost_type
	sprite.sprite_frames = _build_frames()
	sprite.position = Vector2(0, -FRAME_SIZE.y / 2.0 - elevation)
	_update_art()


func _physics_process(delta: float) -> void:
	if item:
		item.process_always(delta)


## Called by the player pressing E (or right clicking): picks it back up -
## only before it's lit. (Nothing happens if the toolbar is full.)
func player_interact(player: Player) -> void:
	if state == State.UNLIT and item and player.pick_up(item):
		queue_free()


## Its picture's frame, in global coordinates (right click on it picks it up).
func get_art_rect() -> Rect2:
	return Rect2(global_position + Vector2(-FRAME_SIZE.x / 2.0, -FRAME_SIZE.y - elevation), FRAME_SIZE)


## The tile it sits on - what the player has to be within reach of to light it.
func get_reach_area() -> Rect2:
	var game := Game.current
	if game and has_meta("place_tile"):
		return game.house.tile_rect(get_meta("place_tile"))
	return get_art_rect()


## The middle of its tile: which room it's in (House.room_at) is taken here.
func room_point() -> Vector2:
	return get_reach_area().get_center()


## Where the ghost is sucked into: the middle of the jar.
func mouth_point() -> Vector2:
	return get_art_rect().get_center()


## True if the lighter can light it: it's unlit and `player` is within reach.
func can_light(player: Player) -> bool:
	return state == State.UNLIT \
		and player.feet_rect().grow(Player.USE_REACH).intersects(get_reach_area(), true)


## Called by the lighter: asks "Light the ... Candle?" - Yes starts the
## ritual (see Game.ask_to_burn), which calls light().
func light_with_lighter() -> void:
	Game.current.ask_to_burn(self)


## The candle catches: plays down_lit. It can't be picked up from now on.
func light() -> void:
	if state != State.UNLIT:
		return
	state = State.LIT
	item = null
	_update_art()
	Sfx.play("objects/light_fire", global_position)


## Burns out: shows burned (open and empty), then fades away after
## `burned_linger` seconds.
func burn_out() -> void:
	if state == State.BURNED or state == State.CAPTURED:
		return
	state = State.BURNED
	item = null
	_update_art()
	var tween := create_tween()
	tween.tween_interval(burned_linger)
	tween.tween_property(self, "modulate:a", 0.0, fade_time)
	tween.tween_callback(queue_free)


## The ghost is sealed inside (the end of a successful ritual - see
## RitualCutscene.capture_ghost): the lid goes on and it shows the ghost's
## own captured look. It stays on the floor.
func capture() -> void:
	if state == State.CAPTURED:
		return
	state = State.CAPTURED
	item = null
	_update_art()
	Sfx.play("ritual/capture", global_position)


## The captured look for this jar's ghost type: its own row's name if
## captured_rows has one, else default_captured.
func captured_animation() -> StringName:
	var own := GhostBehavior.Type.keys()[ghost_type].to_lower() as String
	return StringName(own if captured_rows.has(own) else default_captured)


func _update_art() -> void:
	match state:
		State.UNLIT:
			sprite.play(&"down")
		State.LIT:
			sprite.play(&"down_lit")
		State.BURNED:
			sprite.play(&"burned")
		State.CAPTURED:
			sprite.play(captured_animation())
	flame_light.visible = state == State.LIT


## Builds the animations from `art`: down, down_lit and burned from their
## rows, plus one per entry in captured_rows.
func _build_frames() -> SpriteFrames:
	var rows := {&"down": unlit_row, &"down_lit": lit_row, &"burned": burned_row}
	for tag: String in captured_rows:
		rows[StringName(tag)] = captured_rows[tag]
	var image := art.get_image()
	if image and image.is_compressed():
		image.decompress()
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	for anim: StringName in rows:
		frames.add_animation(anim)
		frames.set_animation_speed(anim, fps)
		var y := int(rows[anim]) * FRAME_SIZE.y
		var count := 0
		for x in range(0, art.get_width(), int(FRAME_SIZE.x)):
			var region := Rect2(x, y, FRAME_SIZE.x, FRAME_SIZE.y)
			# Up to the first empty frame (the first always counts).
			if count > 0 and image and image.get_region(Rect2i(region)).is_invisible():
				break
			var frame := AtlasTexture.new()
			frame.atlas = art
			frame.region = region
			frames.add_frame(anim, frame)
			count += 1
	return frames
