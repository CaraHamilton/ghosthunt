class_name HomePicker
extends CanvasLayer
## The screen for choosing where a caught ghost lives (see
## Game.settle_ghost): a view of the home plot centred on one ghost home, with
## the question at the top and a button with that home's name at the bottom.
## With more than one home to choose from, an arrow next to the button moves
## on to the next. There's no way out but choosing.

## Sent when the player presses the home's button.
signal chosen(home: GhostHome)

## How long (s) the view takes to glide to the next home.
const GLIDE_TIME := 0.4
## How close the camera is (3 = the same as the rest of the game).
const ZOOM := 3.0
const TEXT_COLOR := Color(0.86, 0.8, 0.68)

var _homes: Array[GhostHome] = []
var _index := 0
var _camera: Camera2D
var _home_button: Button
var _buttons: Array[Button] = []
var _glide: Tween


## Call before adding it to the scene. `homes` are the ones with space.
func setup(type: GhostBehavior.Type, homes: Array[GhostHome]) -> void:
	_homes = homes
	layer = 50  # over the game, under the door fade
	var screen := Control.new()
	screen.theme = MenuWindow.PIXEL_THEME
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(screen)

	var question := Label.new()
	question.text = "Where should the %s live?" % GhostBehavior.type_name(type)
	question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	question.add_theme_font_size_override("font_size", 27)
	question.add_theme_color_override("font_color", TEXT_COLOR)
	# A dark strip behind it, so it reads over anything on the plot.
	var strip := StyleBoxFlat.new()
	strip.bg_color = Color(0.1, 0.07, 0.11, 0.85)
	strip.content_margin_top = 14.0
	strip.content_margin_bottom = 14.0
	question.add_theme_stylebox_override("normal", strip)
	question.set_anchors_preset(Control.PRESET_TOP_WIDE)
	screen.add_child(question)

	_home_button = _make_button(screen, 320.0, -160.0)
	_home_button.pressed.connect(func() -> void: chosen.emit(_homes[_index]))
	if homes.size() > 1:
		var next := _make_button(screen, 56.0, 172.0)
		next.draw.connect(_draw_arrow.bind(next))
		next.pressed.connect(_show_next)

	_camera = Camera2D.new()
	_camera.zoom = Vector2(ZOOM, ZOOM)
	add_child(_camera)


## A button along the bottom of the screen, its left edge `left` px from the
## middle.
func _make_button(screen: Control, width: float, left: float) -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 27)
	button.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	button.offset_left = left
	button.offset_right = left + width
	button.offset_top = -96.0
	button.offset_bottom = -40.0
	screen.add_child(button)
	_buttons.append(button)
	return button


## The arrow on the "next home" button, drawn at the art's scale (3 px a
## pixel): the pixel font has no arrow.
func _draw_arrow(button: Button) -> void:
	const PIXEL := 3.0
	var tip := (button.size / 2.0).floor() + Vector2(2, 0) * PIXEL
	for i in 5:
		var column := Rect2(tip - Vector2(i * PIXEL, (i + 0.5) * PIXEL), Vector2(PIXEL, (2 * i + 1) * PIXEL))
		button.draw_rect(column, TEXT_COLOR)


func _ready() -> void:
	_home_button.text = _homes[_index].home_name
	# In the world, not on this screen layer.
	_camera.custom_viewport = get_viewport()
	_camera.global_position = _middle_of(_homes[_index])
	_camera.make_current()
	if Controls.using_gamepad:
		Controls.focus_first(_buttons)


func _show_next() -> void:
	_index = (_index + 1) % _homes.size()
	_home_button.text = _homes[_index].home_name
	if _glide:
		_glide.kill()
	_glide = create_tween().set_trans(Tween.TRANS_SINE)
	_glide.tween_property(_camera, "global_position", _middle_of(_homes[_index]), GLIDE_TIME)


func _middle_of(home: GhostHome) -> Vector2:
	return home.get_art_rect().get_center()


func _input(event: InputEvent) -> void:
	if Controls.wants_focus(event, _buttons):
		Controls.focus_first(_buttons)
		get_viewport().set_input_as_handled()
