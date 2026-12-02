class_name RitualCutscene
extends Node2D
## The ritual cutscene (scenes/ritual_cutscene.tscn). Game puts one on the
## jar when the player lights it with the lighter (see
## Game.start_ritual), and plays its animations:
##   build   - always first: the candle burns, and the ghost is pulled in
##             by the summon_ghost key and appears on it (until then it
##             carries on as normal - even hunting). Its length is how long
##             that takes.
##   success - the right candle: the ghost is calmed (calm_ghost), then
##             sucked into the jar and sealed in (capture_ghost, 2s in).
##             The win screen shows when it ends.
##   fail    - the wrong candle: the ghost attacks (game over when it
##             reaches the player), and the candle burns out (burn_candle).
##   fizzle  - not in the ghost's favourite room: plays instead of build.
##             The candle burns, then burns out (burn_candle) and
##             nothing comes; the player can move again when it ends.
##
## Edit them in the Animation panel: select the AnimationPlayer node. The
## node's origin is the jar (where the ghost appears).
##
## The animations can also call the functions below with a Call Method
## track on this node (summon the ghost, calm it, play sounds...), and key
## camera_zoom and camera_shake to move the camera.

## The camera's zoom while the cutscene plays, times this: 1 = normal, 1.25
## = a quarter closer. (Steps of 1/3 - 1.333, 1.667, 2 - keep the pixels
## crisp; anything in between shimmers a little while moving.)
@export var camera_zoom := 1.0
## How far (px) the camera shakes: 0 = still.
@export var camera_shake := 0.0
## How far (px) above the ghost jar the summoned ghost floats (its shadow
## stays on the floor, under the jar).
@export var ghost_height := 12.0

## The jar that was lit (set before it's added to the scene).
var jar: GhostJar

var _camera: Camera2D
var _camera_zoom := Vector2.ONE
var _camera_offset := Vector2.ZERO

@onready var animation_player: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	_camera = get_viewport().get_camera_2d()
	if _camera:
		_camera_zoom = _camera.zoom
		_camera_offset = _camera.offset


func _process(_delta: float) -> void:
	if _camera == null:
		return
	_camera.zoom = _camera_zoom * camera_zoom
	var shake := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * camera_shake
	_camera.offset = _camera_offset + shake.round()


func _exit_tree() -> void:
	if is_instance_valid(_camera):
		_camera.zoom = _camera_zoom
		_camera.offset = _camera_offset


## Plays `animation`; await it to wait until it's finished.
func play(animation: StringName) -> void:
	animation_player.play(animation)
	await animation_player.animation_finished


# --- Called from the animations (Call Method tracks) ---------------------------

## Plays a sound effect by name, e.g. "ritual/start" (see audio/sfx/README.md).
func play_sound(sound: String) -> void:
	Sfx.play(sound, global_position)


## The ghost is pulled into the ritual: whatever it was doing stops (a hunt
## too), and it fades in here (on the jar, floating `ghost_height` px above
## it), facing the player. Until this key, it carries on as normal.
func summon_ghost() -> void:
	var game := Game.current
	if game.is_game_over:
		return
	game.ghost.begin_ritual()
	game.ghost.appear_for_ritual(global_position, game.player.global_position, ghost_height)


## The ghost flares white and turns into its calmed form over `time` seconds.
func calm_ghost(time: float) -> void:
	Game.current.ghost.calm(time)


## The ghost flies at the player (game over when it reaches them).
func ghost_attack() -> void:
	Game.current.ghost.ritual_attack(Game.current.player.global_position)


## The calmed ghost is sucked into the ghost jar over `time` seconds (see
## Ghost.suck_into), then the lid goes on with it inside (GhostJar.capture).
func capture_ghost(time: float) -> void:
	var game := Game.current
	if game.is_game_over or not is_instance_valid(jar):
		return
	game.ghost.suck_into(jar.mouth_point(), time)
	await get_tree().create_timer(time).timeout
	if is_instance_valid(jar):
		jar.capture()


## The candle burns out: the jar shows burned (open and empty), then fades
## away - see GhostJar.
func burn_candle() -> void:
	if is_instance_valid(jar):
		jar.burn_out()
