class_name Poultice
extends Node2D
## A poultice set down on a floor tile in the house - the world version of a
## PoulticeItem (scenes/poultice.tscn). E or right click picks it back up
## until it's lit. The lighter (F / left click, X or the right trigger on a
## controller) asks "Burn <type> Poultice?"; Yes lights it and starts the
## ritual (see Game.ask_to_burn and Game.start_ritual):
##   down     - sitting there, unlit.
##   down_lit - burning. The player can't move from now on: she backs away
##              from it, then in the ghost's favourite room the ghost
##              appears on it 3s later, then calms or
##              attacks a second later; elsewhere nothing comes.
##   burned   - burnt out: the moment the ghost calms or attacks (or 3s in,
##              in the wrong room - see the ritual cutscene's animations). It
##              stays `burned_linger` seconds, then fades away and frees its
##              tile.
## The art (art/overworld/poultice.png) is exported from Aseprite by rows, in
## the order of the tags: 16x24 frames.

## Every poultice on the floor is in this group (the lighter looks here).
const GROUP := &"poultices"

## How long (seconds) it stays burned before fading away.
@export var burned_linger := 3.0
## How long (seconds) the fade takes.
@export var fade_time := 1.0

enum State { UNLIT, LIT, BURNED }

## The item this node represents (set before it's added to the scene). Null
## once lit: it can't be picked up any more.
var item: PoulticeItem
## How far (px) above its position it's drawn (see ItemPickup.elevation).
## Always 0: poultices only go on the floor.
var elevation := 0.0
## How far (px) the node sits above its tile's front edge, so its base is
## centred on the tile like any placed tool. Set by ItemPickup.drop, from
## the footprint in items/poultice.tres; the ritual's cutscene (and the
## ghost) goes here too.
var tile_lift := 0.0
## Which ghost it captures (kept after `item` is cleared).
var ghost_type := GhostBehavior.Type.BANSHEE
var state := State.UNLIT

@onready var sprite: AnimatedSprite2D = $Sprite
## The flame's light, on while it burns.
@onready var flame_light: PointLight2D = $FlameLight


func _ready() -> void:
	add_to_group(GROUP)
	if item:
		ghost_type = item.ghost_type
	sprite.position.y -= elevation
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
	return Rect2(global_position + Vector2(-8, -24 - elevation), Vector2(16, 24))


## The tile it sits on - what the player has to be within reach of to light it.
func get_reach_area() -> Rect2:
	var game := Game.current
	if game and has_meta("place_tile"):
		return game.house.tile_rect(get_meta("place_tile"))
	return get_art_rect()


## The middle of its tile: which room it's in (House.room_at) is taken here.
func room_point() -> Vector2:
	return get_reach_area().get_center()


## True if the lighter can light it: it's unlit and `player` is within reach.
func can_light(player: Player) -> bool:
	return state == State.UNLIT \
		and player.feet_rect().grow(Player.USE_REACH).intersects(get_reach_area(), true)


## Called by the lighter: asks "Burn ... Poultice?" - Yes starts the ritual
## (see Game.ask_to_burn), which calls light().
func light_with_lighter() -> void:
	Game.current.ask_to_burn(self)


## Catches fire: plays down_lit. It can't be picked up from now on.
func light() -> void:
	if state != State.UNLIT:
		return
	state = State.LIT
	item = null
	_update_art()
	Sfx.play("objects/light_fire", global_position)


## Burns out: shows burned, then fades away after `burned_linger` seconds.
func burn_out() -> void:
	if state == State.BURNED:
		return
	state = State.BURNED
	item = null
	_update_art()
	var tween := create_tween()
	tween.tween_interval(burned_linger)
	tween.tween_property(self, "modulate:a", 0.0, fade_time)
	tween.tween_callback(queue_free)


func _update_art() -> void:
	match state:
		State.UNLIT:
			sprite.play(&"down")
		State.LIT:
			sprite.play(&"down_lit")
		State.BURNED:
			sprite.play(&"burned")
	flame_light.visible = state == State.LIT
