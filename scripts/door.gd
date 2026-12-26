@tool
class_name Door
extends Area2D
## A way between two areas: the house's front door and the yard's, say.
## Walking onto it (or, with click_to_open, clicking it) fades the screen
## out, moves the player to the other door with the same `door_id`, and
## fades back in (see Game.go_through). The house keeps running the whole
## time, so the ghost carries on while the player is outside.
##
## Place one in each area and give them the same `door_id`. In the editor the
## yellow box is the trigger (the player's feet walking into it) and the dot
## is where the player arrives when coming through from the other door - keep
## the dot outside the box, on open floor.
##
## With click_to_open ticked, walking onto it does nothing: the player
## left-clicks the door (or presses E / Space, A on a controller, next to it)
## within reach, like the craft table (Player.left_click, USE_REACH). The
## yellow box is then the part you click: put it over the door's picture.

## Doors with the same id lead to each other.
@export var door_id := &"front"
## The trigger area (width, height), centred on the node.
## With click_to_open, the clickable box over the door's picture instead.
@export var size := Vector2(16, 8):
	set(value):
		size = value
		_update_shape()
		queue_redraw()
## Tick to make the player click the door (or press E next to it) to go
## through, instead of walking onto it. Its box (size) is then the part you
## click - cover the door's picture with it.
@export var click_to_open := false:
	set(value):
		click_to_open = value
		queue_redraw()
## With click_to_open: above 0, the player has to stand in front of (below) the
## door to use it, not behind or beside it. This is how wide (px) the doorway
## is, in the middle of the box's bottom edge; she must be within reach of
## that. 0 = within reach of any side of the box.
@export var front_width := 0.0
## Where the player arrives, relative to the door, when coming through the
## other door.
@export var exit_offset := Vector2(0, 20):
	set(value):
		exit_offset = value
		queue_redraw()

## A locked door won't let the player through (Game locks the house's doors
## during a hunt - see Game.is_door_locked). A wall just past the trigger
## stops them walking out past it.
var locked := false:
	set(value):
		locked = value
		if _blocker:
			_blocker.set_deferred("disabled", not locked)

var _shape: CollisionShape2D
var _blocker: CollisionShape2D


func _ready() -> void:
	_update_shape()
	if Engine.is_editor_hint():
		return
	add_to_group("doors")
	collision_layer = 0
	collision_mask = 0 if click_to_open else 2  # the player
	if click_to_open:
		add_to_group("player_clickables")
		return
	_build_blocker()
	body_entered.connect(func(body: Node2D) -> void:
		if body is Player and Game.current:
			Game.current.go_through(self))


## The door this one leads to (same door_id), or null if there isn't one.
func get_partner() -> Door:
	for door: Door in get_tree().get_nodes_in_group("doors"):
		if door != self and door.door_id == door_id:
			return door
	return null


## The door's box (size) in global coordinates: what's clicked with
## click_to_open.
func get_box() -> Rect2:
	return Rect2(global_position - size / 2.0, size)


## For the player (click_to_open): true if a click at `point` is on the door.
func is_clicked_at(point: Vector2) -> bool:
	return get_box().has_point(point)


## For the player (click_to_open): she can use it when her feet are within
## Player.USE_REACH of the box - or of just its doorway, with front_width.
func get_reach_area() -> Rect2:
	var box := get_box()
	if front_width > 0.0:
		return Rect2(box.get_center().x - front_width / 2.0, box.end.y - 1.0, front_width, 1.0)
	return box


## Clicked (or E pressed next to it): goes through, if it isn't locked.
func player_interact(_player: Player) -> void:
	if Game.current:
		Game.current.go_through(self)


## Where the player arrives when coming through to this door.
func get_exit_point() -> Vector2:
	return global_position + exit_offset


## The wall used while locked: 8px thick, just beyond the trigger on the far
## side from where the player arrives (exit_offset points into the room).
func _build_blocker() -> void:
	var outward := -exit_offset.normalized()
	var rect := RectangleShape2D.new()
	var body := StaticBody2D.new()
	body.collision_layer = 1  # walls - the player bumps into it
	body.collision_mask = 0
	_blocker = CollisionShape2D.new()
	if absf(outward.y) >= absf(outward.x):
		rect.size = Vector2(size.x, 8.0)
		_blocker.position = Vector2(0, signf(outward.y) * (size.y / 2.0 + 4.0))
	else:
		rect.size = Vector2(8.0, size.y)
		_blocker.position = Vector2(signf(outward.x) * (size.x / 2.0 + 4.0), 0)
	_blocker.shape = rect
	_blocker.disabled = not locked
	body.add_child(_blocker)
	add_child(body, false, INTERNAL_MODE_BACK)


func _update_shape() -> void:
	if _shape == null:
		_shape = CollisionShape2D.new()
		add_child(_shape, false, INTERNAL_MODE_FRONT)
	var rect := RectangleShape2D.new()
	rect.size = size
	_shape.shape = rect


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var gold := Color(1.0, 0.8, 0.2)
	draw_rect(Rect2(-size / 2.0, size), Color(gold, 0.25))
	draw_rect(Rect2(-size / 2.0, size), gold, false, 1.0)
	draw_line(Vector2.ZERO, exit_offset, Color(gold, 0.6), 1.0)
	draw_circle(exit_offset, 2.0, gold)
