@tool
class_name GhostHome
extends Prop
## A house for pet ghosts on the home plot (scenes/ghost_home/), like the
## oak stump: a piece of furniture like any other Prop, with a Door child the
## player clicks to go inside. After catching a ghost, the player picks which
## of these it lives in (see HomePicker), and it then roams that home's room
## (see PetGhost).
##
## Every home on the plot gets its own copy of Room Scene when the game goes
## home (Game._build_ghost_rooms), so two oak stumps are two separate homes.

const GROUP := "ghost_homes"

## The home's name on the button when choosing where a ghost should live.
@export var home_name := "Ghost Home"
## The most ghosts that can live here.
@export var max_ghosts := 6
## The room inside: an indoor area (see Outside) with a Door to walk out by.
@export var room_scene: PackedScene
## The name this home's ghosts are saved under. Leave it empty to use the
## node's name. Each home on the plot needs a different one.
@export var home_id := ""


func _ready() -> void:
	super()
	if not Engine.is_editor_hint():
		add_to_group(GROUP)


func get_id() -> String:
	return home_id if home_id != "" else String(name)


## True if another ghost can move in.
func has_space() -> bool:
	return room_scene != null and PetGhosts.living_in(get_id()).size() < max_ghosts
