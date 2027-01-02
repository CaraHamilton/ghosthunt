class_name SlotWindow
extends MenuWindow
## The base for windows made of item slots, in the journal page's colours: the glove
## box (GloveBoxMenu) and the inventory (InventoryMenu). It has the shared
## sizes and colours, her own slots, and moving items between them.
##
## Items move like in Minecraft. With the mouse:
##   Left click         picks up the stack (it follows the pointer), puts it
##                      down, adds it to a matching stack, or swaps it with
##                      what's in the slot
##   Right click        picks up half the stack, or puts one down
##   Shift + left click jumps the stack between the inventory and the toolbar
##   1-9                swaps the slot under the pointer with that toolbar slot
## On a controller: the D-pad or left stick moves between slots (hold it to
## keep going), A is left click, X is right click and Y is Shift + click.
##
## An item still on the pointer when the window closes goes back where it was
## picked up. I or Esc (B on a controller) closes the window.
##
## Slots are numbered as in her inventory: the toolbar's first, then the rest.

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
## The toolbar's art, for the boxes of its nine slots (with their numbers).
const BAR := preload("res://art/overlay/toolbar.png")
const SELECT := preload("res://art/overlay/toolbar_select.png")

## The windows' colours, read from the toolbar's art (BAR) when the game
## starts, so recolouring the toolbar recolours these windows too. Keep the
## journal page and the menu's tabs (art/overlay/journal_page.png,
## art/menu/tabs.png) the same colours, so they all match.
## The border: a dark line, a purple one and a dark one, each 1 art px.
static var frame_color := _bar_color(0, 0)
static var frame_inner_color := _bar_color(1, 1)
## The page itself, and a slot's darker (left, bottom) and lighter (top,
## right) edges on it.
static var fill_color := _bar_color(3, 3)
static var shade_color := _bar_color(4, 12)
static var light_color := _bar_color(12, 4)
## Text.
const INK := Color("583a49")

## The item (stack) on the pointer, or null. It isn't in the inventory
## meanwhile.
var held: ItemInstance
## The slot `held` was picked up from, or -1 if it came out of the glove box.
var held_from := -1

## The name of the item under the mouse, top right (see _add_header).
var _name_label: Label
## The direction (from DIRECTIONS) being held, or empty, and the time (s)
## until it moves on.
var _held_direction := &""
var _hold_left := 0.0
## Draws `held`, on top of everything.
var _pointer: Control
## Where the mouse last was.
var _mouse := Vector2.ZERO


## Subclasses' open() calls this: shows the window, and hides the toolbar at
## the bottom of the screen, as its slots are in the window.
func _open_slots(player: Player) -> void:
	_show_for(player)
	player.inventory.changed.connect(_refresh)
	Game.current.toolbar.visible = false
	_refresh()


func close() -> void:
	if not visible:
		return
	_put_back_held()
	if is_instance_valid(_player):
		_player.inventory.changed.disconnect(_refresh)
	Controls.drop_focus(_focus_buttons())
	Game.current.toolbar.visible = true
	super()


## Adds her inventory's slots to `content`, and under them her toolbar's.
func _add_own_slots() -> void:
	var backpack := _make_grid()
	content.add_child(backpack)
	var gap := Control.new()
	gap.custom_minimum_size.y = 3
	content.add_child(gap)
	var toolbar_row := _make_grid()
	content.add_child(toolbar_row)
	for i in range(Player.TOOLBAR_SLOTS, Player.INVENTORY_SIZE):
		backpack.add_child(_make_item_slot(i))
	for i in Player.TOOLBAR_SLOTS:
		toolbar_row.add_child(_make_item_slot(i))

	_pointer = Control.new()
	_pointer.top_level = true
	_pointer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pointer.draw.connect(_draw_held)
	add_child(_pointer)


func _process(delta: float) -> void:
	super(delta)
	if visible and Controls.using_gamepad:
		_repeat_direction(delta)
	else:
		_held_direction = &""
	if not visible or held == null:
		return
	var focused := _pointed_slot()
	if Controls.using_gamepad and focused >= 0:
		# Hangs off the slot's corner, so what's in it still shows.
		_pointer.global_position = _button_of(focused).get_global_rect().end
	else:
		_pointer.global_position = _mouse


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouse:
		_mouse = event.position
	if event.is_action_pressed("open_journal"):
		close()
	elif not _slot_shortcut(event):
		super(event)
		return
	get_viewport().set_input_as_handled()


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


## The colour of BAR's pixel at (`x`, `y`), counted in Aseprite pixels.
static func _bar_color(x: int, y: int) -> Color:
	var img := BAR.get_image()
	var export_scale := img.get_width() / 204  # (the bar is 204 wide in Aseprite)
	return img.get_pixel(x * export_scale, y * export_scale)


## The window's look: the journal page's light yellow in its purple border.
func _window_style() -> StyleBox:
	# A small picture of the border, stretched in the middle to fit.
	var px := int(ART_SCALE)
	var img := Image.create(7 * px, 7 * px, false, Image.FORMAT_RGBA8)
	img.fill(frame_color)
	img.fill_rect(Rect2i(px, px, 5 * px, 5 * px), frame_inner_color)
	img.fill_rect(Rect2i(2 * px, 2 * px, 3 * px, 3 * px), frame_color)
	img.fill_rect(Rect2i(3 * px, 3 * px, px, px), fill_color)
	var style := StyleBoxTexture.new()
	style.texture = ImageTexture.create_from_image(img)
	style.set_texture_margin_all(3 * px)
	style.set_content_margin_all(15)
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
	button.draw_rect(box, fill_color)
	button.draw_rect(Rect2(0, 0, box.size.x, px), light_color)
	button.draw_rect(Rect2(box.size.x - px, 0, px, box.size.y), light_color)
	button.draw_rect(Rect2(0, 0, px, box.size.y), shade_color)
	button.draw_rect(Rect2(0, box.size.y - px, box.size.x - px, px), shade_color)


## Draws `item` (null = nothing) and how many in a slot whose box is `box` on
## `canvas`.
func _draw_item(canvas: CanvasItem, item: ItemInstance, box: Rect2) -> void:
	if item == null:
		return
	item.draw_icon(canvas, box.grow(-(SLOT - ICON) / 2.0 * ART_SCALE))
	if item.count > 1:
		Game.current.toolbar.draw_count(canvas, item.count, box.end - Vector2.ONE * ART_SCALE)


## Slot `i`'s button. The mouse is read in _on_slot_input, for its right
## button and Shift, so `pressed` only comes from a controller's A.
func _make_item_slot(i: int) -> Button:
	var button := _make_slot(_click.bind(i))
	button.button_mask = 0
	button.set_meta("slot", i)
	button.gui_input.connect(_on_slot_input.bind(i))
	button.draw.connect(_draw_slot.bind(button, i))
	for changed: Signal in [button.mouse_entered, button.mouse_exited, button.focus_entered, button.focus_exited]:
		changed.connect(_refresh)
	return button


## The buttons that act on the slot pointed at: 1-9, and X and Y on a
## controller. Returns false if `event` isn't one.
func _slot_shortcut(event: InputEvent) -> bool:
	var slot := _pointed_slot()
	if slot < 0:
		return false
	if event is InputEventJoypadButton:
		if event.is_action_pressed("use_tool"):
			_right_click(slot)
			return true
		if event.is_action_pressed("place_item"):
			_quick_move(slot)
			return true
		return false
	for i in Player.TOOLBAR_SLOTS:
		if event.is_action_pressed("tool_slot_%d" % (i + 1)):
			_swap_with_toolbar(slot, i)
			return true
	return false


func _on_slot_input(event: InputEvent, slot: int) -> void:
	if not (event is InputEventMouseButton and event.pressed):
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		if event.shift_pressed:
			_quick_move(slot)
		else:
			_click(slot)
		accept_event()
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		_right_click(slot)
		accept_event()


# --- Moving items -------------------------------------------------------------

## Left click: picks up, puts down, tops up or swaps the whole stack.
func _click(slot: int) -> void:
	var slots := _player.inventory.slots
	var there := slots[slot]
	if held == null:
		if there == null:
			return
		held = there
		held_from = slot
		slots[slot] = null
	elif there and _fits_onto(there):
		_move_onto(there, held.count)
	elif there and not _player.inventory.has_room_for(there):
		_block()  # (holding half a stack with every slot full: no room to swap)
		return
	else:
		# (Puts it down on an empty slot, as `there` is null then. After a swap
		# held_from stays: that's the slot that's free now.)
		slots[slot] = held
		held = there
	_changed()


## Right click: picks up half (the bigger half), or puts one down.
func _right_click(slot: int) -> void:
	var slots := _player.inventory.slots
	var there := slots[slot]
	if held == null and there and there.count > 1:
		held = there.split(ceili(there.count / 2.0))
		held.holder = _player
		held_from = slot
	elif held and held.count > 1 and there == null:
		slots[slot] = held.split(1)
		slots[slot].holder = _player
	elif held and there and _fits_onto(there):
		_move_onto(there, 1)
	else:
		_click(slot)  # just the one, or something else there: the same as left
		return
	_changed()


## True if some of what's held can be added to the stack `there`.
func _fits_onto(there: ItemInstance) -> bool:
	return there.can_stack_with(held) and there.count < there.data.max_stack


## Moves up to `amount` of what's held onto the matching stack `there`.
func _move_onto(there: ItemInstance, amount: int) -> void:
	var moved := mini(amount, there.data.max_stack - there.count)
	there.count += moved
	held.count -= moved
	if held.count == 0:
		held = null


## Shift + click: the stack jumps to the other part - from the toolbar to the
## inventory or back. It tops up matching stacks there, then takes the first
## empty slot. With no room it stays.
func _quick_move(slot: int) -> void:
	var slots := _player.inventory.slots
	var item := slots[slot]
	if held or item == null:
		return
	var others := range(Player.TOOLBAR_SLOTS, Player.INVENTORY_SIZE) if slot < Player.TOOLBAR_SLOTS \
		else range(Player.TOOLBAR_SLOTS)
	var before := item.count
	for i: int in others:
		if slots[i] and slots[i].can_stack_with(item):
			var moved := mini(item.count, item.data.max_stack - slots[i].count)
			slots[i].count += moved
			item.count -= moved
	if item.count == 0:
		slots[slot] = null
	else:
		for i: int in others:
			if slots[i] == null:
				slots[i] = item
				slots[slot] = null
				break
	if slots[slot] == item and item.count == before:
		_block()
		return
	_changed()


## 1-9: swaps what's in `slot` with toolbar slot `toolbar_slot`.
func _swap_with_toolbar(slot: int, toolbar_slot: int) -> void:
	var slots := _player.inventory.slots
	if held or slot == toolbar_slot or (slots[slot] == null and slots[toolbar_slot] == null):
		return
	var item := slots[slot]
	slots[slot] = slots[toolbar_slot]
	slots[toolbar_slot] = item
	_changed()


## Puts what's held back where it was picked up, or in the first free slot if
## that's taken. (There's always one; if not, the glove box keeps it safe.)
func _put_back_held() -> void:
	if held == null:
		return
	var item := held
	held = null
	if not _player.inventory.put_back(item, held_from):
		Game.current.add_to_glove_box(item)
	_refresh()


func _changed() -> void:
	Sfx.play("ui/select_slot")
	_player.inventory.changed.emit()  # (refreshes this window too)


## Can't do that: a sound, and `note` (if any) where the item's name goes, until
## the pointer moves on.
func _block(note := "") -> void:
	Sfx.play("ui/blocked")
	if note:
		_name_label.text = note


# --- Looks ----------------------------------------------------------------------

## What's in `slot`.
func _item_at(slot: int) -> ItemInstance:
	return _player.inventory.get_item(slot)


## The slot under the mouse (on a controller: the focused one), or -1.
func _pointed_slot() -> int:
	for button in _buttons:
		if button.has_focus() if Controls.using_gamepad else button.is_hovered():
			return button.get_meta("slot")
	return -1


func _button_of(slot: int) -> Button:
	for button in _buttons:
		if button.get_meta("slot") == slot:
			return button
	return null


func _refresh() -> void:
	if _player == null:
		return
	var item := held
	if item == null and _pointed_slot() >= 0:
		item = _item_at(_pointed_slot())
	_name_label.text = item.display_name if item else ""
	for button in _buttons:
		button.queue_redraw()
	_pointer.queue_redraw()


func _draw_slot(button: Button, slot: int) -> void:
	if _player == null:
		return
	var box := Rect2(Vector2.ZERO, Vector2.ONE * SLOT * ART_SCALE)
	if slot < Player.TOOLBAR_SLOTS:
		button.draw_texture_rect_region(BAR, box, Game.current.toolbar.slot_source(slot))
	else:
		_draw_box(button)
	_draw_item(button, _item_at(slot), box)
	if slot == _pointed_slot():
		button.draw_texture_rect(SELECT, box, false)


## What's held, centred on the pointer.
func _draw_held() -> void:
	_draw_item(_pointer, held, Rect2(-Vector2.ONE * SLOT * ART_SCALE / 2.0, Vector2.ONE * SLOT * ART_SCALE))
