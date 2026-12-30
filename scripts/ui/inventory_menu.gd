class_name InventoryMenu
extends SlotWindow
## The window I (B on a controller) opens, with two tabs along the top:
##   Inventory  her inventory slots and, under them, her toolbar. It always
##              opens on this one.
##   Journal    the journal page (JournalPanel).
## I or Esc (B on a controller) closes it.
##
## Items move like in Minecraft. With the mouse:
##   Left click         picks up the stack (it follows the pointer), puts it
##                      down, adds it to a matching stack, or swaps it with
##                      what's in the slot
##   Right click        picks up half the stack, or puts one down
##   Shift + left click jumps the stack between the inventory and the toolbar
##   1-9                swaps the slot under the pointer with that toolbar slot
## On a controller: the D-pad or left stick moves between slots (hold it to
## keep going, see SlotWindow), A is left click, X is right
## click, Y is Shift + click, and LB / RB change tab.
##
## An item still on the pointer when the window closes goes back where it was
## picked up. The game keeps running while it's open (the ghost too).

enum Page { INVENTORY, JOURNAL }

const PAGE_NAMES := {Page.INVENTORY: "Inventory", Page.JOURNAL: "Journal"}
## Size of a tab (px).
const TAB_SIZE := Vector2(150, 36)
## The space both pages sit in (px): the journal page's height, with room for
## the tabs above. The same amount is left free below, so the page itself is
## in the middle of the screen.
const PAGE_HEIGHT := 504.0
const FRAME_WIDTH := 640.0
const TAB_ROOM := 42.0
## The toolbar's art, for the boxes of its nine slots (with their numbers).
const BAR := preload("res://art/overlay/toolbar.png")

## The item (stack) on the pointer, or null. It isn't in the inventory
## meanwhile.
var held: ItemInstance
## The slot `held` was picked up from.
var held_from := -1

var _page := Page.INVENTORY
var _journal: JournalPanel
var _frame: Control
var _panel: PanelContainer
var _tabs := {}   # Page -> Button
## Draws `held`, on top of everything.
var _pointer: Control
## Where the mouse last was.
var _mouse := Vector2.ZERO


func _build() -> void:
	_frame = Control.new()
	_frame.custom_minimum_size = Vector2(FRAME_WIDTH, PAGE_HEIGHT + 2.0 * TAB_ROOM)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame)
	_panel = content.get_parent() as PanelContainer
	_panel.add_theme_stylebox_override("panel", _window_style())
	_panel.reparent(_frame, false)

	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.size = Vector2(FRAME_WIDTH, TAB_SIZE.y)
	_frame.add_child(tabs)
	for page: Page in PAGE_NAMES:
		# (Not _make_button: the D-pad only moves between the slots.)
		var tab := Button.new()
		tab.text = PAGE_NAMES[page]
		tab.custom_minimum_size = TAB_SIZE
		tab.focus_mode = Control.FOCUS_NONE
		tab.add_theme_font_size_override("font_size", 18)
		tab.pressed.connect(show_page.bind(page))
		tabs.add_child(tab)
		_tabs[page] = tab

	content.add_theme_constant_override("separation", 9)
	_add_header("")  # (just the item's name: the tab says Inventory)
	var backpack := _make_grid()
	content.add_child(backpack)
	var gap := Control.new()
	gap.custom_minimum_size.y = 3
	content.add_child(gap)
	var toolbar_row := _make_grid()
	content.add_child(toolbar_row)
	for i in range(Player.TOOLBAR_SLOTS, Player.INVENTORY_SIZE):
		backpack.add_child(_make_inventory_slot(i))
	for i in Player.TOOLBAR_SLOTS:
		toolbar_row.add_child(_make_inventory_slot(i))

	_pointer = Control.new()
	_pointer.top_level = true
	_pointer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pointer.draw.connect(_draw_held)
	add_child(_pointer)


## Slot `i`'s button. The mouse is read in _on_slot_input, for its right
## button and Shift, so `pressed` only comes from a controller's A.
func _make_inventory_slot(i: int) -> Button:
	var button := _make_slot(_click.bind(i))
	button.button_mask = 0
	button.set_meta("slot", i)
	button.gui_input.connect(_on_slot_input.bind(i))
	button.draw.connect(_draw_slot.bind(button, i))
	for changed: Signal in [button.mouse_entered, button.mouse_exited, button.focus_entered, button.focus_exited]:
		changed.connect(_refresh)
	return button


## Called by Game once: takes in the journal page as the second tab.
func add_journal(journal: JournalPanel) -> void:
	_journal = journal
	var page_size := Vector2(journal.offset_right - journal.offset_left, PAGE_HEIGHT)
	# (Filling a space of its own keeps the page's size when its text wraps.)
	var space := Control.new()
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	space.position = Vector2((FRAME_WIDTH - page_size.x) / 2.0, TAB_ROOM)
	space.size = page_size
	_frame.add_child(space)
	journal.reparent(space, false)
	journal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func open(player: Player) -> void:
	_show_for(player)
	player.inventory.changed.connect(_refresh)
	show_page(Page.INVENTORY)


func show_page(page: Page) -> void:
	_put_back_held()
	Controls.drop_focus(_focus_buttons())
	_page = page
	_panel.visible = page == Page.INVENTORY
	_journal.visible = page == Page.JOURNAL
	_journal.refresh()
	# (Its slots are in the window.)
	Game.current.toolbar.visible = page != Page.INVENTORY
	for tab: Page in _tabs:
		_style_tab(_tabs[tab], tab == page)
	# In the middle, under the tabs, as big as its slots need.
	_panel.reset_size()
	_panel.position = Vector2((FRAME_WIDTH - _panel.size.x) / 2.0, TAB_ROOM)
	if Controls.using_gamepad:
		Controls.focus_first(_focus_buttons())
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


func _focus_buttons() -> Array:
	return _journal.focus_buttons() if _page == Page.JOURNAL else _buttons


## The open page's tab is the window's colour; the other is darker.
func _style_tab(tab: Button, is_open: bool) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var style := _window_style()
		style.set_content_margin_all(0)
		style.set_border_width_all(3)
		if not is_open:
			style.bg_color = LIGHT if state == "hover" else SHADE
		tab.add_theme_stylebox_override(state, style)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		tab.add_theme_color_override(state, INK if is_open else FRAME)


func _process(delta: float) -> void:
	super(delta)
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
	var handled := true
	if event.is_action_pressed("open_journal"):
		close()
	elif event is InputEventJoypadButton and event.is_action_pressed("next_tool") \
			or event is InputEventJoypadButton and event.is_action_pressed("prev_tool"):
		show_page(Page.JOURNAL if _page == Page.INVENTORY else Page.INVENTORY)
	else:
		handled = _page == Page.INVENTORY and _slot_shortcut(event)
	if handled:
		get_viewport().set_input_as_handled()
	else:
		super(event)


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
	elif there and there.can_stack_with(held) and there.count < there.data.max_stack:
		_move_onto(there, held.count)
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
	elif held and there and there.can_stack_with(held) and there.count < there.data.max_stack:
		_move_onto(there, 1)
	else:
		_click(slot)  # just the one, or something else there: the same as left
		return
	_changed()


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
		Sfx.play("ui/blocked")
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


## Puts what's held back where it was picked up. (If there's no room at all -
## half a stack was swapped with something - it goes in the glove box.)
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


# --- Looks ----------------------------------------------------------------------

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
		item = _player.inventory.get_item(_pointed_slot())
	_name_label.text = item.display_name if item else ""
	for button in _buttons:
		button.queue_redraw()
	_pointer.queue_redraw()


func _draw_slot(button: Button, slot: int) -> void:
	if _player == null:
		return
	var box := Rect2(Vector2.ZERO, Vector2.ONE * SLOT * ART_SCALE)
	if slot < Player.TOOLBAR_SLOTS:
		button.draw_texture_rect_region(BAR, box, Game.current.toolbar.slot_rect(slot))
	else:
		_draw_box(button)
	_draw_item(button, _player.inventory.get_item(slot), box)
	if slot == _pointed_slot():
		button.draw_texture_rect(SELECT, box, false)


## What's held, centred on the pointer.
func _draw_held() -> void:
	_draw_item(_pointer, held, Rect2(-Vector2.ONE * SLOT * ART_SCALE / 2.0, Vector2.ONE * SLOT * ART_SCALE))
