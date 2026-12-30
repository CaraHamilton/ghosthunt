class_name SlotWindow
extends MenuWindow
## The base for windows made of item slots, in the toolbar's style: the glove
## box (GloveBoxMenu) and the inventory (InventoryMenu). It has the shared
## sizes and colours, draws a slot, and lets a controller's stick (or D-pad)
## be held to keep moving from slot to slot.

## How long (s) the stick is held before it starts moving on by itself, and
## then how long each next slot takes. Lower = faster.
const HOLD_DELAY := 0.35
const HOLD_STEP := 0.1
## The direction actions, and the side of a slot each moves to.
const DIRECTIONS := {&"ui_left": SIDE_LEFT, &"ui_right": SIDE_RIGHT, &"ui_up": SIDE_TOP, &"ui_down": SIDE_BOTTOM}

## Slots per row, like the toolbar's.
const COLUMNS := 9
## Size of a slot's box, the gap between two, and an item's icon, in the
## art's own px (drawn ART_SCALE times bigger, like the toolbar).
const SLOT := 20.0
const GAP := 2.0
const ICON := 16.0
const ART_SCALE := 3.0
const SELECT := preload("res://art/overlay/toolbar_select.png")

## The toolbar art's colours.
const FRAME := Color("423039")
const FRAME_INNER := Color("654756")
const FILL := Color("ada0a6")
const SHADE := Color("9c8c93")
const LIGHT := Color("bdb0b6")
const INK := Color("583a49")

## The name of the item under the mouse, top right (see _add_header).
var _name_label: Label
## The direction (from DIRECTIONS) being held, or empty, and the time (s)
## until it moves on.
var _held_direction := &""
var _hold_left := 0.0


func _process(delta: float) -> void:
	super(delta)
	if visible and Controls.using_gamepad:
		_repeat_direction(delta)
	else:
		_held_direction = &""


## Moves on to the next slot while a direction stays held. (Godot does the
## first move itself, when it's pressed.) It stops at the edge of the window.
func _repeat_direction(delta: float) -> void:
	if _held_direction == &"" or not Input.is_action_pressed(_held_direction):
		_held_direction = &""
		for direction: StringName in DIRECTIONS:
			if Input.is_action_pressed(direction):
				_held_direction = direction
				_hold_left = HOLD_DELAY
		return
	_hold_left -= delta
	if _hold_left > 0.0:
		return
	_hold_left = HOLD_STEP
	var focused := get_viewport().gui_get_focus_owner()
	if focused == null or not focused in _focus_buttons():
		return
	var next := focused.find_valid_focus_neighbor(DIRECTIONS[_held_direction])
	if next:
		next.grab_focus()


## The window's look: the toolbar's fill and frame.
func _window_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = FILL
	style.border_color = FRAME_INNER
	style.set_border_width_all(6)
	style.shadow_color = FRAME  # the dark outer edge
	style.shadow_size = 3
	style.anti_aliasing = false
	style.set_content_margin_all(12)
	return style


## Adds the top line to `content`: `title` on the left, _name_label on the
## right.
func _add_header(title: String) -> void:
	var header := HBoxContainer.new()
	content.add_child(header)
	var label := _make_label(title, 18)
	label.add_theme_color_override("font_color", INK)
	header.add_child(label)
	_name_label = _make_label("", 18)
	_name_label.add_theme_color_override("font_color", INK)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_name_label)


## A grid for slots, COLUMNS wide, spaced like the toolbar's.
func _make_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", int(GAP * ART_SCALE))
	grid.add_theme_constant_override("v_separation", int(GAP * ART_SCALE))
	return grid


## An empty button the size of a slot (its looks are drawn by _draw_box).
func _make_slot(on_pressed: Callable) -> Button:
	var button := _make_button("", Vector2.ONE * SLOT * ART_SCALE, 18, on_pressed)
	for state in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	return button


## Draws a slot's empty box on its `button`.
func _draw_box(button: Button) -> void:
	var px := ART_SCALE
	var box := Rect2(Vector2.ZERO, Vector2.ONE * SLOT * px)
	button.draw_rect(box, FILL)
	button.draw_rect(Rect2(0, 0, box.size.x, px), LIGHT)
	button.draw_rect(Rect2(box.size.x - px, 0, px, box.size.y), LIGHT)
	button.draw_rect(Rect2(0, 0, px, box.size.y), SHADE)
	button.draw_rect(Rect2(0, box.size.y - px, box.size.x - px, px), SHADE)


## Draws `item` (null = nothing) and how many in a slot whose box is `box` on
## `canvas`.
func _draw_item(canvas: CanvasItem, item: ItemInstance, box: Rect2) -> void:
	if item == null:
		return
	item.draw_icon(canvas, box.grow(-(SLOT - ICON) / 2.0 * ART_SCALE))
	if item.count > 1:
		Game.current.toolbar.draw_count(canvas, item.count, box.end - Vector2.ONE * ART_SCALE)
