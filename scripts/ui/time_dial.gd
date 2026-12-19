class_name TimeDial
extends TextureRect
## The time of day dial in the top-right corner of the screen. Its pointer
## steps clockwise round the dial, one frame of art/overlay/time_dial_full.png
## at a time: 24 frames make a whole day. How long each frame lasts, and which
## frame a new game starts on, are the Clock settings on the Game node.
##
## The clock keeps running across scenes (home, the drive, a job), so the time
## carries on where it left off. It stops while a job is ending.

const SHEET := preload("res://art/overlay/time_dial_full.png")
## Frames in the sheet (one per hour of the day).
const FRAME_COUNT := 24
## Gap between the dial and the top and right edges of the screen (screen px).
const EDGE_GAP := 16.0

## Seconds of the current day so far, shared by every scene. Below zero means
## the clock hasn't started yet (it starts on the Game node's Start Frame).
static var day_time := -1.0

var _atlas := AtlasTexture.new()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	# The sheet is already exported at the HUD's 3x scale, so show it 1:1.
	var frame_size := Vector2(SHEET.get_width() / float(FRAME_COUNT), SHEET.get_height())
	_atlas.atlas = SHEET
	_atlas.region = Rect2(Vector2.ZERO, frame_size)
	texture = _atlas
	size = frame_size
	set_anchors_preset(PRESET_TOP_RIGHT)
	position = Vector2(get_parent_area_size().x - frame_size.x - EDGE_GAP, EDGE_GAP)
	if day_time < 0.0:
		day_time = Game.current.clock_start_frame * Game.current.clock_seconds_per_frame
	_show_frame()


func _process(delta: float) -> void:
	if not Game.current.is_game_over:
		var day_length := FRAME_COUNT * Game.current.clock_seconds_per_frame
		day_time = fmod(day_time + delta, day_length)
	_show_frame()


## The frame the pointer is on now (0 = straight up, then clockwise).
static func current_frame() -> int:
	var seconds := Game.current.clock_seconds_per_frame if Game.current else 30.0
	return int(maxf(day_time, 0.0) / seconds) % FRAME_COUNT


func _show_frame() -> void:
	_atlas.region.position.x = current_frame() * _atlas.region.size.x
