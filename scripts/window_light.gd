@tool
class_name WindowLight
extends PointLight2D
## The beam of light under a window (scenes/window_light.tscn - House puts
## one on each window, see House._add_window_lights). Its picture, `sheet`,
## holds the beam's frames side by side (exported from
## art/lights/window_beam.aseprite); it loops through them for ever, so the
## light shimmers. Every window shows the same frame at the same time. It
## runs in the editor too (House draws the window lights there), so the
## editor shows the shimmer as well.

## The beam's frames, side by side, all the same width.
@export var sheet: Texture2D:
	set(value):
		sheet = value
		_setup()
## How many frames are in `sheet`. 1 = a still picture, shown whole.
@export var frame_count := 4:
	set(value):
		frame_count = value
		_setup()
## How long (seconds) each frame shows before the next.
@export var frame_time := 0.3

## Each sheet's frames (for each frame count), made once and shared by
## every window, so the player's light (PlayerLight) only has to measure each
## frame once.
static var _frames_by_sheet := {}

var _frames: Array[Texture2D] = []


func _ready() -> void:
	_setup()


## Works out the frames from `sheet` and `frame_count` (again whenever either
## changes, so the editor shows the change straight away).
func _setup() -> void:
	_frames = []
	if sheet == null or frame_count < 1:
		return
	if frame_count == 1:
		# A still picture: the whole sheet, uncut.
		_frames = [sheet]
	else:
		var key := [sheet, frame_count]
		if not _frames_by_sheet.has(key):
			# Cut into separate pictures: a light draws an AtlasTexture's
			# whole sheet, not just its region.
			var frames: Array[Texture2D] = []
			var img := sheet.get_image()
			var w := img.get_width() / frame_count
			for i in frame_count:
				var part := img.get_region(Rect2i(i * w, 0, w, img.get_height()))
				frames.append(ImageTexture.create_from_image(part))
			_frames_by_sheet[key] = frames
		_frames = _frames_by_sheet[key]
	_process(0.0)


func _process(_delta: float) -> void:
	if _frames.is_empty():
		return
	var i := int(Time.get_ticks_msec() / 1000.0 / frame_time) % _frames.size()
	if texture != _frames[i]:
		texture = _frames[i]
