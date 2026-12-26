@tool
class_name Outside
extends Node2D
## An area outside the house the player can go to, like the yard or the
## trailer. It sits in the
## same scene as the house, far off to one side, and a Door links the two
## (see Door) - so the house keeps running while the player is out here:
## sanity stops draining, no hunts start, and the ghost carries on inside.
##
## The node's origin is the area's top-left corner and `size` its extent.
## Invisible walls around the edge keep the player in. Until there's real
## art (paint tiles on a TileMapLayer child named "Ground"), it draws a
## placeholder: grass, and a path down from the door.
##
## Set the layers up like the house map (see House): the area node has
## Z Index -10 and Y Sort on, so Ground draws under everything; a "Walls"
## TileMapLayer and any furniture get Z Index 10 (back to 0, level with the
## player) and Y Sort, so the player passes in front of and behind them.
## Wall tiles block the player through the tileset's Physics Layer 0, and
## items can't be set down on them (see can_place_on).

## The area (width, height) in px, from the node's origin.
@export var size := Vector2(400, 288):
	set(value):
		size = value
		queue_redraw()
## How dark the night is out here (Game swaps the Darkness to this while the
## player is outside). Lighter than indoors: moonlight.
@export var darkness := Color(0.22, 0.24, 0.36)
## Tick to use the house's night darkness here instead of `darkness` (the
## Darkness node's colour in the main scene) - for an indoor area like the
## trailer, so it's as dark as the house.
@export var same_darkness_as_house := false
## The temperature (°C) a thermometer reads out here.
@export var temperature := 9.0
## Tick on one area to start the game in it (instead of the house). The
## player appears at a Marker2D child named "PlayerStart", or in the middle
## of the area if there isn't one.
@export var is_start_area := false
## Tick to let the player set items down here, on the 16px grid (like the
## house floor). Tiles under a door, where the player comes out of one, or
## under anything solid don't count, and a jar still only goes down in
## the house.
@export var allow_placing := false

@export_group("Placeholder")
## The placeholder ground (a checker of these two colours), drawn until the
## Ground layer has tiles.
@export var ground_color := Color("2d3f2c"):
	set(value):
		ground_color = value
		queue_redraw()
@export var ground_color_dark := Color("263726"):
	set(value):
		ground_color_dark = value
		queue_redraw()
## Draw a placeholder path leading down from each door.
@export var door_paths := true:
	set(value):
		door_paths = value
		queue_redraw()

## The placeholder path colour.
const PATH := Color("5a5141")
## The night beyond the edges (the same as around the house).
const BEYOND := House.OUTSIDE_COLOR
## How thick (px) the invisible edge walls are.
const EDGE := 16.0


func _ready() -> void:
	queue_redraw()
	if Engine.is_editor_hint():
		return
	add_to_group("outside_areas")
	_build_edges()


## The area, in global coordinates.
func get_bounds() -> Rect2:
	return Rect2(global_position, size)


## True if an item can be set down on the tile `rect` (global coordinates):
## allow_placing is ticked and it's open floor (see is_open_floor).
## (Furniture and other items are House.get_place_spot's job.)
func can_place_on(rect: Rect2) -> bool:
	return allow_placing and is_open_floor(rect)


## True if the tile `rect` (global coordinates) is wholly inside the area, and
## not under a door or where the player comes out of one, or a solid wall
## tile (see _is_solid_wall). Pet ghosts only walk on these.
func is_open_floor(rect: Rect2) -> bool:
	if not get_bounds().encloses(rect):
		return false
	if _is_solid_wall(rect.get_center()):
		return false
	for door in find_children("*", "Door", true, false):
		var d := door as Door
		if Rect2(d.global_position - d.size / 2.0, d.size).grow(4.0).intersects(rect) \
				or rect.has_point(d.get_exit_point()):
			return false
	return true


## Where snapped decor (a Decor or Switchable with snap_to_tile - candles,
## a plate) dropped at `point` (global) goes out here: a House.get_place_spot
## dictionary for the 16px tile under it - standing on the ground, or up on
## a table's top if one in `obstacles` covers the tile (House.place_on_tile).
## Not ok outside the area, on a solid wall tile, or under other furniture.
## Unlike tools, decor doesn't need allow_placing. Tiles line up with the
## house's (the area sits on the 16px grid). Works in the editor too.
func decor_spot(point: Vector2, obstacles: Array) -> Dictionary:
	var cell := Vector2i((point / DecorSnap.TILE_FOOTPRINT).floor())
	var rect := Rect2(Vector2(cell) * DecorSnap.TILE_FOOTPRINT, DecorSnap.TILE_FOOTPRINT)
	var spot := {ok = false, cell = cell, position = Vector2(rect.get_center().x, rect.end.y),
		elevation = 0.0, rect = rect, surface = null}
	if not get_bounds().encloses(rect) or _is_solid_wall(rect.get_center()):
		return spot
	return House.place_on_tile(spot, obstacles)


## True if a tile on the "Walls" layer has a collision shape covering
## `point` (global) - like House._is_solid_wall, so a wall's edge pieces
## with no collision (the bottom of a wall) still take items.
func _is_solid_wall(point: Vector2) -> bool:
	var walls := get_node_or_null("Walls") as TileMapLayer
	if walls == null or walls.tile_set == null or walls.tile_set.get_physics_layers_count() == 0:
		return false
	var local := walls.to_local(point)
	var cell := walls.local_to_map(local)
	var data := walls.get_cell_tile_data(cell)
	if data == null:
		return false
	var in_tile := local - walls.map_to_local(cell)
	for i: int in data.get_collision_polygons_count(0):
		if Geometry2D.is_point_in_polygon(in_tile, data.get_collision_polygon_points(0, i)):
			return true
	return false


## Where the player appears when the game starts here (see is_start_area).
func get_player_start() -> Vector2:
	var marker := get_node_or_null("PlayerStart") as Node2D
	return marker.global_position if marker else get_bounds().get_center()


func _build_edges() -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1  # the world: blocks the player
	body.collision_mask = 0
	var r := Rect2(Vector2.ZERO, size)
	for edge: Rect2 in [
			Rect2(r.position.x - EDGE, r.position.y - EDGE, r.size.x + EDGE * 2.0, EDGE),  # top
			Rect2(r.position.x - EDGE, r.end.y, r.size.x + EDGE * 2.0, EDGE),  # bottom
			Rect2(r.position.x - EDGE, r.position.y, EDGE, r.size.y),  # left
			Rect2(r.end.x, r.position.y, EDGE, r.size.y)]:  # right
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = edge.size
		shape.shape = rect
		shape.position = edge.get_center()
		body.add_child(shape)
	add_child(body)


func _has_ground_art() -> bool:
	var ground := get_node_or_null("Ground") as TileMapLayer
	return ground != null and ground.get_used_cells().size() > 0


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size).grow(400.0), BEYOND)
	if _has_ground_art():
		return
	# Placeholder ground with a little checker texture, and a path down from
	# each door.
	draw_rect(Rect2(Vector2.ZERO, size), ground_color)
	for y in range(0, int(size.y), 16):
		for x in range(0, int(size.x), 16):
			if (x / 16 + y / 16) % 2 == 0:
				draw_rect(Rect2(x, y, 16, 16), ground_color_dark)
	if not door_paths:
		return
	for door in get_children():
		if door is Door:
			var top: float = door.position.y
			draw_rect(Rect2(door.position.x - 12.0, top, 24.0, size.y - top), PATH)
