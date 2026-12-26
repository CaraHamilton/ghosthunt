class_name RitualCutscene
extends Node2D
## The ritual cutscene (scenes/ritual_cutscene.tscn). Game puts one on the
## jar when the player lights it with the lighter (see
## Game.start_ritual), and plays its animations:
##   build   - always first: the camera slowly zooms in on the burning
##             candle (camera_zoom, camera_focus). The ghost is already
##             gone (taken when the player said Yes), and fades in
##             floating over the jar, facing the camera (summon_ghost). A
##             second before the end the ghost stops bobbing (still_ghost)
##             and holds still; the zoom carries on until it transforms. Its length is
##             how long that takes.
##   success - the right candle: the ghost turns into its calmed form
##             (calm_ghost). The animation stops there while the player is
##             asked whether to keep it (ask_to_keep, 1.9s in). No: she
##             drives home. Yes: it carries on, and the ghost is sucked
##             into the jar and sealed in (capture_ghost, 2s in). When it
##             ends, the player picks the ghost a home (Game.settle_ghost).
##   fail    - the wrong candle: the ghost turns into its chase form
##             (enrage_ghost) and the candle burns out (burn_candle); then
##             it's game over (catch_player).
##   fizzle  - not in the ghost's favourite room: plays instead of build.
##             The same zoom in, but the ghost isn't taken; the candle
##             burns out (burn_candle), nothing comes, the camera zooms back
##             out, and the player can move again when it ends.
##
## Edit them in the Animation panel: select the AnimationPlayer node. The
## node's origin is the jar (where the ghost appears).
##
## The animations can also call the functions below with a Call Method
## track on this node (summon the ghost, calm it, play sounds...), and key
## camera_zoom and camera_shake to move the camera.

## The camera's zoom while the cutscene plays, times this: 1 = normal, 1.1
## = a tenth closer. (Steps of 1/3 - 1.333, 1.667, 2 - keep the pixels
## crisp; anything in between shimmers a little.)
@export var camera_zoom := 1.0
## How far the camera has glided from where it was to the jar, in a straight
## line: 0 = where it was when the cutscene started, 1 = centred on the jar
## (focus_height above its base). It never shows past the camera's limits
## (the edges of the house): near a wall it centres as close as it can.
@export_range(0.0, 1.0) var camera_focus := 0.0
## How high (px) above the jar's base the camera centres at camera_focus 1:
## about the middle of the jar and the ghost floating over it.
@export var focus_height := 16.0
## How far (px) the camera shakes: 0 = still.
@export var camera_shake := 0.0
## How far (px) above the ghost jar the summoned ghost floats (its shadow
## stays on the floor, under the jar).
@export var ghost_height := 12.0
## How long (seconds) the summoned ghost takes to fade in over the jar
## (from the summon_ghost key until it's fully visible).
@export var ghost_fade_time := 2.0

## The jar that was lit (set before it's added to the scene).
var jar: GhostJar

var _camera: Camera2D
var _camera_zoom := Vector2.ONE
var _camera_offset := Vector2.ZERO
## Where the middle of the screen was when the cutscene started.
var _start_center := Vector2.ZERO
## Where the glide ends: the jar, kept inside the camera's limits at the
## build animation's closest zoom.
var _end_center := Vector2.ZERO
## False until the first frame has worked out _start_center and _end_center
## (Game positions this node on the jar just after adding it).
var _glide_ready := false

@onready var animation_player: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	_camera = get_viewport().get_camera_2d()
	if _camera:
		_camera_zoom = _camera.zoom
		_camera_offset = _camera.offset


func _process(_delta: float) -> void:
	if _camera == null:
		return
	if not _glide_ready:
		_glide_ready = true
		_start_center = _camera.get_screen_center_position()
		var focus_point := global_position - Vector2(0, focus_height)
		_end_center = _keep_in_limits(focus_point, _camera_zoom * _closest_zoom())
	_camera.zoom = _camera_zoom * camera_zoom
	# Where the middle of the screen should be: a straight line from where
	# it started to the jar, in step with camera_focus.
	var center := _keep_in_limits(_start_center.lerp(_end_center, camera_focus), _camera.zoom)
	# The camera follows the player (and its limits move it as it zooms);
	# the offset makes up the difference. (Where it is without the offset,
	# as of last frame.)
	var base := _camera.get_screen_center_position() - _camera.offset
	var shake := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * camera_shake
	# (Only the shake is rounded: the glide moves smoothly, between pixels.)
	_camera.offset = center - base + shake.round()


## `center` moved just enough that a screen centred there at `zoom` stays
## inside the camera's limits.
func _keep_in_limits(center: Vector2, zoom: Vector2) -> Vector2:
	var half := get_viewport_rect().size / zoom / 2.0
	var low := Vector2(_camera.limit_left, _camera.limit_top) + half
	var high := Vector2(_camera.limit_right, _camera.limit_bottom) - half
	return Vector2(
		clampf(center.x, low.x, high.x) if low.x <= high.x else (low.x + high.x) / 2.0,
		clampf(center.y, low.y, high.y) if low.y <= high.y else (low.y + high.y) / 2.0)


## The closest camera_zoom the build animation reaches (its last key).
func _closest_zoom() -> float:
	var anim := animation_player.get_animation(&"build")
	var track := anim.find_track(^".:camera_zoom", Animation.TYPE_VALUE) if anim else -1
	if track < 0 or anim.track_get_key_count(track) == 0:
		return camera_zoom
	return float(anim.track_get_key_value(track, anim.track_get_key_count(track) - 1))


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
## too), and it fades out where it is. (Game.start_ritual
## already does this when the player says Yes, so this is a backstop.)
func take_ghost() -> void:
	var game := Game.current
	if game.is_game_over or game.ghost.state == Ghost.State.RITUAL:
		return
	game.ghost.begin_ritual()


## The ghost fades in here (on the jar, floating `ghost_height` px above
## it) in its floating animation, facing the camera. (Takes it first, if
## take_ghost hasn't.)
func summon_ghost() -> void:
	var game := Game.current
	if game.is_game_over:
		return
	take_ghost()
	game.ghost.appear_for_ritual(global_position, ghost_height, ghost_fade_time)


## The ghost flares white and turns into its calmed form over `time` seconds.
func calm_ghost(time: float) -> void:
	Game.current.ghost.calm(time)


## The ghost stops bobbing: it holds still, floating, until it transforms.
func still_ghost() -> void:
	if not Game.current.is_game_over:
		Game.current.ghost.stop_floating()


## The ghost flares white and turns into its chase form over `time`
## seconds (see Ghost.enrage).
func enrage_ghost(time: float) -> void:
	if not Game.current.is_game_over:
		Game.current.ghost.enrage(time)


## The ghost gets the player: game over (as if it caught them in a hunt -
## see Game._on_ghost_caught_player).
func catch_player() -> void:
	var game := Game.current
	if not game.is_game_over:
		game.ghost.caught_player.emit()


## Holds the animation here, zoomed in on the calmed ghost, and asks whether
## to keep it (Game.ask_to_keep_ghost). Yes carries on with the animation; No
## ends the job, so it never does. Key it after the ghost has finished
## turning (calm_ghost) and before capture_ghost.
func ask_to_keep() -> void:
	var game := Game.current
	if game.is_game_over:
		return
	animation_player.pause()
	if await game.ask_to_keep_ghost(global_position - Vector2(0, focus_height)):
		animation_player.play()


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
