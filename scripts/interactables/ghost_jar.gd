class_name GhostJar
extends Node2D
## A ghost jar set down on the ground: a candle for one type
## of ghost, in a jar - the world version of a CandleItem
## (scenes/ghost_jar.tscn). E or right click picks it back up until it's
## lit. Inside a house, the lighter (F / left click, X or the right trigger on a controller)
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
##               capture) and the lid goes on, showing the ghost inside. Then
##               the player picks it a home (Game.settle_ghost). Each ghost type
##               has its own row (see CAPTURED_ROWS); a type without one
##               shows the closed, empty jar.
##
## The art (art/overworld/ghost_jar.png) is exported from Aseprite by rows,
## 16x16 frames, the object standing on the bottom of each frame. Which row
## is which is set in CAPTURED_ROWS and the Sheet rows settings below. A row's frames play as
## an animation (left to right, up to the first empty frame).

## Every jar on the floor is in this group (the lighter looks here).
const GROUP := &"ghost_jars"
## The art, for the toolbar icon of a jar with a ghost in it.
const ART := preload("res://art/overworld/ghost_jar.png")
## Size (px) of each frame of the art sheet.
const FRAME_SIZE := Vector2(16, 16)
## The look once a ghost is sealed inside, by ghost type -> its row in the art
## sheet, counting from 0 at the top (the order of the tags in
## ghost_jar.aseprite). Used on the floor and for the toolbar icon (see
## CandleItem). Add a line here as each type gets its art.
const CAPTURED_ROWS := {
	GhostBehavior.Type.POLTERGEIST: 4,
	GhostBehavior.Type.SENTRY: 5,
	GhostBehavior.Type.BELDAM: 6,
	GhostBehavior.Type.FAE: 7,
	GhostBehavior.Type.FURY: 8,
	GhostBehavior.Type.ACOLYTE: 9,
	GhostBehavior.Type.HELL_HOUND: 10,
	GhostBehavior.Type.IMP: 11,
	GhostBehavior.Type.BANSHEE: 12,
	GhostBehavior.Type.WRAITH: 13,
	GhostBehavior.Type.MARIONETTE: 14,
	GhostBehavior.Type.WENDIGO: 15,
}
## The row for any ghost type without its own yet: the closed, empty jar.
const CLOSED_ROW := 3

## The art sheet (rows of 16x16 frames - see the Sheet rows settings).
@export var art: Texture2D = ART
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


## True if the lighter can light it: it's unlit, it's inside a house (there's
## no ritual in the trailer or at home) and `player` is within reach.
func can_light(player: Player) -> bool:
	return state == State.UNLIT \
		and Game.current.house.is_inside(room_point()) \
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
## own captured look. The player picks the ghost a home when the
## cutscene ends (Game.settle_ghost).
func capture() -> void:
	if state == State.CAPTURED:
		return
	state = State.CAPTURED
	item = null
	_update_art()
	Sfx.play("ritual/capture", global_position)


## Which row of the art shows a `type` ghost sealed inside.
static func captured_row(type: GhostBehavior.Type) -> int:
	return CAPTURED_ROWS.get(type, CLOSED_ROW)


func _update_art() -> void:
	match state:
		State.UNLIT:
			sprite.play(&"down")
		State.LIT:
			sprite.play(&"down_lit")
		State.BURNED:
			sprite.play(&"burned")
		State.CAPTURED:
			sprite.play(&"captured")
	flame_light.visible = state == State.LIT


## Builds the animations from `art`: down, down_lit and burned from their
## rows, plus captured for this jar's ghost type.
func _build_frames() -> SpriteFrames:
	var rows := {&"down": unlit_row, &"down_lit": lit_row, &"burned": burned_row,
		&"captured": captured_row(ghost_type)}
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
