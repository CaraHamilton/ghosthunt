class_name PetGhosts
extends RefCounted
## Which caught ghosts live in which ghost home (see GhostHome). It's kept
## apart from the scenes: a job adds a ghost here when the player picks its
## home (Game.settle_ghost), and the home scene reads it to fill the rooms
## (Game._build_ghost_rooms).
##
## This is the one thing the game saves so far: it's written to FILE_NAME
## in the save folder (see SaveFiles) whenever it changes, and read back the
## first time it's needed. The file is plain text: a version number, then
## each home's id with its ghosts. To start over with no pets, tick Debug
## Clean Save on the Game node.

## The save file's name, in the save folder.
const FILE_NAME := "pet_ghosts.json"
## The save file's layout. Raise it if the layout ever changes, so old files
## can be told apart and updated.
const SAVE_VERSION := 1

## Each home's ghosts, oldest first: home id -> Array of GhostBehavior.Type.
static var _homes := {}
static var _loaded := false


## The ghosts living in the home with this id.
static func living_in(home_id: String) -> Array:
	_load_once()
	return _homes.get(home_id, [])


## Moves a ghost into a home, and saves.
static func add(home_id: String, type: GhostBehavior.Type) -> void:
	_load_once()
	if not _homes.has(home_id):
		_homes[home_id] = []
	_homes[home_id].append(type)
	_save()


## Ghosts whose home is no longer on the plot (deleted, or its id changed)
## move into any of `homes` with space. The rest stay in the save, and turn
## up once there's a home for them.
static func rehome_strays(homes: Array[GhostHome]) -> void:
	_load_once()
	var ids := homes.map(func(h: GhostHome) -> String: return h.get_id())
	var moved := false
	for id: String in _homes.keys():
		if id in ids:
			continue
		var strays: Array = _homes[id]
		for home in homes:
			while home.has_space() and not strays.is_empty():
				var type: GhostBehavior.Type = strays.pop_front()
				if not _homes.has(home.get_id()):
					_homes[home.get_id()] = []
				_homes[home.get_id()].append(type)
				moved = true
		if strays.is_empty():
			_homes.erase(id)
	if moved:
		_save()


static func _save() -> void:
	# Ghosts are saved by name, so adding or reordering types is safe.
	var names := {}
	for id: String in _homes:
		names[id] = _homes[id].map(func(t: int) -> String: return GhostBehavior.Type.keys()[t])
	var save_path := SaveFiles.path(FILE_NAME)
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_error("Couldn't save the pet ghosts to %s" % save_path)
		return
	file.store_string(JSON.stringify({version = SAVE_VERSION, homes = names}, "\t"))


static func _load_once() -> void:
	if _loaded:
		return
	_loaded = true
	_homes = {}
	var save_path := SaveFiles.path(FILE_NAME)
	if not FileAccess.file_exists(save_path):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not (data is Dictionary and data.get("homes") is Dictionary):
		# Keep the unreadable file, as the next save writes over it.
		DirAccess.copy_absolute(save_path, save_path + ".broken")
		push_warning("Couldn't read %s. Kept a copy as %s.broken" % [save_path, save_path])
		return
	for id: String in data.homes:
		var types := []
		for type_name: Variant in data.homes[id]:
			if GhostBehavior.Type.has(type_name):
				types.append(GhostBehavior.Type[type_name])
		_homes[id] = types
