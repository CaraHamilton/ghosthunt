class_name GloveBoxMenu
extends SlotWindow
## The glove box's window (see GloveBox), laid out like a chest in Stardew
## Valley: a grid of slots right above the toolbar, in the same style.
## Clicking an item moves it (the whole stack) into the toolbar, or the
## inventory if the toolbar is full. Items only come out: nothing can be put
## in. With both full the item stays and the toolbar flashes red. The name of
## the item under the mouse shows at the top. Close with Esc (B on a controller); on a controller the D-pad moves
## between the slots and A takes. (The window itself - and freezing the
## player - is MenuWindow; the slots' look is SlotWindow.)

## How many rows show at once. With more items than that, the grid scrolls.
const MAX_ROWS := 5
## How far (px) the window's bottom is from the bottom of the screen: just
## above the toolbar.
const BOTTOM := 116.0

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
	(content.get_parent() as PanelContainer).add_theme_stylebox_override("panel", _window_style())

	content.add_theme_constant_override("separation", 9)
	_add_header("Glove Box")

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	content.add_child(_scroll)
	_grid = _make_grid()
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
## has to - see Game._pack_items).
func _add_slots() -> void:
	var count := Game.glove_box.slots.size()
	for i in range(_buttons.size(), count):
		var button := _make_slot(_on_slot_pressed.bind(i))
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
	var box := Rect2(Vector2.ZERO, Vector2.ONE * SLOT * ART_SCALE)
	_draw_box(button)
	_draw_item(button, Game.glove_box.get_item(slot), box)
	if button.is_hovered() or button.has_focus():
		# (A little smaller than the toolbar's, so the scroll area doesn't cut it.)
		button.draw_texture_rect(SELECT, box, false)


## Moves the item in `slot` into the toolbar (or the inventory), if there's
## room.
func _on_slot_pressed(slot: int) -> void:
	var item := Game.glove_box.get_item(slot)
	if item == null:
		return
	var note := ""
	if _player.inventory.add_item(item):
		Game.glove_box.slots[slot] = null  # (the same item is in the toolbar now)
		Sfx.play("tools/pick_up")
		if _player.inventory.slots.find(item) >= Player.TOOLBAR_SLOTS:
			note = "Put in your inventory"  # (out of sight from here)
	else:
		# Full. (Part of a stack may still have topped up one she has.)
		_flash_toolbar()
		Sfx.play("ui/blocked")
	_buttons[slot].queue_redraw()
	_show_name(slot)
	if note:
		_name_label.text = note


func _flash_toolbar() -> void:
	var toolbar := Game.current.toolbar
	if _flash:
		_flash.kill()
	toolbar.modulate = Color(1.0, 0.45, 0.45)
	_flash = create_tween()
	_flash.tween_property(toolbar, "modulate", Color.WHITE, 0.3)
