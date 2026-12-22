class_name GloveBoxMenu
extends MenuWindow
## The glove box's window (see GloveBox), laid out like a chest in Stardew
## Valley: a grid of slots right above the toolbar, in the same style.
## Clicking an item moves it (the whole stack) into the toolbar. Items only
## come out: nothing can be put in. With a full toolbar the item stays and
## the toolbar flashes red. The name of the item under the mouse shows at the
## top. Close with Esc (B on a controller); on a controller the D-pad moves
## between the slots and A takes. (The window itself - and freezing the
## player - is MenuWindow.)

## Slots per row, like the toolbar's.
const COLUMNS := 9
## How many rows show at once. With more items than that, the grid scrolls.
const MAX_ROWS := 5
## Size of a slot's box, the gap between two, and an item's icon, in the
## art's own px (drawn ART_SCALE times bigger, like the toolbar).
const SLOT := 20.0
const GAP := 2.0
const ICON := 16.0
const ART_SCALE := 3.0
## How far (px) the window's bottom is from the bottom of the screen: just
## above the toolbar.
const BOTTOM := 116.0
const SELECT := preload("res://art/overlay/toolbar_select.png")

## The toolbar art's colours.
const FRAME := Color("423039")
const FRAME_INNER := Color("654756")
const FILL := Color("ada0a6")
const SHADE := Color("9c8c93")
const LIGHT := Color("bdb0b6")
const INK := Color("583a49")

var _name_label: Label
var _scroll: ScrollContainer
var _grid: GridContainer
var _toolbar_opacity := 1.0
var _flash: Tween


func _build() -> void:
	# Sits on top of the toolbar and grows upwards, not mid-screen.
	set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	offset_top = -BOTTOM
	offset_bottom = -BOTTOM
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	var style := StyleBoxFlat.new()
	style.bg_color = FILL
	style.border_color = FRAME_INNER
	style.set_border_width_all(6)
	style.shadow_color = FRAME  # the dark outer edge
	style.shadow_size = 3
	style.anti_aliasing = false
	style.set_content_margin_all(12)
	(content.get_parent() as PanelContainer).add_theme_stylebox_override("panel", style)

	content.add_theme_constant_override("separation", 9)
	var header := HBoxContainer.new()
	content.add_child(header)
	var title := _make_label("Glove Box", 18)
	title.add_theme_color_override("font_color", INK)
	header.add_child(title)
	_name_label = _make_label("", 18)
	_name_label.add_theme_color_override("font_color", INK)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_name_label)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	content.add_child(_scroll)
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", int(GAP * ART_SCALE))
	_grid.add_theme_constant_override("v_separation", int(GAP * ART_SCALE))
	_scroll.add_child(_grid)


func open(player: Player) -> void:
	_add_slots()
	_name_label.text = ""
	_scroll.scroll_vertical = 0
	# The toolbar is part of the window for now: solid, not see-through.
	var toolbar := Game.current.toolbar
	_toolbar_opacity = toolbar.background_opacity
	toolbar.background_opacity = 1.0
	_show_for(player)


func _on_closed() -> void:
	Game.current.toolbar.background_opacity = _toolbar_opacity


## Makes sure there's a button for every slot (the glove box grows when it
## has to - see Game.stash_in_glove_box).
func _add_slots() -> void:
	var count := Game.glove_box.slots.size()
	for i in range(_buttons.size(), count):
		var button := _make_button("", Vector2.ONE * SLOT * ART_SCALE, 18, _on_slot_pressed.bind(i))
		for state in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		button.draw.connect(_draw_slot.bind(button, i))
		button.mouse_entered.connect(_show_name.bind(i))
		button.mouse_exited.connect(_show_name.bind(-1))
		button.focus_entered.connect(_show_name.bind(i))
		_grid.add_child(button)
	for button in _buttons:
		button.queue_redraw()
	var rows := ceili(count / float(COLUMNS))
	var shown := mini(rows, MAX_ROWS)
	_scroll.custom_minimum_size.y = (shown * SLOT + (shown - 1) * GAP) * ART_SCALE


func _show_name(slot: int) -> void:
	var item := Game.glove_box.get_item(slot)
	_name_label.text = item.display_name if item else ""


## One slot, drawn like the toolbar's, with its item (and how many).
func _draw_slot(button: Button, slot: int) -> void:
	var px := ART_SCALE
	var box := Rect2(Vector2.ZERO, Vector2.ONE * SLOT * px)
	button.draw_rect(box, FILL)
	button.draw_rect(Rect2(0, 0, box.size.x, px), LIGHT)
	button.draw_rect(Rect2(box.size.x - px, 0, px, box.size.y), LIGHT)
	button.draw_rect(Rect2(0, 0, px, box.size.y), SHADE)
	button.draw_rect(Rect2(0, box.size.y - px, box.size.x - px, px), SHADE)
	var item := Game.glove_box.get_item(slot)
	if item:
		item.draw_icon(button, box.grow(-(SLOT - ICON) / 2.0 * px))
		if item.count > 1:
			Game.current.toolbar.draw_count(button, item.count, box.end - Vector2.ONE * px)
	if button.is_hovered() or button.has_focus():
		# (A little smaller than the toolbar's, so the scroll area doesn't cut it.)
		button.draw_texture_rect(SELECT, box, false)


## Moves the item in `slot` into the toolbar, if there's room.
func _on_slot_pressed(slot: int) -> void:
	var item := Game.glove_box.get_item(slot)
	if item == null:
		return
	if _player.inventory.add_item(item):
		Game.glove_box.slots[slot] = null  # (the same item is in the toolbar now)
		Sfx.play("tools/pick_up")
	else:
		# Full. (Part of a stack may still have topped up one she has.)
		_flash_toolbar()
		Sfx.play("ui/blocked")
	_buttons[slot].queue_redraw()
	_show_name(slot)


func _flash_toolbar() -> void:
	var toolbar := Game.current.toolbar
	if _flash:
		_flash.kill()
	toolbar.modulate = Color(1.0, 0.45, 0.45)
	_flash = create_tween()
	_flash.tween_property(toolbar, "modulate", Color.WHITE, 0.3)
