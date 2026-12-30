class_name GloveBoxMenu
extends SlotWindow
## The glove box's window (see GloveBox), laid out like a chest in Minecraft:
## the glove box's slots, then her inventory, then her toolbar. Items move as
## they do in the inventory window (see SlotWindow), except that things only
## come OUT of the glove box:
##   - While anything is on the pointer the glove box's slots are greyed out
##     and do nothing.
##   - Something picked up from the glove box can only be put on an empty slot
##     or a matching stack, not swapped with another item.
##   - It can't be picked up at all unless there's room for it.
##   - Shift + click sends it to the first free slot, toolbar first, and 1-9
##     to that toolbar slot if it's empty.
## Closing the window with a glove box item on the pointer puts it in the
## first free slot. I or Esc (B on a controller) closes it.

## How many rows of the glove box show at once. With more items than that, the
## grid scrolls.
const MAX_ROWS := 5
## The glove box's slots are numbered on from her own: this is its first.
const FIRST := Player.INVENTORY_SIZE
## Drawn over the glove box's slots while they can't be used.
const GREYED := Color(0.396, 0.278, 0.337, 0.45)

var _scroll: ScrollContainer
var _grid: GridContainer
var _box_buttons: Array[Button] = []


func _build() -> void:
	(content.get_parent() as PanelContainer).add_theme_stylebox_override("panel", _window_style())
	content.add_theme_constant_override("separation", 9)
	_add_header("Glove Box")
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	content.add_child(_scroll)
	_grid = _make_grid()
	_scroll.add_child(_grid)
	var title := _make_label("Inventory", 18)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.add_theme_color_override("font_color", INK)
	content.add_child(title)
	_add_own_slots()


func open(player: Player) -> void:
	_add_box_slots()
	_scroll.scroll_vertical = 0
	_open_slots(player)


## The glove box's slots come first, so a controller starts there.
func _focus_buttons() -> Array:
	return _box_buttons + _buttons.filter(func(b: Button) -> bool: return not b in _box_buttons)


## Makes sure there's a button for every slot (the glove box grows when it
## has to - see Game._pack_items).
func _add_box_slots() -> void:
	var count := Game.glove_box.slots.size()
	for i in range(_box_buttons.size(), count):
		var button := _make_item_slot(FIRST + i)
		_grid.add_child(button)
		_box_buttons.append(button)
	var rows := ceili(count / float(COLUMNS))
	var shown := mini(rows, MAX_ROWS)
	_scroll.custom_minimum_size.y = (shown * SLOT + (shown - 1) * GAP) * ART_SCALE


func _item_at(slot: int) -> ItemInstance:
	return Game.glove_box.get_item(slot - FIRST) if slot >= FIRST else super(slot)


func _click(slot: int) -> void:
	if slot >= FIRST:
		var item := _item_at(slot)
		if item:
			_pick_up_from_box(slot, item.count)
	elif held and held_from < 0 and _item_at(slot) and not _fits_onto(_item_at(slot)):
		_block()  # (no swapping while holding something from the glove box)
	else:
		super(slot)


func _right_click(slot: int) -> void:
	if slot < FIRST:
		super(slot)
		return
	var item := _item_at(slot)
	if item:
		_pick_up_from_box(slot, ceili(item.count / 2.0))


func _quick_move(slot: int) -> void:
	if slot < FIRST:
		super(slot)
		return
	var item := _item_at(slot)
	if item and _can_take(item):
		Game.glove_box.slots[slot - FIRST] = null
		_player.inventory.add_item(item)
		_changed()


func _swap_with_toolbar(slot: int, toolbar_slot: int) -> void:
	if slot < FIRST:
		super(slot, toolbar_slot)
		return
	var item := _item_at(slot)
	if item == null:
		return
	if held or _item_at(toolbar_slot):
		_block()
		return
	Game.glove_box.slots[slot - FIRST] = null
	_player.inventory.put_back(item, toolbar_slot)
	_changed()


## Puts `amount` of what's in the glove box's `slot` on the pointer.
func _pick_up_from_box(slot: int, amount: int) -> void:
	var item := _item_at(slot)
	var taken := item
	if held == null and amount < item.count:
		taken = item.split(amount)
		if not _can_take(taken):
			item.count += amount
			return
	elif _can_take(item):
		Game.glove_box.slots[slot - FIRST] = null
	else:
		return
	held = taken
	held.holder = _player
	held_from = -1  # it can't go back
	_changed()


## True if `item` can be taken out: nothing on the pointer, and she has room
## for all of it. If not, says so.
func _can_take(item: ItemInstance) -> bool:
	if held:
		_block()
		return false
	if not _player.inventory.has_room_for(item):
		_block("Your inventory is full")
		return false
	return true


func _draw_slot(button: Button, slot: int) -> void:
	super(button, slot)
	if slot >= FIRST and held:
		button.draw_rect(Rect2(Vector2.ZERO, button.size), GREYED)
