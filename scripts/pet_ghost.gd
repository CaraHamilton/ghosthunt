class_name PetGhost
extends Node2D
## A caught ghost living in a ghost home (see GhostHome), in its calm form.
## It potters about like a chicken in a barn: it walks a few tiles in a
## straight line, stops for a bit, then sets off another way. It keeps to
## open floor, going around furniture, set-down items and other pets, and
## stays off the doorway. The player walks straight through it.

const SCENE := preload("res://scenes/ghost_home/pet_ghost.tscn")
const GROUP := "pet_ghosts"
const DIRECTIONS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
## How far (px) above the bottom edge of its tile it stands.
const FEET_INSET := 3.0

## How fast it walks (px per second). The player walks far faster.
@export var walk_speed := 14.0
## The most tiles it walks before stopping.
@export var max_walk_tiles := 4
## How long (s) it stands still between walks: a random time from min to max.
@export var min_pause := 1.0
@export var max_pause := 5.0

var type := GhostBehavior.Type.BANSHEE
## The room it lives in.
var room: Outside

## The tile it's on, or walking onto.
var _cell := Vector2i.ZERO
var _direction := Vector2i.ZERO
var _tiles_left := 0
var _pause := 0.0


## Puts a new pet in `room`, on a random open tile.
static func move_into(home_room: Outside, ghost_type: GhostBehavior.Type) -> PetGhost:
	var pet: PetGhost = SCENE.instantiate()
	pet.type = ghost_type
	pet.room = home_room
	# In with the furniture, so the player passes in front of and behind it.
	var furniture := home_room.get_node_or_null("Furniture")
	(furniture if furniture else home_room).add_child(pet)
	return pet


func _ready() -> void:
	var sprite := $Sprite as AnimatedSprite2D
	sprite.sprite_frames = Ghost.calm_frames(type)
	var height := sprite.sprite_frames.get_frame_texture(&"default", 0).get_height()
	sprite.position = Vector2(0, -height / 2.0)
	sprite.play()
	# So a roomful doesn't bob in step.
	sprite.frame = randi() % sprite.sprite_frames.get_frame_count(&"default")
	var open: Array[Vector2i] = []
	var bounds := room.get_bounds()
	var from := _house().tile_at(bounds.position)
	var to := _house().tile_at(bounds.end)
	for y in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			if _is_open(Vector2i(x, y)):
				open.append(Vector2i(x, y))
	_cell = open.pick_random() if not open.is_empty() else _house().tile_at(bounds.get_center())
	global_position = _standing_point(_cell)
	add_to_group(GROUP)
	_pause = randf_range(0.0, max_pause)


func _physics_process(delta: float) -> void:
	if _tiles_left == 0:
		_pause -= delta
		if _pause <= 0.0:
			_set_off()
		return
	global_position = global_position.move_toward(_standing_point(_cell), walk_speed * delta)
	if global_position != _standing_point(_cell):
		return
	_tiles_left -= 1
	if _tiles_left > 0 and _is_open(_cell + _direction):
		_cell += _direction
	else:
		_stop()


## Picks a way to go that isn't blocked, and how far. Hemmed in on every
## side, it waits and tries again.
func _set_off() -> void:
	var ways := DIRECTIONS.filter(func(d: Vector2i) -> bool: return _is_open(_cell + d))
	if ways.is_empty():
		_stop()
		return
	_direction = ways.pick_random()
	_tiles_left = randi_range(1, max_walk_tiles)
	_cell += _direction


func _stop() -> void:
	_tiles_left = 0
	_pause = randf_range(min_pause, max_pause)


## True if it can walk onto `cell`.
func _is_open(cell: Vector2i) -> bool:
	var rect := _house().tile_rect(cell)
	if not room.is_open_floor(rect) or _house().is_tile_taken(cell):
		return false
	for obstacle: Node2D in get_tree().get_nodes_in_group("nav_obstacles"):
		if obstacle.get_footprint().intersects(rect.grow(-3.0)):
			return false
	for pet: PetGhost in get_tree().get_nodes_in_group(GROUP):
		if pet != self and pet._cell == cell:
			return false
	return true


func _standing_point(cell: Vector2i) -> Vector2:
	var rect := _house().tile_rect(cell)
	return Vector2(rect.get_center().x, rect.end.y - FEET_INSET)


func _house() -> House:
	return Game.current.house
