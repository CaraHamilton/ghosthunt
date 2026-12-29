class_name SavedItems
extends RefCounted
## What's in the player's toolbar and the trailer's glove box, slot by slot,
## and what she has set down on the home plot and in the trailer. Kept from
## scene to scene and after the game is closed.
##
## At home it's saved whenever something changes (Game._save_home_items). On
## a job it's saved when the job ends, so closing the game halfway through a
## job goes back to what she set off with.
##
## It's written to FILE_NAME in the save folder (see SaveFiles) as plain text:
## a version number, one entry per slot (null for an empty one), and the
## set-down items by area. Each item is remade fresh from its entry: its id,
## how many, and a jar's ghost type.

## The save file's name, in the save folder.
const FILE_NAME := "items.json"
## The save file's layout. Raise it if the layout ever changes, so old files
## can be told apart and updated.
const SAVE_VERSION := 1

## One entry per toolbar slot (see _entry_for). Empty = nothing saved yet: a
## new game, which starts with Game.STARTING_ITEMS.
static var _toolbar: Array = []
## What's set down in each area that keeps its items: area name (see
## Game.KEEPS_ITEMS) -> its entries (see placed_entry).
static var _placed := {}
static var _loaded := false
## What the file holds, so it's only written when something changed.
static var _written := ""


## True if there's a saved toolbar to hand back (false in a new game).
static func has_toolbar() -> bool:
	_load_once()
	return not _toolbar.is_empty()


## The slot the item with this id has in the saved toolbar (on a job: when she
## set off), or -1 if it isn't there.
static func slot_of(id: StringName) -> int:
	_load_once()
	for slot in _toolbar.size():
		var entry: Variant = _toolbar[slot]
		if entry is Dictionary and str(entry.get("id", "")) == String(id):
			return slot
	return -1


## Puts the saved toolbar into `inventory`, every item in its own slot.
static func fill_toolbar(inventory: Inventory) -> void:
	_load_once()
	_fill(inventory, _toolbar)
	inventory.changed.emit()


## The items set down in `area` (see Game.KEEPS_ITEMS), as placed_entry
## entries.
static func placed_in(area: String) -> Array:
	_load_once()
	var entries: Variant = _placed.get(area, [])
	return entries if entries is Array else []


## What's kept of an `item` set down on `tile` (counted from its area's
## top-left corner, as the area may be somewhere else in the next scene): the
## usual, plus the way it faces and its toolbar slot.
static func placed_entry(item: ItemInstance, tile: Vector2i) -> Dictionary:
	var entry := _entry_for(item)
	entry.tile = [tile.x, tile.y]
	entry.facing = [item.placed_facing.x, item.placed_facing.y]
	entry.slot = item.home_slot
	return entry


## A fresh item from a placed_entry entry, or null if it can't be made.
static func placed_item(entry: Variant) -> ItemInstance:
	var item := _item_from(entry)
	if item:
		item.placed_facing = _pair(entry, "facing", Vector2.DOWN)
		item.home_slot = int(entry.get("slot", -1))
	return item


## The tile in a placed_entry entry.
static func placed_tile(entry: Dictionary) -> Vector2i:
	return Vector2i(_pair(entry, "tile", Vector2.ZERO))


static func _pair(entry: Dictionary, key: String, fallback: Vector2) -> Vector2:
	var pair: Variant = entry.get(key)
	return Vector2(pair[0], pair[1]) if pair is Array and pair.size() == 2 else fallback


## Remembers what's in the toolbar and the glove box, and what's set down in
## each area in `placed` (area name -> placed_entry entries), and saves. Areas
## that aren't in `placed` (the home plot, on a job) keep what they had.
static func save(toolbar: Inventory, glove_box: Inventory, placed: Dictionary) -> void:
	_load_once()
	_toolbar = _entries(toolbar)
	_placed.merge(placed, true)
	var text := JSON.stringify({
		version = SAVE_VERSION,
		toolbar = _toolbar,
		glove_box = _entries(glove_box),
		placed = _placed,
	}, "\t")
	if text == _written:
		return
	var save_path := SaveFiles.path(FILE_NAME)
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_error("Couldn't save the toolbar to %s" % save_path)
		return
	file.store_string(text)
	_written = text


## A fresh copy of `item`, as it would be after saving and loading.
static func copy_of(item: ItemInstance) -> ItemInstance:
	return _item_from(_entry_for(item))


static func _entries(inventory: Inventory) -> Array:
	return inventory.slots.map(func(item: ItemInstance) -> Variant:
		return _entry_for(item) if item else null)


static func _fill(inventory: Inventory, entries: Array) -> void:
	for slot in mini(entries.size(), inventory.slots.size()):
		var item := _item_from(entries[slot])
		if item:
			item.holder = inventory.holder
			item.home_slot = slot
		inventory.slots[slot] = item


## What's kept of `item`. (The ghost type goes by name, so adding or
## reordering types is safe.)
static func _entry_for(item: ItemInstance) -> Dictionary:
	var entry := {id = String(item.data.id), count = item.count}
	if item is CandleItem:
		entry.ghost_type = GhostBehavior.Type.keys()[(item as CandleItem).ghost_type]
	return entry


## A fresh item from an _entry_for entry, or null for an empty slot (or an
## item or ghost type that's no longer in the game).
static func _item_from(entry: Variant) -> ItemInstance:
	if not entry is Dictionary:
		return null
	var id := str(entry.get("id", ""))
	if not ResourceLoader.exists("%s%s.tres" % [ItemDB.ITEMS_DIR, id]):
		push_warning("The saved item \"%s\" isn't in the game any more" % id)
		return null
	var item := ItemDB.create(StringName(id))
	item.count = clampi(int(entry.get("count", 1)), 1, item.data.max_stack)
	if item is CandleItem:
		if not GhostBehavior.Type.has(entry.get("ghost_type")):
			return null
		(item as CandleItem).ghost_type = GhostBehavior.Type[entry.ghost_type]
	return item


## Reads the file the first time it's needed. The glove box is filled then.
static func _load_once() -> void:
	if _loaded:
		return
	_loaded = true
	var save_path := SaveFiles.path(FILE_NAME)
	if not FileAccess.file_exists(save_path):
		return
	var text := FileAccess.get_file_as_string(save_path)
	var data: Variant = JSON.parse_string(text)
	if not (data is Dictionary and data.get("toolbar") is Array and data.get("glove_box") is Array):
		# Keep the unreadable file, as the next save writes over it.
		DirAccess.copy_absolute(save_path, save_path + ".broken")
		push_warning("Couldn't read %s. Kept a copy as %s.broken" % [save_path, save_path])
		return
	_toolbar = data.toolbar
	if data.get("placed") is Dictionary:
		_placed = data.placed
	var box: Array = data.glove_box
	Game.glove_box.slots.resize(maxi(Game.GLOVE_BOX_SLOTS, box.size()))
	_fill(Game.glove_box, box)
