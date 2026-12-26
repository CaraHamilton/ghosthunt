class_name SaveFiles
extends RefCounted
## The folder every saved file lives in. Anything the game saves goes through
## path(), so all of it is in one place and the Game node's Debug Clean Save
## setting can clear the lot.
##
## To save something new, write it to SaveFiles.path("some_name.json") and
## read it from there (see PetGhosts). Don't use "user://" directly: files
## outside this folder aren't cleared.

## The save folder. ("user://" is the game's own folder on this computer; in
## the editor: Project > Open User Data Folder.)
static var folder := "user://save"
## True once this run of the game has started (see start_run).
static var _started := false


## Where to save or read the file called `file_name`. Makes the folder if it
## isn't there yet.
static func path(file_name: String) -> String:
	DirAccess.make_dir_recursive_absolute(folder)
	return folder.path_join(file_name)


## Every Game calls this before anything reads a save. The first one of the
## run clears the saves if `clean` (its Debug Clean Save setting) is ticked.
## Later ones do nothing, so driving to a job and back keeps what was saved
## along the way. An exported release build never clears anything.
static func start_run(clean: bool) -> void:
	if _started:
		return
	_started = true
	if clean and OS.is_debug_build():
		clear()


## Deletes every file in the save folder, for good.
static func clear() -> void:
	var files := DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray()
	for file_name in files:
		if DirAccess.remove_absolute(folder.path_join(file_name)) != OK:
			push_error("Couldn't delete the saved file %s" % file_name)
	print("[debug] Clean save: started fresh (%d saved files deleted)" % files.size())
