class_name TimeDial
extends TextureRect
## The time of day dial in the top-right corner of the screen. Its pointer
## steps clockwise round the dial, one frame of art/overlay/time_dial_full.png
## per frame of the day (see DayClock, which keeps the time; the Clock
## settings on the Game node say how long a frame lasts).

const SHEET := preload("res://art/overlay/time_dial_full.png")
## Gap between the dial and the top and right edges of the screen (screen px).
const EDGE_GAP := 16.0

var _atlas := AtlasTexture.new()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	# The sheet is already exported at the HUD's 3x scale, so show it 1:1.
	var frame_size := Vector2(SHEET.get_width() / float(DayClock.FRAME_COUNT), SHEET.get_height())
	_atlas.atlas = SHEET
	_atlas.region = Rect2(Vector2.ZERO, frame_size)
	texture = _atlas
	size = frame_size
	set_anchors_preset(PRESET_TOP_RIGHT)
	position = Vector2(get_parent_area_size().x - frame_size.x - EDGE_GAP, EDGE_GAP)
	DayClock.start_if_needed()
	_process(0.0)


func _process(_delta: float) -> void:
	_atlas.region.position.x = DayClock.frame() * _atlas.region.size.x
